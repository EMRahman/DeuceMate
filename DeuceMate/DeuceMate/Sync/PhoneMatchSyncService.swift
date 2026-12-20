// PhoneMatchSyncService.swift — WCSession delegate for the iPhone target.
//
// Owns the phone-specific concerns: published UI state about the watch session
// (reachable / paired / activation / outstanding transfers), routing decoded
// events to the local stats store and TTS service, and requesting a full
// history sync at activation. Transport plumbing (sendMessage / transferUserInfo /
// transferFile) lives in `MatchSyncTransport`; payload decoding in
// `SyncIncomingPayload`.
import Foundation
import Combine
import os
import WatchConnectivity
import DeuceMateCore

final class PhoneMatchSyncService: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = PhoneMatchSyncService()

    private let activationTimeout: TimeInterval
    private let isSessionSupported: () -> Bool
    private let activateSession: (WCSessionDelegate) -> Void
    private let scheduleAfter: (TimeInterval, DispatchWorkItem) -> Void
    private var activationTimeoutWorkItem: DispatchWorkItem?
    /// Records explicitly pushed by the phone while WCSession is still
    /// activating. `MatchSyncTransport` can queue an unreachable activated
    /// session, but it cannot enqueue before activation, so retain the latest
    /// version of each match here and flush it once activation succeeds.
    private var recordsAwaitingActivation: [UUID: MatchRecord] = [:]

    enum TransferStatus: String {
        case waiting = "Waiting for Watch"
        case sending = "Syncing…"
        case unconfirmed = "Sync unconfirmed"
        case failed = "Sync failed"
        var canRetry: Bool { self == .unconfirmed || self == .failed }
    }

    // Match ID → current request. Late results from superseded attempts are ignored.
    private var transferRequests: [UUID: UUID] = [:]
    @Published private(set) var transferStatus: [UUID: TransferStatus] = [:]

    @Published private(set) var lastSyncDate: Date?
    @Published private(set) var isWatchReachable: Bool = false
    @Published private(set) var liveState: LiveMatchState?
    @Published private(set) var isLiveStateConfirmed = false
    @Published private(set) var isLiveRequestInFlight = false
    @Published private(set) var liveCommandMessage: String?
    private var liveRequestID: UUID?
    private var liveRequestTimeout: DispatchWorkItem?
    private var liveRequestsPaused = false
    private var liveSessionID: UUID?
    private var liveSequence: UInt64 = 0
    /// Reject unsolicited updates from superseded sessions. A reply to our
    /// current request can identify the running Watch even after a stale
    /// background context made it look superseded.
    private var retiredLiveSessionIDs: Set<UUID> = []
    /// Seconds until the next automatic score refresh, or nil when none is
    /// scheduled. Counts down once a second so the scoreboard can say
    /// "Trying again in 3…". See Core's `LiveRefreshRetry`.
    @Published private(set) var liveRetryCountdown: Int?
    /// Consecutive failed read-only refreshes since the last fresh request.
    private var liveRefreshFailures = 0
    /// Identifies the scheduled countdown; clearing it cancels pending ticks.
    private var liveRetryGeneration: UUID?
    /// Increments when a live score or category command may not have reached the
    /// watch. A counter, so two identical failures in a row still both notify.
    @Published private(set) var liveCommandFailureCount: Int = 0
    @Published private(set) var isPaired: Bool = false
    /// True while WCSession activation is in progress, for at most 10 seconds.
    @Published private(set) var isActivating: Bool = true
    @Published private(set) var isWatchAppInstalled: Bool = false
    @Published private(set) var pendingTransferCount: Int = 0
    @Published private(set) var activationState: String = "notActivated"
    /// ID of the match currently active on the watch, or nil if none is running.
    @Published private(set) var activeMatchID: UUID? = nil
    /// Set of match IDs the watch most recently reported holding (its manifest).
    /// Used to badge each match's storage location. Cached in UserDefaults so the
    /// badge survives relaunch while the watch is unreachable.
    @Published private(set) var watchMatchIDs: Set<UUID> = PhoneMatchSyncService.loadCachedManifest()
    /// Mirror of the watch's match records (including protected transfers), so matches still
    /// on the watch but removed from the iPhone archive can be shown as full,
    /// tappable rows and restored. Refreshed from the watch's history/manifest
    /// pushes; persisted device-locally (see `mirrorFileURL`) so the rows survive
    /// relaunch while the watch is unreachable.
    @Published private(set) var watchMirror: [MatchRecord] = PhoneMatchSyncService.loadCachedMirror()

    /// Ids the phone has received a record for, whether or not that record was
    /// complete. The mirror deliberately holds only *completed* records, and the
    /// watch only lists a match in its manifest once the match has finished and
    /// been appended to its history — but it streams an in-progress checkpoint
    /// every point. So between the first checkpoint and the completed payload
    /// landing, neither of the other two sources knows the watch holds the match,
    /// and the row is badged "iPhone only" even though it came from the watch.
    /// A received record is proof, so it counts here.
    ///
    /// Reconciled against every authoritative manifest via
    /// `MatchStorageResolver.reportedIDsSurvivingManifest`, so a match deleted on
    /// the watch stops counting. In-memory only: a checkpoint arrives per point,
    /// so this re-establishes itself within one point of a relaunch, and it must
    /// never outlive the session as a stale claim about watch storage.
    @Published private(set) var reportedWatchIDs: Set<UUID> = []

    /// Ids the watch is known to hold: its reported manifest, unioned with the
    /// local mirror and with everything the watch has sent us a record for. Each
    /// source alone has a blind spot — the manifest lags a live match, the mirror
    /// excludes in-progress records, and `reportedWatchIDs` is session-scoped —
    /// so the union is the reliable "on watch" signal for storage badging.
    var onWatchIDs: Set<UUID> {
        watchMatchIDs.union(watchMirror.map(\.id)).union(reportedWatchIDs)
    }
    /// Mirror of the watch's current pending-point categorization, or nil when
    /// no point is awaiting classification. Set whenever the watch enters,
    /// updates, or rolls back its categorization sheet; cleared on commit /
    /// cancel / undo / match end.
    @Published private(set) var pendingPoint: PendingPointInfo? = nil
    /// Mirror of the watch's phase-1 selection. Non-nil when the watch has
    /// chosen an outcome and is awaiting an ending-shot selection (phase 2).
    @Published private(set) var pendingPointOutcome: PointOutcome? = nil

    /// True when WatchConnectivity could not start or did not finish activating
    /// within the bounded launch window. The iPhone archive and manual-entry
    /// flows remain fully usable in this state.
    var isActivationUnavailable: Bool {
        activationState == "Unavailable" || activationState == "Timed Out"
    }

    // Strong reference — incoming WCSession data must never be silently dropped
    // due to a deallocated store.
    private var store: PhoneStatsStore?
    /// Re-scrubs the watch mirror whenever the store's forgotten-player ledger
    /// changes — a Forget, a manual archive import or an initial restore.
    private var ledgerObservation: AnyCancellable?
    /// Injected so live score announcements are spoken when the watch sends a point update.
    var announcementService: LiveAnnouncementService?

    private let transport: MatchSyncTransport
    private let logger = Logger(subsystem: "com.deucemate.sync", category: "Phone")

    init(
        activationTimeout: TimeInterval = 10,
        isSessionSupported: @escaping () -> Bool = { WCSession.isSupported() },
        activateSession: @escaping (WCSessionDelegate) -> Void = { delegate in
            let session = WCSession.default
            session.delegate = delegate
            session.activate()
        },
        scheduleAfter: @escaping (TimeInterval, DispatchWorkItem) -> Void = { delay, workItem in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
        },
        transport: MatchSyncTransport = MatchSyncTransport(
            logger: Logger(subsystem: "com.deucemate.sync", category: "Phone")
        )
    ) {
        self.activationTimeout = activationTimeout
        self.isSessionSupported = isSessionSupported
        self.activateSession = activateSession
        self.scheduleAfter = scheduleAfter
        self.transport = transport
        super.init()
        transport.onBackgroundTransferQueued = { [weak self] in
            DispatchQueue.main.async {
                self?.updatePendingTransfers(WCSession.default.outstandingTransferCounts)
            }
        }
    }

    // MARK: - Start

    func start(store: PhoneStatsStore) {
        self.store = store
        // The cached mirror may predate a forget made in an earlier session.
        rescrubMirror()
        // Any later ledger change — not only an explicit Forget — must reach
        // a cached watch-only row, even while the watch is unreachable.
        // `@Published` emits in `willSet`, so hop to the main queue to read the
        // updated value; `dropFirst` skips the value scrubbed just above.
        ledgerObservation = store.$forgottenPlayers
            .dropFirst()
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.rescrubMirror() }
        beginSessionActivation()
    }

    /// Starts WatchConnectivity and guarantees that the launch UI leaves its
    /// connecting state even when the platform never calls the activation
    /// delegate. Internal so the iOS target can test the state transition with
    /// injected session hooks rather than activating a real WCSession.
    func beginSessionActivation() {
        activationTimeoutWorkItem?.cancel()
        isActivating = true

        guard isSessionSupported() else {
            finishActivation(state: "Unavailable")
            return
        }

        activationState = "Activating"
        let timeoutWorkItem = DispatchWorkItem { [weak self] in
            guard let self, self.isActivating else { return }
            self.finishActivation(state: "Timed Out")
        }
        activationTimeoutWorkItem = timeoutWorkItem
        scheduleAfter(activationTimeout, timeoutWorkItem)
        activateSession(self)
    }

    /// Resolves the transient connecting state. A late activation callback may
    /// still replace a timeout label with the session's real state.
    func finishActivation(state: String) {
        activationTimeoutWorkItem?.cancel()
        activationTimeoutWorkItem = nil
        activationState = state
        isActivating = false
    }

    // MARK: - Outgoing (phone → watch)

    func ping(completion: @escaping (Bool, String) -> Void) {
        // Surface a friendlier hint when the watch isn't reachable.
        guard transport.isActivated else {
            completion(false, "Session not activated"); return
        }
        guard transport.isReachable else {
            completion(false, "Watch not reachable — open watch app and keep screen on"); return
        }
        transport.ping { ok, message in
            completion(ok, ok ? "Watch replied ✓" : message)
        }
    }

    func requestFullHistorySync() {
        requestLiveState()
        transport.sendControl(MatchSyncPayloadBuilder.requestFullHistory(), queueOnFailure: true)
    }

    /// Ask the watch to delete a single match from its own store. The phone keeps
    /// its archive copy, so the match's badge flips from "both" to "iPhone only".
    /// Queued on failure so the command reaches the watch when it next connects.
    func sendDeleteMatchOnWatch(_ id: UUID) {
        stopWaitingForResume(id)
        cancelTransfer(id)
        transport.sendControl(
            MatchSyncPayloadBuilder.deleteMatchOnWatch(id),
            queueOnFailure: true
        )
    }

    /// Push a manually entered in-progress match to the watch so the user can
    /// resume scoring there. The watch normally owns active-match state; this
    /// is the one-way exception used by the manual-entry recovery flow. Queued
    /// on failure so the record arrives even if the watch isn't reachable now.
    func sendManualMatch(_ record: MatchRecord) {
        sendRecordWhenActivated(record)
    }

    enum ResumeProgress: Equatable {
        case transferring, confirming, resumed, stopped(String)
    }

    private struct ResumeAttempt {
        let request: WatchResumeRequest
        let record: MatchRecord
        let update: (ResumeProgress) -> Void
        var transferID: UUID?
    }
    private var resumeAttempt: ResumeAttempt?

    /// Ask the Watch first. A cached manifest may omit a live match or list a
    /// removed one. Only a fresh "missing" reply can trigger one automatic copy.
    func resumeOnWatch(_ record: MatchRecord, update: @escaping (ResumeProgress) -> Void) {
        guard record.isInProgress, resumeAttempt == nil, !isLiveRequestInFlight else {
            update(.stopped("Another request is in progress. Try again."))
            return
        }
        guard transport.isActivated, transport.isReachable else {
            update(.stopped("Open DeuceMate on your Watch, then try again."))
            return
        }
        let request = WatchResumeRequest(record: record)
        resumeAttempt = ResumeAttempt(request: request, record: record, update: update)
        scheduleAfter(WatchResumeRequest.lifetime, DispatchWorkItem { [weak self] in
            guard self?.resumeAttempt?.request.id == request.id else { return }
            self?.finishResume(.stopped("Request expired. Check your Watch before retrying."))
        })
        askToResume(request)
    }

    private func askToResume(_ request: WatchResumeRequest) {
        guard request.isCurrent(), transport.isReachable, transport.isActivated else {
            finishResume(.stopped("Open DeuceMate on your Watch and try again."))
            return
        }
        resumeAttempt?.update(.confirming)
        transport.requestResume(request) { [weak self] reply in
            DispatchQueue.main.async {
                guard let self, let attempt = self.resumeAttempt, attempt.request.id == request.id else { return }
                guard request.isCurrent(), let reply else {
                    self.finishResume(.stopped("No confirmation. Check your Watch and make sure both apps are updated."))
                    return
                }
                switch reply.outcome {
                case .resumed:
                    guard let live = reply.live else { self.finishResume(.stopped("Check your Watch.")); return }
                    self.applyLiveReply(live)
                    guard self.liveSessionID == live.sessionID, self.liveState?.record?.id == request.matchID else {
                        self.finishResume(.stopped("The live match changed. Check your Watch."))
                        return
                    }
                    self.finishResume(.resumed)
                case .missing:
                    guard attempt.transferID == nil,
                          self.store?.tombstoneIDs.contains(request.matchID) != true else {
                        self.finishResume(.stopped("Match unavailable. Refresh Matches and try again."))
                        return
                    }
                    let archived = self.store?.history.first { $0.id == request.matchID }
                    guard let current = archived ?? (self.store == nil ? attempt.record : nil),
                          current.isInProgress, current.checkpointRevision == request.revision else {
                        self.finishResume(.stopped("Match changed. Reopen it and try again."))
                        return
                    }
                    let transfer = UUID()
                    self.resumeAttempt?.transferID = transfer
                    attempt.update(.transferring)
                    self.startTransfer(current, request: transfer)
                case .cancelled: self.finishResume(.stopped("Cancelled on Watch."))
                case .expired: self.finishResume(.stopped("Request expired. Check your Watch."))
                case .busy: self.finishResume(.stopped("Return to the Watch home or scoring screen and try again."))
                case .changed: self.finishResume(.stopped("Match changed. Check your Watch before retrying."))
                case .failed, .unavailable: self.finishResume(.stopped("Couldn’t resume. Check the match on your Watch."))
                }
            }
        }
    }

    private func finishResume(_ progress: ResumeProgress) {
        let attempt = resumeAttempt
        resumeAttempt = nil
        attempt?.update(progress)
    }

    func stopWaitingForResume(_ id: UUID) {
        guard resumeAttempt?.request.matchID == id else { return }
        finishResume(.stopped("Check your Watch before retrying."))
    }

    private func cancelTransfer(_ id: UUID) {
        recordsAwaitingActivation[id] = nil
        transferRequests[id] = nil
        transferStatus[id] = nil
    }

    /// An explicit transfer requests protection on the Watch. Automatic manual
    /// entry and completion messages use the ordinary record path.
    func sendMatchToWatch(_ record: MatchRecord) {
        guard activeMatchID != record.id, resumeAttempt?.request.matchID != record.id else { return }
        startTransfer(record, request: UUID())
    }

    private func startTransfer(_ record: MatchRecord, request: UUID) {
        let id = record.id
        transferRequests[id] = request
        transferStatus[id] = .waiting
        sendRecordWhenActivated(record)
        if recordsAwaitingActivation[id] != nil { scheduleTransferTimeout(id, request: request) }
    }

    private func scheduleTransferTimeout(_ id: UUID, request: UUID) {
        scheduleAfter(60, DispatchWorkItem { [weak self] in
            guard let self, self.transferRequests[id] == request,
                  self.transferStatus[id]?.canRetry == false else { return }
            self.transferStatus[id] = .unconfirmed
        })
    }

    func sendCompletionToWatch(_ record: MatchRecord) {
        stopWaitingForResume(record.id)
        cancelTransfer(record.id)
        sendRecordWhenActivated(record)
    }

    private func transferFinished(_ request: UUID, saved: Bool) {
        guard let id = transferRequests.first(where: { $0.value == request })?.key else { return }
        if saved {
            cancelTransfer(id)
            reportedWatchIDs.insert(id)
        } else {
            transferStatus[id] = .failed
        }
        if let attempt = resumeAttempt, attempt.transferID == request {
            if saved {
                askToResume(attempt.request)
            } else {
                finishResume(.stopped("Transfer failed. Check the Watch and try again."))
            }
        }
    }

    private func transferError(_ metadata: [String: Any]) {
        guard let request = SyncIncomingPayload.transferID(metadata) else { return }
        DispatchQueue.main.async { self.transferFinished(request, saved: false) }
    }

    private func sendRecordWhenActivated(_ record: MatchRecord) {
        guard transport.isActivated else {
            recordsAwaitingActivation[record.id] = record
            return
        }
        let id = record.id
        recordsAwaitingActivation[id] = nil
        guard let request = transferRequests[id] else {
            transport.sendRecordReliable(record)
            return
        }
        scheduleTransferTimeout(id, request: request)
        transferStatus[id] = transport.isReachable ? .sending : .waiting
        transport.sendRecordReliable(record, transferID: request, onQueued: { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.transferRequests[id] == request,
                      self.transferStatus[id] == .sending else { return }
                self.transferStatus[id] = .waiting
            }
        }, onFailure: { [weak self] in
            DispatchQueue.main.async { self?.transferFinished(request, saved: false) }
        })
    }

    /// Internal so the app-target test can exercise the activation boundary with
    /// an injected transport rather than a real WCSession.
    func flushRecordsAwaitingActivation() {
        guard transport.isActivated, !recordsAwaitingActivation.isEmpty else { return }
        let records = Array(recordsAwaitingActivation.values)
        recordsAwaitingActivation.removeAll()
        for record in records {
            // Start a fresh delivery timeout after an extended activation delay.
            if transferRequests[record.id] != nil { transferRequests[record.id] = UUID() }
            sendRecordWhenActivated(record)
        }
    }

    // MARK: - Match tags (MATCH_TAGS_PLAN.md §6, §6.1)

    /// Edit-time push of the archive's current tags for `matchIDs`, sent only
    /// for matches the watch is known to hold (`onWatchIDs`, which includes
    /// optimistic ids from records just received, not only the lagging
    /// manifest). Best-effort: §6.1 reconciliation on the next history or
    /// manifest arrival is what guarantees delivery. Queued on failure so it
    /// survives the watch being away. Call on the main thread.
    func pushTagUpdates(forMatchIDs matchIDs: Set<UUID>) {
        let held = matchIDs.intersection(onWatchIDs)
        guard !held.isEmpty, let store else { return }
        let updates = store.loadHistory().compactMap { record -> MatchTagsUpdate? in
            guard held.contains(record.id), let tags = record.tags else { return nil }
            return MatchTagsUpdate(matchID: record.id, tags: tags)
        }
        send(updates)
    }

    /// Edit-time push of the archive's current match-type revisions for `matchIDs`,
    /// sent only for matches the watch is known to hold (`onWatchIDs`). Queued on
    /// failure so it survives the watch being away. Updates `watchMirror` on main
    /// thread if any mirrored record's ID is in `matchIDs`. Call on the main thread.
    func pushMatchTypeUpdates(forMatchIDs matchIDs: Set<UUID>) {
        let held = matchIDs.intersection(onWatchIDs)
        guard let store else { return }
        let archive = store.loadHistory()
        if !held.isEmpty {
            let updates = archive.compactMap { record -> MatchTypeUpdate? in
                guard held.contains(record.id), !record.isInProgress, let revision = record.matchTypeRevision else { return nil }
                return MatchTypeUpdate(matchID: record.id, revision: revision)
            }
            send(updates)
        }
        let applyMirrorUpdate = {
            let archiveByID = Dictionary(archive.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            if self.watchMirror.contains(where: { matchIDs.contains($0.id) }) {
                self.updateMirror { mirror in
                    mirror.map { mirrored in
                        guard matchIDs.contains(mirrored.id), let saved = archiveByID[mirrored.id] else { return mirrored }
                        return mirrored
                            .mergingMatchTypeRevision(saved.matchTypeRevision)
                            .mergingTags(saved.tags)
                    }
                }
            }
        }
        if Thread.isMainThread {
            applyMirrorUpdate()
        } else {
            DispatchQueue.main.async(execute: applyMirrorUpdate)
        }
    }

    /// Sends each update as a dedicated `matchTagsUpdate` payload — never as a
    /// whole record, which would route through the watch's `.singleMatch`
    /// handler and its completion side effect.
    private func send(_ updates: [MatchTagsUpdate]) {
        for update in updates {
            guard let payload = try? MatchSyncPayloadBuilder.matchTagsUpdate(update) else {
                logger.error("failed to encode matchTagsUpdate for \(update.matchID.uuidString, privacy: .public)")
                continue
            }
            transport.sendControl(payload, queueOnFailure: true)
        }
        if !updates.isEmpty {
            logger.notice("sent \(updates.count, privacy: .public) match tag update(s) to the watch")
        }
    }

    /// Sends each update as a dedicated `matchTypeUpdate` payload — never as a
    /// whole record.
    private func send(_ updates: [MatchTypeUpdate]) {
        for update in updates {
            guard let payload = try? MatchSyncPayloadBuilder.matchTypeUpdate(update) else {
                logger.error("failed to encode matchTypeUpdate for \(update.matchID.uuidString, privacy: .public)")
                continue
            }
            transport.sendControl(payload, queueOnFailure: true)
        }
        if !updates.isEmpty {
            logger.notice("sent \(updates.count, privacy: .public) match type update(s) to the watch")
        }
    }

    /// Re-applies the forgotten-player ledger to the watch mirror, so a cached
    /// watch-only row can never show a player the user just forgot (§3, §6.2).
    /// Runs at `start` and on every ledger change (`ledgerObservation`). Main
    /// thread only.
    func rescrubMirror() {
        updateMirror { $0 }
    }

    /// Push the current Pulse Coach settings to the watch. Queued on failure so
    /// the watch eventually mirrors the latest values even if it was unreachable
    /// when the user toggled them. Only the user-entered birth year and max-HR
    /// override are sent; the watch computes the same resolved max HR locally
    /// from these, so there is no resolved value to push.
    func pushCurrentPulseCoachSettings() {
        let defaults = UserDefaults.standard
        pushPulseCoachSettings(
            birthYear: defaults.integer(forKey: "userBirthYear"),
            maxHROverride: defaults.integer(forKey: "userMaxHROverride")
        )
    }

    func pushPulseCoachSettings(birthYear: Int, maxHROverride: Int) {
        transport.sendControl(
            [
                MatchSyncKey.userBirthYear: birthYear,
                MatchSyncKey.userMaxHROverride: maxHROverride
            ],
            queueOnFailure: true
        )
    }

    func sendTheme(_ rawValue: String) {
        transport.sendControl([MatchSyncKey.selectedTheme: rawValue], queueOnFailure: true)
    }

    /// Push the two watch-only settings from the phone to the watch.
    func pushWatchOnlySettings(statsTracking: Bool, changeover: Bool) {
        transport.sendControl(
            [
                MatchSyncKey.statsTrackingEnabled: statsTracking,
                MatchSyncKey.checkChangeover: changeover
            ],
            queueOnFailure: true
        )
    }

    /// Push the swipe-vibration toggle to the watch (bidirectional, last-write wins).
    func pushSwipeHapticsEnabled(_ enabled: Bool) {
        transport.sendControl([MatchSyncKey.swipeHapticsEnabled: enabled], queueOnFailure: true)
    }

    func pushSharedAnnouncements(_ enabled: Bool) {
        transport.sendControl([MatchSyncKey.announcementsEnabled: enabled], queueOnFailure: true)
    }

    /// Push the "iPhone Input" toggle to the watch (bidirectional, last-write wins).
    func pushIPhoneInputEnabled(_ enabled: Bool) {
        transport.sendControl([MatchSyncKey.iPhoneInputEnabled: enabled], queueOnFailure: true)
    }

    /// Push the player display name used in spoken announcements (bidirectional).
    func pushSharedPlayerName(_ name: String) {
        transport.sendControl([MatchSyncKey.playerName: name], queueOnFailure: true)
    }

    /// Push the name spoken for the recorder in announcements (bidirectional).
    func pushAnnouncedName(_ name: String) {
        transport.sendControl(MatchSyncPayloadBuilder.announcedName(name), queueOnFailure: true)
    }

    /// Send a spectator score command (winMe / winOpp / undo) to the watch.
    /// `matchID` is the UUID of the match the iPhone was displaying when the
    /// swipe happened. The watch rejects commands whose id doesn't match its
    /// current live match identity, so a stale `activeMatchID` on the phone
    /// (e.g. missed `clearActiveMatch`) cannot score points in an unrelated
    /// later match.
    ///
    /// Sent without queue-on-failure: a stale command queued for hours would
    /// be ignored by the matchID check anyway, and we want fast-fail semantics.
    /// The watch also ignores unknown commands and any commands when iPhone
    /// Input is disabled.
    func sendScoreCommand(_ command: String, matchID: UUID?) {
        sendLiveCommand(LiveMatchRequest(action: command, matchID: matchID))
    }

    func sendSelectOutcome(_ outcome: PointOutcome) {
        sendStatAction(MatchSyncKey.statActionSelectOutcome, outcome: outcome)
    }
    func sendCommitEndingShot(_ shot: EndingShot) {
        sendStatAction(MatchSyncKey.statActionCommitEndingShot, shot: shot)
    }
    func sendCommitAttribution(_ player: DoublesServer?) {
        sendStatAction(MatchSyncKey.statActionCommitAttribution, player: player)
    }
    func sendCancelOutcomeSelection() {
        sendStatAction(MatchSyncKey.statActionCancelOutcomeSelection)
    }
    func sendUndoPoint() { sendStatAction(MatchSyncKey.statActionUndoPoint) }

    private func sendStatAction(_ action: String, outcome: PointOutcome? = nil, shot: EndingShot? = nil,
                                player: DoublesServer? = nil) {
        sendLiveCommand(LiveMatchRequest(action: action, matchID: liveState?.record?.id,
            outcome: outcome, endingShot: shot, pendingPoint: pendingPoint, pendingOutcome: pendingPointOutcome,
            pendingAttribution: liveState?.pendingAttribution, doublesOutcomePlayer: player))
    }

    /// Answer the Watch screen that is pausing play (changeover OK, "Who serves
    /// next?"). The Watch applies it with the same method as its own button,
    /// so its overlay clears too, then replies with the saved state. Only the
    /// prompt currently shown can be answered; the Watch re-checks that.
    func sendWatchPromptAnswer(_ answer: LiveWatchPrompt.Answer) {
        guard let prompt = liveState?.prompt, prompt.answers.contains(answer) else {
            liveCommandMessage = LiveScoreboardStatus.commandFailureMessage
            liveCommandFailureCount += 1
            return
        }
        sendLiveCommand(prompt.request(for: answer, matchID: liveState?.record?.id), answersPrompt: true)
    }

    private func sendLiveCommand(_ request: LiveMatchRequest, answersPrompt: Bool = false) {
        // One command at a time. No queued intent and no optimistic score changes.
        guard !isLiveRequestInFlight else { return }
        // A prompt is itself the blocker, so answering it is the one command
        // allowed while `blockingReason` is set — but only for that prompt.
        let gateOpen = answersPrompt
            ? (request.prompt != nil && request.prompt == liveState?.prompt)
            : liveState?.blockingReason == nil
        guard isLiveStateConfirmed, liveState?.inputEnabled == true,
              liveState?.record != nil, gateOpen, transport.isReachable else {
            liveCommandMessage = LiveScoreboardStatus.commandFailureMessage
            liveCommandFailureCount += 1
            return
        }
        beginLiveRequest(request)
    }

    /// Safe to repeat: reads current Watch state and never replays scoring intent.
    /// A fresh request (scoreboard opening, Refresh, foreground, reconnect)
    /// cancels any countdown and starts a new automatic-retry budget.
    func requestLiveState() {
        guard !liveRequestsPaused, !isLiveRequestInFlight else { return }
        cancelLiveRetry()
        sendLiveRefresh()
    }

    private func sendLiveRefresh() {
        isLiveStateConfirmed = false
        guard transport.isActivated else { return }
        // A Watch point can arrive before the reachability delegate catches up.
        // Use the same current value for the request and the scoreboard.
        isWatchReachable = transport.isReachable
        guard isWatchReachable else { return }
        beginLiveRequest(LiveMatchRequest())
    }

    private func beginLiveRequest(_ request: LiveMatchRequest) {
        let id = UUID()
        liveRequestID = id
        isLiveRequestInFlight = true
        let timeout = DispatchWorkItem { [weak self] in
            self?.finishLiveRequest(id, request: request, result: .failure(NSError(domain: "LiveMatchTimeout", code: 1)))
        }
        liveRequestTimeout = timeout
        scheduleAfter(10, timeout)
        transport.requestLiveState(request) { [weak self] result in
            DispatchQueue.main.async { self?.finishLiveRequest(id, request: request, result: result) }
        }
    }

    private func finishLiveRequest(_ id: UUID, request: LiveMatchRequest,
                                   result: Result<LiveMatchReply, Error>) {
        guard liveRequestID == id else {
            // Expired or disconnected requests cannot unlock input, but the
            // Watch state they carry is still the Watch's truth: show it rather
            // than leave an older score on the board. Same Watch session only
            // (or before a session is established), and `applyLiveReply` drops
            // it if a newer state already arrived.
            if case .success(let reply) = result, reply.state != nil,
               let sessionID = reply.sessionID,
               liveSessionID == nil || sessionID == liveSessionID {
                applyLiveReply(reply)
            }
            return
        }
        liveRequestTimeout?.cancel()
        liveRequestTimeout = nil
        liveRequestID = nil
        isLiveRequestInFlight = false
        let isRefresh = request.action == nil
        switch result {
        case .success(let reply) where reply.state != nil && reply.sessionID != nil:
            liveRefreshFailures = 0
            if let sessionID = reply.sessionID { retiredLiveSessionIDs.remove(sessionID) }
            applyLiveReply(reply)
            // A newer push in this same session can already be on screen.
            isLiveStateConfirmed = liveSessionID == reply.sessionID
            if UserDefaults.standard.object(forKey: MatchSyncKey.iPhoneInputEnabled) == nil {
                UserDefaults.standard.set(liveState?.inputEnabled, forKey: MatchSyncKey.iPhoneInputEnabled)
            }
            liveCommandMessage = reply.message
            if reply.message != nil { liveCommandFailureCount += 1 }
        case .success(let reply):
            isLiveStateConfirmed = false
            liveCommandMessage = reply.message ?? LiveScoreboardStatus.commandFailureMessage
            // A refresh that failed without a Watch reason shows its countdown
            // instead of the command-failure message, which would hide it.
            if !isRefresh || reply.message != nil { liveCommandFailureCount += 1 }
            if isRefresh { scheduleLiveRetry() }
        case .failure:
            isLiveStateConfirmed = false
            if isRefresh {
                scheduleLiveRetry()
            } else {
                liveCommandMessage = LiveScoreboardStatus.commandFailureMessage
                liveCommandFailureCount += 1
                requestLiveState()
            }
        }
    }

    /// Schedules the next automatic refresh after a failed one, counting down
    /// once a second. Never used for commands, which are never replayed.
    private func scheduleLiveRetry() {
        liveRefreshFailures += 1
        guard transport.isActivated, transport.isReachable,
              let delay = LiveRefreshRetry.delay(afterFailures: liveRefreshFailures) else {
            liveRetryGeneration = nil
            liveRetryCountdown = nil
            return
        }
        let generation = UUID()
        liveRetryGeneration = generation
        tickLiveRetry(remaining: delay, generation: generation)
    }

    private func tickLiveRetry(remaining: Int, generation: UUID) {
        liveRetryCountdown = remaining
        let tick = DispatchWorkItem { [weak self] in
            guard let self, self.liveRetryGeneration == generation else { return }
            if remaining > 1 {
                self.tickLiveRetry(remaining: remaining - 1, generation: generation)
            } else {
                self.liveRetryGeneration = nil
                self.liveRetryCountdown = nil
                // Keeps the failure count, so the next wait is longer.
                if !self.isLiveRequestInFlight { self.sendLiveRefresh() }
            }
        }
        scheduleAfter(1, tick)
    }

    /// Stops any countdown and restores the full retry budget.
    private func cancelLiveRetry() {
        liveRetryGeneration = nil
        liveRetryCountdown = nil
        liveRefreshFailures = 0
    }

    private func invalidateLiveState() {
        liveRequestTimeout?.cancel()
        liveRequestTimeout = nil
        liveRequestID = nil
        isLiveRequestInFlight = false
        isLiveStateConfirmed = false
        // Unreachable or backgrounded: reconnecting or returning to the
        // foreground sends a fresh request with a fresh budget.
        cancelLiveRetry()
    }

    func pauseLiveState() {
        if resumeAttempt != nil { finishResume(.stopped("Check your Watch before retrying.")) }
        liveRequestsPaused = true
        invalidateLiveState()
    }

    func resumeLiveState() {
        liveRequestsPaused = false
        requestLiveState()
    }

    private func applyLiveReply(_ reply: LiveMatchReply) {
        guard let state = reply.state, let sessionID = reply.sessionID else { return }
        guard !retiredLiveSessionIDs.contains(sessionID) else { return }
        if let current = liveSessionID, current != sessionID {
            retiredLiveSessionIDs.insert(current)
        }
        if liveSessionID == sessionID && reply.sequence < liveSequence { return }
        liveSessionID = sessionID
        liveSequence = reply.sequence
        liveState = state
        activeMatchID = state.record?.id
        pendingPoint = state.pendingPoint
        pendingPointOutcome = state.pendingOutcome
        announcementService?.setMatchLive(state.record != nil)
    }

    // MARK: - WCSessionDelegate

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        let isPaired = session.isPaired
        let isWatchAppInstalled = session.isWatchAppInstalled
        let isReachable = session.isReachable
        let transfers = session.outstandingTransferCounts
        let stateLabel = Self.activationStateLabel(session.activationState)
        let receivedContext = session.receivedApplicationContext
        DispatchQueue.main.async {
            self.updatePublishedWatchState(
                isPaired: isPaired,
                isWatchAppInstalled: isWatchAppInstalled,
                isReachable: isReachable,
                transfers: transfers
            )
            self.finishActivation(state: stateLabel)
            if activationState == .activated {
                if self.liveSessionID == nil, !receivedContext.isEmpty {
                    for event in SyncIncomingPayload.decode(receivedContext) {
                        if case .liveState(let reply) = event, reply.state != nil {
                            self.applyLiveReply(reply)
                        }
                    }
                }
                self.flushRecordsAwaitingActivation()
                self.requestFullHistorySync()
            }
        }
        if let error {
            logger.error("activation error: \(error.localizedDescription, privacy: .public)")
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        DispatchQueue.main.async {
            self.beginSessionActivation()
        }
    }

    /// Watch pairing and installation can change after initial activation (most
    /// notably when the Watch app finishes installing). Refresh the published
    /// snapshot so Connection Details does not keep showing the activation-time
    /// value until the phone app is relaunched.
    func sessionWatchStateDidChange(_ session: WCSession) {
        let isPaired = session.isPaired
        let isWatchAppInstalled = session.isWatchAppInstalled
        let isReachable = session.isReachable
        let transfers = session.outstandingTransferCounts
        DispatchQueue.main.async {
            let wasReachable = self.isWatchReachable
            self.updatePublishedWatchState(
                isPaired: isPaired,
                isWatchAppInstalled: isWatchAppInstalled,
                isReachable: isReachable,
                transfers: transfers
            )
            if !wasReachable && isReachable { self.requestFullHistorySync() }
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        let isPaired = session.isPaired
        let isWatchAppInstalled = session.isWatchAppInstalled
        let isReachable = session.isReachable
        let transfers = session.outstandingTransferCounts
        DispatchQueue.main.async {
            self.updatePublishedWatchState(
                isPaired: isPaired,
                isWatchAppInstalled: isWatchAppInstalled,
                isReachable: isReachable,
                transfers: transfers
            )
            if isReachable { self.requestFullHistorySync() }
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handle(SyncIncomingPayload.decode(applicationContext))
    }

    func session(_ session: WCSession, didFinish userInfoTransfer: WCSessionUserInfoTransfer, error: Error?) {
        if error != nil { transferError(userInfoTransfer.userInfo) }
        let transfers = session.outstandingTransferCounts
        DispatchQueue.main.async {
            self.updatePendingTransfers(transfers)
        }
    }

    func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        if error != nil { transferError(fileTransfer.file.metadata ?? [:]) }
        let transfers = session.outstandingTransferCounts
        DispatchQueue.main.async {
            self.updatePendingTransfers(transfers)
        }
    }

    // MARK: - Incoming (watch → phone)

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        handle(SyncIncomingPayload.decode(userInfo))
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handle(SyncIncomingPayload.decode(message))
    }

    func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        handle(SyncIncomingPayload.decode(message))
        replyHandler([:])
    }

    func session(_ session: WCSession, didReceive file: WCSessionFile) {
        guard let key = file.metadata?["key"] as? String else { return }
        // Only history/single-match payloads arrive as files; reject any other key
        // before touching the contents.
        guard key == MatchSyncKey.matchHistory || key == MatchSyncKey.singleMatch else {
            logger.error("ignoring incoming file with unexpected key: \(key, privacy: .public)")
            return
        }
        do {
            // Bound the read before buffering the file into memory, reusing the
            // manual-import ceiling so an oversized transfer can't OOM the reader.
            let values = try file.fileURL.resourceValues(forKeys: [.fileSizeKey])
            if let size = values.fileSize,
               size > ManualMatchArchiveBackup.maxArchiveBytes {
                logger.error("ignoring oversized incoming file: \(size) bytes")
                return
            }
            let data = try Data(contentsOf: file.fileURL)
            handle([SyncIncomingPayload.decodeFile(data: data, key: key)])
        } catch {
            logger.error("failed to read incoming file: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Private

    /// Internal so the iOS target can prove that a decoded empty manifest is a
    /// completed sync response without constructing a real `WCSession`.
    func handle(_ events: [SyncIncomingEvent]) {
        var didSync = false
        for event in events {
            switch event {
            case .liveState(let reply):
                DispatchQueue.main.async {
                    guard reply.state != nil else {
                        self.invalidateLiveState()
                        self.liveCommandMessage = reply.message
                        self.liveCommandFailureCount += 1
                        return
                    }
                    if let sessionID = reply.sessionID, self.retiredLiveSessionIDs.contains(sessionID) {
                        return
                    }
                    if let sessionID = reply.sessionID, let current = self.liveSessionID, sessionID != current {
                        // A restarted Watch can publish while offline. For the same
                        // match the durable checkpoint revision can also prove that
                        // an unseen session is older than the score already visible.
                        if let shown = self.liveState?.record, let incoming = reply.state?.record,
                           shown.id == incoming.id, incoming.checkpointRevision < shown.checkpointRevision {
                            return
                        }
                        self.invalidateLiveState()
                        self.applyLiveReply(reply)
                        self.requestLiveState()
                    } else {
                        let previousRecord = self.liveState?.record
                        self.applyLiveReply(reply)
                        // Compare the accepted compact record. A duplicate message,
                        // re-stamped context or rejected stale push is the same score.
                        if let record = self.liveState?.record, record != previousRecord,
                           !self.isLiveStateConfirmed, !self.liveRequestsPaused,
                           !self.isLiveRequestInFlight, self.liveRetryCountdown == nil {
                            // Preserve the retry budget. Even after it is spent, a
                            // new Watch point gives us one more read-only attempt.
                            self.sendLiveRefresh()
                        }
                    }
                    // Pushes update the board, but only our current request's
                    // application reply can establish readiness or finish a command.
                }
            case .announcement(let text):
                DispatchQueue.main.async { self.announcementService?.speak(text) }
            case .clearActiveMatch:
                DispatchQueue.main.async {
                    guard self.liveState == nil else { return }
                    self.activeMatchID = nil
                    self.announcementService?.setMatchLive(false)
                }
            case .activeMatchID(let id):
                DispatchQueue.main.async {
                    guard self.liveState == nil else { return }
                    self.activeMatchID = id
                    self.announcementService?.setMatchLive(true)
                }
            case .watchTransferReceipt(let request, let saved):
                DispatchQueue.main.async { self.transferFinished(request, saved: saved) }
            case .watchManifest(let ids):
                DispatchQueue.main.async {
                    // Positive membership also confirms storage on older Watch builds.
                    for id in ids where self.transferRequests[id] != nil {
                        // A stale manifest cannot authorize a resume prompt.
                        if self.resumeAttempt?.transferID != self.transferRequests[id] { self.cancelTransfer(id) }
                    }
                    // §6.1 rule 2: ids newly held since the previous manifest
                    // get any non-nil archive tags, including empty clears,
                    // and pending match-type updates.
                    // Diffing matters — a manifest rides on every checkpoint.
                    let newlyHeld = MatchTags.newlyHeldIDs(previous: self.watchMatchIDs, current: ids)
                    if !newlyHeld.isEmpty, let store = self.store {
                        let archive = store.loadHistory()
                        self.send(MatchTags.pendingWatchUpdates(
                            archive: archive, watchCopies: [], newlyHeld: newlyHeld
                        ))
                        self.send(MatchTypeRevision.pendingWatchUpdates(
                            archive: archive, watchCopies: [], newlyHeld: newlyHeld
                        ))
                    }
                    self.watchMatchIDs = ids
                    Self.cacheManifest(ids)
                    // Authoritative for everything the watch has saved, so it also
                    // retires optimistic ids it no longer lists (deleted on the
                    // watch) while sparing the live match, which is legitimately
                    // absent from the watch's history until it finishes.
                    self.reportedWatchIDs = MatchStorageResolver.reportedIDsSurvivingManifest(
                        reported: self.reportedWatchIDs,
                        manifest: ids,
                        activeMatchID: self.activeMatchID
                    )
                    self.updateMirror { WatchMirror.pruned($0, manifest: ids) }
                }
                // `MatchSyncTransport.sendHistory` deliberately emits no history
                // payload for an empty archive. The manifest is therefore the
                // authoritative completion acknowledgement for every full-sync
                // request, including a freshly installed Watch with zero matches.
                didSync = true
            case .history(let records):
                reconcileTags(afterMerging: records)
                DispatchQueue.main.async {
                    self.reportedWatchIDs.formUnion(records.map(\.id))
                    self.updateMirror {
                        WatchMirror.merged(existing: $0, incoming: records, manifest: self.watchMatchIDs)
                    }
                }
                didSync = true
            case .singleMatch(let record):
                reconcileTags(afterMerging: [record])
                DispatchQueue.main.async {
                    self.reportedWatchIDs.insert(record.id)
                    self.updateMirror {
                        WatchMirror.merged(existing: $0, incoming: [record], manifest: self.watchMatchIDs)
                    }
                }
                didSync = true
            case .selectedTheme(let rawValue):
                DispatchQueue.main.async {
                    UserDefaults.standard.set(rawValue, forKey: "selectedTheme")
                }
            case .announcementsEnabled(let v):
                DispatchQueue.main.async {
                    self.announcementService?.setEnabled(v)
                }
            case .userBirthYear(let v):
                DispatchQueue.main.async {
                    UserDefaults.standard.set(v, forKey: "userBirthYear")
                    self.pushCurrentPulseCoachSettings()
                }
            case .userMaxHROverride(let v):
                DispatchQueue.main.async {
                    UserDefaults.standard.set(v, forKey: "userMaxHROverride")
                    self.pushCurrentPulseCoachSettings()
                }
            case .statsTrackingEnabled(let v):
                DispatchQueue.main.async { UserDefaults.standard.set(v, forKey: "statsTrackingEnabled") }
            case .workoutSessionEnabled:
                break
            case .checkChangeover(let v):
                DispatchQueue.main.async { UserDefaults.standard.set(v, forKey: "checkChangeover") }
            case .swipeHapticsEnabled(let v):
                DispatchQueue.main.async {
                    let defaults = UserDefaults.standard
                    guard defaults.object(forKey: MatchSyncKey.swipeHapticsEnabled) as? Bool != v else { return }
                    defaults.set(v, forKey: MatchSyncKey.swipeHapticsEnabled)
                }
            case .iPhoneInputEnabled(let v):
                DispatchQueue.main.async {
                    UserDefaults.standard.set(v, forKey: "iPhoneInputEnabled")
                }
            case .playerName(let v):
                DispatchQueue.main.async {
                    UserDefaults.standard.set(v, forKey: "playerName")
                }
            case .announcedName(let v):
                DispatchQueue.main.async {
                    let defaults = UserDefaults.standard
                    guard defaults.string(forKey: MatchSyncKey.announcedName) != v else { return }
                    defaults.set(v, forKey: MatchSyncKey.announcedName)
                }
            case .pendingPoint(let info):
                DispatchQueue.main.async {
                    guard self.liveState == nil else { return }
                    self.pendingPoint = info
                    // The watch sends `pendingPointOutcome` in the same payload
                    // when it's non-nil. If the message omitted it, treat as
                    // phase 1 (no outcome chosen yet) — important for the
                    // "rolled back to phase 1" path.
                }
            case .pendingPointOutcome(let outcome):
                DispatchQueue.main.async { if self.liveState == nil { self.pendingPointOutcome = outcome } }
            case .clearPendingPoint:
                DispatchQueue.main.async {
                    guard self.liveState == nil else { return }
                    self.pendingPoint = nil
                    self.pendingPointOutcome = nil
                }
            case .requestFullHistory, .ping, .scoreCommand, .statAction,
                 .deleteMatchOnWatch:
                // scoreCommand / statAction / deleteMatchOnWatch are phone → watch
                // only; the phone ignores any echo (matchID / action payloads are
                // decoded but not actioned on this side).
                break
            case .matchTagsUpdate(let matchID, let tags):
                // v1 watches never author tags (editing on the watch is v2,
                // MATCH_TAGS_PLAN.md §9), but the key is bidirectional: merge
                // defensively by the tag clock (scrubbing forgotten players),
                // and if the phone's copy now supersedes what arrived — a
                // stale echo, or a scrub — send the phone's back.
                guard let store else { break }
                let archive = store.applyIncomingTags(MatchTagsUpdate(matchID: matchID, tags: tags))
                if let phoneTags = archive.first(where: { $0.id == matchID })?.tags,
                   phoneTags.supersedes(tags) {
                    send([MatchTagsUpdate(matchID: matchID, tags: phoneTags)])
                }
            case .matchTypeUpdate(let matchID, let revision):
                guard let store else { break }
                let previousTags = store.loadHistory().first(where: { $0.id == matchID })?.tags
                let archive = store.applyIncomingMatchType(MatchTypeUpdate(matchID: matchID, revision: revision))
                if let record = archive.first(where: { $0.id == matchID }) {
                    if let phoneRev = record.matchTypeRevision, phoneRev.supersedes(revision) {
                        send([MatchTypeUpdate(matchID: matchID, revision: phoneRev)])
                    }
                    if let phoneTags = record.tags, phoneTags != previousTags {
                        // Normalizing a doubles match to singles trimmed tags; ensure watch converges.
                        DispatchQueue.main.async {
                            if self.onWatchIDs.contains(matchID) {
                                self.send([MatchTagsUpdate(matchID: matchID, tags: phoneTags)])
                            }
                        }
                    }
                }
            case .decodeError(let key, let error):
                logger.error("decode error for \(key, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
        if didSync { markSynced() }
    }

    /// Merges watch record bodies, then applies §6.1 rule 1: any id whose
    /// archive tags or match-type revision supersede the watch copy's (nil on
    /// the watch = oldest) is resent. This is what heals a watch that missed an
    /// edit-time push or was upgraded from a build that ignored updates, and
    /// what returns a forgotten-player scrub to a stale watch copy.
    private func reconcileTags(afterMerging watchCopies: [MatchRecord]) {
        guard let store else { return }
        let archive = store.mergeIncoming(watchCopies)
        send(MatchTags.pendingWatchUpdates(archive: archive, watchCopies: watchCopies, newlyHeld: []))
        send(MatchTypeRevision.pendingWatchUpdates(archive: archive, watchCopies: watchCopies, newlyHeld: []))
    }

    /// UserDefaults key for the cached watch manifest. Phone-local persistence —
    /// not a synced setting, so it intentionally does not mirror a `MatchSyncKey`.
    private static let watchManifestCacheKey = "watchManifestIDs"

    private static func loadCachedManifest() -> Set<UUID> {
        let strings = UserDefaults.standard.stringArray(forKey: watchManifestCacheKey) ?? []
        return Set(strings.compactMap(UUID.init(uuidString:)))
    }

    private static func cacheManifest(_ ids: Set<UUID>) {
        UserDefaults.standard.set(ids.map(\.uuidString), forKey: watchManifestCacheKey)
    }

    // MARK: - Watch mirror persistence (device-local; never iCloud)

    /// File holding the phone's mirror of the watch's records. Lives in the app's
    /// Documents directory — NOT the iCloud container — because it reflects *this*
    /// paired watch's current state, not user archive data. (PhoneStatsStore's
    /// iCloud migration intentionally leaves it out for the same reason.) Full
    /// records (with stats) are too large for UserDefaults, so it is a JSON file.
    private static var mirrorFileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("watchMirror.json")
    }

    /// Serial queue for mirror file I/O so writes never block the main thread.
    private static let mirrorIOQueue = DispatchQueue(
        label: "com.deucemate.phone.watchmirror", qos: .utility
    )

    private static func loadCachedMirror() -> [MatchRecord] {
        guard let data = try? Data(contentsOf: mirrorFileURL),
              let records = try? JSONDecoder().decode([MatchRecord].self, from: data)
        else { return [] }
        return records
    }

    private static func cacheMirror(_ records: [MatchRecord]) {
        mirrorIOQueue.async {
            guard let data = try? JSONEncoder().encode(records) else { return }
            // The mirror is refreshed from background WatchConnectivity callbacks,
            // which can fire while the device is locked — `.completeFileProtection`
            // would make the write fail then. `UntilFirstUserAuthentication` keeps
            // it writable after the first post-boot unlock.
            try? data.write(
                to: mirrorFileURL,
                options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
            )
        }
    }

    /// Apply `transform` to the current mirror, publish the result, and persist
    /// it. Must run on the main thread — it mutates the `@Published` mirror.
    private func updateMirror(_ transform: ([MatchRecord]) -> [MatchRecord]) {
        var updated = transform(watchMirror)
        // A stale watch copy must not expose a forgotten player, even as a
        // display-only watch-only row (MATCH_TAGS_PLAN.md §3).
        if let ledger = store?.forgottenPlayers, !ledger.isEmpty {
            updated = ledger.scrubbed(updated, now: Date())
        }
        guard updated != watchMirror else { return }
        watchMirror = updated
        Self.cacheMirror(updated)
    }

    private func markSynced() {
        DispatchQueue.main.async {
            self.lastSyncDate = Date()
            self.updatePendingTransfers(WCSession.default.outstandingTransferCounts)
        }
    }

    /// Applies a WatchConnectivity state snapshot on the main thread. Internal
    /// for focused app-target tests of installation-state transitions.
    func updatePublishedWatchState(
        isPaired: Bool,
        isWatchAppInstalled: Bool,
        isReachable: Bool,
        transfers: (userInfo: Int, files: Int)
    ) {
        self.isPaired = isPaired
        self.isWatchAppInstalled = isWatchAppInstalled
        self.isWatchReachable = isReachable
        if !isReachable || !isPaired || !isWatchAppInstalled { invalidateLiveState() }
        self.updatePendingTransfers(transfers)
    }

    private func updatePendingTransfers(_ transfers: (userInfo: Int, files: Int)) {
        pendingTransferCount = transfers.userInfo + transfers.files
    }

    private static func activationStateLabel(_ state: WCSessionActivationState) -> String {
        switch state {
        case .notActivated: return "Not Activated"
        case .inactive:     return "Inactive"
        case .activated:    return "Activated"
        @unknown default:   return "Unknown"
        }
    }
}

private extension WCSession {
    var outstandingTransferCounts: (userInfo: Int, files: Int) {
        (outstandingUserInfoTransfers.count, outstandingFileTransfers.count)
    }
}
