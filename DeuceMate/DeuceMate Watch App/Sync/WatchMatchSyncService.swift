// WatchMatchSyncService.swift — WCSession delegate for the watch target.
//
// Thin glue layer: the actual transport choice (sendMessage vs transferUserInfo
// vs transferFile) lives in `MatchSyncTransport`, and inbound payload decoding
// lives in `SyncIncomingPayload`. This file owns only watch-specific behaviour:
// kicking a full-history push when the phone activates or becomes reachable,
// and replying to the phone's history requests. Phone-authored match tags
// arrive as `.matchTagsUpdate` and are merged into stored history only.
import Foundation
import os
import WatchConnectivity
import DeuceMateCore

final class WatchMatchSyncService: NSObject, MatchSyncService, WCSessionDelegate {

    static let shared = WatchMatchSyncService()

    private(set) var lastSyncDate: Date?

    /// Called on the main thread when the paired iPhone sends a theme change.
    var onThemeReceived: ((String) -> Void)?
    var onStatsTrackingReceived: ((Bool) -> Void)?
    var onChangeoverReceived: ((Bool) -> Void)?
    /// Called on the main thread when the phone pushes the shared announcements setting.
    var onAnnouncementsReceived: ((Bool) -> Void)?
    /// Called on the main thread when the phone pushes the "iPhone Input" toggle.
    var onIPhoneInputReceived: ((Bool) -> Void)?
    /// Called on the main thread when the phone pushes the player display name.
    var onPlayerNameReceived: ((String) -> Void)?
    /// Called on the main thread when the phone sends a spectator score command
    /// (one of `MatchSyncKey.scoreCommandWinMe` / `scoreCommandWinOpp` / `scoreCommandUndo`).
    /// `matchID` is the UUID of the match the iPhone was displaying when the
    /// swipe happened; the watch must reject the command unless this matches
    /// its own current live match identity.
    var onScoreCommandReceived: ((_ command: String, _ matchID: UUID?) -> Void)?
    /// Called on the main thread when the iPhone issues a post-point
    /// categorization action (select outcome / commit ending shot / cancel).
    /// Mirrors `onScoreCommandReceived` for the categorization sheet.
    var onStatActionReceived: ((_ action: String, _ outcome: PointOutcome?, _ endingShot: EndingShot?) -> Void)?
    /// Called when the iPhone sends a completed version of the currently live
    /// match. The view model finalizes its newer authoritative score and clears
    /// the live session rather than leaving two states for the same identity.
    var onCompletedMatchReceived: ((MatchRecord) -> Void)?
    /// Called on the main thread for every phone tag update, so the live match
    /// (which is not in the history store) can keep the tags on its own records.
    var onMatchTagsReceived: ((_ matchID: UUID, _ tags: MatchTags) -> Void)?
    /// Invoked on main, after restoration; never constructs another scoring model.
    var onResumeRequest: ((WatchResumeRequest, @escaping (WatchResumeReply.Outcome) -> Void) -> Void)?
    var onLiveRequest: ((LiveMatchRequest) -> LiveMatchReply)?
    var onCurrentLiveRecord: (() -> MatchRecord?)?
    private let liveSessionID = UUID()
    private var liveSequence: UInt64 = 0
    /// Last live snapshot written to `WCSession.applicationContext`, so repeated
    /// syncs with an unchanged live state do not churn the context channel.
    private var lastPublishedContextState: LiveMatchState?

    private let transport: MatchSyncTransport
    private let historyStore: StatsStore
    private let logger = Logger(subsystem: "com.deucemate.sync", category: "Watch")

    init(
        historyStore: StatsStore = .shared,
        transport: MatchSyncTransport = MatchSyncTransport(
            logger: Logger(subsystem: "com.deucemate.sync", category: "Watch")
        )
    ) {
        self.transport = transport
        self.historyStore = historyStore
        super.init()
    }

    /// Copy of `ScoreViewModel.currentMatchID`. Pushes also run on the
    /// WatchConnectivity queue, which can't read the main-thread view model.
    private let liveMatchIDLock = NSLock()
    private var liveMatchID: UUID?

    // MARK: - MatchSyncService

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func sendMatch(_ record: MatchRecord, announcement: String? = nil) {
        transport.sendRecord(
            record,
            completedClearsActive: !record.isInProgress,
            announcement: announcement
        )
        publishLiveState()
        // Only when a match completes does the watch's stored *set* meaningfully
        // change for the phone's badge — in-progress checkpoints fire per point
        // and would spam the manifest. Activation/reachability full-history syncs
        // refresh the manifest the rest of the time.
        if !record.isInProgress {
            sendManifest()
        }
    }

    /// Push the watch's current set of match IDs to the phone so it can badge each
    /// match's storage location. Includes protected unfinished matches. Queued on failure so the
    /// phone's cached manifest eventually catches up even if the watch is
    /// unreachable when the local history changes.
    func sendManifest() {
        // A failed/corrupt read must not broadcast an empty manifest: the phone
        // would prune its watch mirror and mis-badge storage locations. Bail
        // instead — `loadHistoryOrNil() == nil` means unreadable, not empty.
        guard let ids = historyStore.loadHistoryOrNil()?.map(\.id) else { return }
        guard let payload = try? MatchSyncPayloadBuilder.watchManifest(ids) else { return }
        transport.sendControl(payload, queueOnFailure: true)
    }

    func sendTheme(_ rawValue: String) {
        transport.sendControl([MatchSyncKey.selectedTheme: rawValue], queueOnFailure: true)
    }

    func sendAnnouncement(_ text: String, completion: @escaping (Bool) -> Void) {
        transport.sendAnnouncement(text, completion: completion)
    }

    func clearActiveMatch() {
        // No queue-on-failure: the phone re-derives state on the next sync,
        // so dropping this when unreachable is intentional.
        transport.sendControl([MatchSyncKey.clearActiveMatch: true], queueOnFailure: false)
        publishLiveState()
    }

    func liveStateDidChange() {
        publishLiveState()
    }

    func liveMatchDidChange(_ matchID: UUID?) {
        liveMatchIDLock.lock()
        defer { liveMatchIDLock.unlock() }
        liveMatchID = matchID
    }

    /// `records` minus any stored in-progress copy of the live match.
    func recordsForHistoryPush(_ records: [MatchRecord]) -> [MatchRecord] {
        WatchHistory.recordsForPush(records, liveMatchID: currentLiveID)
    }

    private var currentLiveID: UUID? {
        liveMatchIDLock.lock()
        defer { liveMatchIDLock.unlock() }
        return liveMatchID
    }

    /// Every full-history push passes through here. The manifest stays unfiltered:
    /// it reports what the Watch actually holds.
    func sendFullHistory(_ records: [MatchRecord]) {
        transport.sendHistory(recordsForHistoryPush(records))
        sendManifest()
    }

    /// Load the watch's history and push it to the phone, but only when it could
    /// actually be read. A read/decode failure must never send an empty history:
    /// the phone would merge it and prune its watch mirror. `loadHistoryOrNil()`
    /// returns `nil` (not `[]`) on an unreadable/corrupt archive — bail then.
    private func pushFullHistory() {
        // The history push deliberately leaves out the live match, so also
        // publish the compact live state and send the full live record
        // reliably when one is active.
        publishLiveState(includeFullRecord: true)
        guard let history = historyStore.loadHistoryOrNil() else {
            logger.error("full-history push skipped: watch history unreadable")
            return
        }
        sendFullHistory(history)
    }

    // MARK: - Watch → phone setting pushes

    /// Push the two watch-only settings from the watch to the phone (bidirectional, last-write wins).
    func pushWatchOnlySettings(statsTracking: Bool, changeover: Bool) {
        transport.sendControl(
            [
                MatchSyncKey.statsTrackingEnabled: statsTracking,
                MatchSyncKey.checkChangeover: changeover
            ],
            queueOnFailure: true
        )
    }

    /// Push the swipe-vibration toggle to the phone (bidirectional, last-write wins).
    func pushSwipeHapticsEnabled(_ enabled: Bool) {
        transport.sendControl([MatchSyncKey.swipeHapticsEnabled: enabled], queueOnFailure: true)
    }

    func pushSharedAnnouncements(_ enabled: Bool) {
        transport.sendControl([MatchSyncKey.announcementsEnabled: enabled], queueOnFailure: true)
    }

    /// Push the "iPhone Input" toggle to the phone (bidirectional, last-write wins).
    func pushIPhoneInputEnabled(_ enabled: Bool) {
        transport.sendControl([MatchSyncKey.iPhoneInputEnabled: enabled], queueOnFailure: true)
        publishLiveState()
    }

    /// Push the player display name used in spoken announcements (bidirectional).
    func pushSharedPlayerName(_ name: String) {
        transport.sendControl([MatchSyncKey.playerName: name], queueOnFailure: true)
    }

    /// Push the name spoken for the recorder in announcements (bidirectional).
    func pushAnnouncedName(_ name: String) {
        transport.sendControl(MatchSyncPayloadBuilder.announcedName(name), queueOnFailure: true)
    }

    /// Push the current pending-point categorization state to the phone. Sent
    /// whenever the watch enters, advances, or rolls back its categorization
    /// sheet. `pending == nil` is encoded as `clearPendingPoint` so the phone
    /// dismisses any sheet that's still up. Not queued on failure: the phone
    /// re-derives state from the next saved checkpoint, so a dropped pending
    /// message is harmless and we want fast-fail semantics — same posture as
    /// the score commands.
    func sendPendingPointState(_ pending: PendingPointInfo?, outcome: PointOutcome?) {
        publishLiveState()
        var payload: [String: Any] = [:]
        if let pending {
            do {
                payload[MatchSyncKey.pendingPoint] = try JSONEncoder().encode(pending)
            } catch {
                logger.error("encode pendingPoint failed: \(error.localizedDescription, privacy: .public)")
                return
            }
            // Empty string signals "no outcome chosen yet" (phase 1). Sending an
            // explicit key avoids the phone treating "missing" as "unchanged".
            payload[MatchSyncKey.pendingPointOutcome] = outcome?.rawValue ?? ""
        } else {
            payload[MatchSyncKey.clearPendingPoint] = true
        }
        transport.sendControl(payload, queueOnFailure: false)
    }

    /// Watch → phone push of the player's user-entered birth year (0 means unset / "Skip").
    func pushSharedUserBirthYear(_ year: Int) {
        transport.sendControl([MatchSyncKey.userBirthYear: year], queueOnFailure: true)
    }

    /// Watch → phone push of the manual max-HR override (0 means auto).
    func pushSharedUserMaxHROverride(_ bpm: Int) {
        transport.sendControl([MatchSyncKey.userMaxHROverride: bpm], queueOnFailure: true)
    }

    // MARK: - WCSessionDelegate

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        if let error {
            logger.error("activation error: \(error.localizedDescription, privacy: .public)")
        }
        guard activationState == .activated else { return }
        pushFullHistory()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        guard session.isReachable else { return }
        pushFullHistory()
    }

    // MARK: - Receive requests from phone

    // WCSession removes the temporary file on return. Read it synchronously
    // and follow exactly the same validation and receipt path as a message.
    func session(_ session: WCSession, didReceive file: WCSessionFile) {
        guard let metadata = file.metadata, metadata["key"] as? String == MatchSyncKey.singleMatch else { return }
        let id = SyncIncomingPayload.transferID(metadata)
        guard let data = try? Data(contentsOf: file.fileURL) else {
            sendReceipt(id, saved: false)
            return
        }
        handle(MatchSyncPayloadBuilder.singleRecordPayload(data: data, transferID: id))
    }

    private func sendReceipt(_ id: UUID?, saved: Bool) {
        guard let id else { return }
        transport.sendControl(MatchSyncPayloadBuilder.watchTransferReceipt(id, saved: saved), queueOnFailure: true)
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        handle(userInfo)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handle(message)
    }

    func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        // Only the interactive delegate accepts resume intent. The normal
        // background decoder ignores it, even if a stale payload is delivered.
        if message[MatchSyncKey.resumeRequest] != nil {
            DispatchQueue.main.async {
                guard let request = SyncIncomingPayload.resumeRequest(message),
                      let present = self.onResumeRequest else { replyHandler([:]); return }
                present(request) { outcome in
                    let live = outcome == .resumed ? (self.onLiveRequest?(LiveMatchRequest())).map(self.stamped) : nil
                    let reply = WatchResumeReply(id: request.id, outcome: outcome, live: live)
                    replyHandler((try? MatchSyncPayloadBuilder.resumeReply(reply)) ?? [:])
                }
            }
            return
        }
        if let data = message[MatchSyncKey.liveRequest] as? Data {
            DispatchQueue.main.async {
                let reply: LiveMatchReply
                var archiveRecord: MatchRecord?
                if data.count <= matchSyncUserInfoSizeLimit,
                   let request = try? JSONDecoder().decode(LiveMatchRequest.self, from: data) {
                    reply = self.onLiveRequest?(request)
                        ?? LiveMatchReply(state: nil, message: "Watch is starting. Try opening the scoreboard again.")
                    // An explicit refresh also catches up the full archive. The
                    // compact reply itself must never erase its point history.
                    if request.action == nil, reply.state != nil { archiveRecord = self.onCurrentLiveRecord?() }
                } else {
                    reply = LiveMatchReply(state: nil, message: "Invalid scoring request.")
                }
                let stampedReply = self.stamped(reply)
                let payload = (try? MatchSyncPayloadBuilder.liveReply(stampedReply)) ?? [:]
                self.updateContextIfChanged(state: stampedReply.state, payload: payload)
                replyHandler(payload)
                if let record = archiveRecord { self.transport.sendRecordReliable(record) }
            }
            return
        }
        handle(message)
        replyHandler([:])
    }

    private func stamped(_ reply: LiveMatchReply) -> LiveMatchReply {
        liveSequence += 1
        return LiveMatchReply(state: reply.state, message: reply.message,
                              sessionID: liveSessionID, sequence: liveSequence)
    }

    private func updateContextIfChanged(state: LiveMatchState?, payload: [String: Any]) {
        guard let state, !payload.isEmpty, lastPublishedContextState != state else { return }
        if transport.updateApplicationContext(payload) {
            lastPublishedContextState = state
        }
    }

    /// Always schedule after the current scoring mutation has finished.
    /// Updates `applicationContext` as well as sending a live message so points
    /// scored while Bluetooth is off still sync on reconnect even when the
    /// Watch screen dims and `isReachable` stays false.
    private func publishLiveState(includeFullRecord: Bool = false) {
        DispatchQueue.main.async {
            guard let reply = self.onLiveRequest?(LiveMatchRequest()),
                  let payload = try? MatchSyncPayloadBuilder.liveReply(self.stamped(reply)) else { return }
            self.updateContextIfChanged(state: reply.state, payload: payload)
            self.transport.sendControl(payload, queueOnFailure: false)
            if includeFullRecord, let record = self.onCurrentLiveRecord?() {
                self.transport.sendRecordReliable(record)
            }
        }
    }

    // MARK: - Private

    /// Internal so Watch target tests can drive incoming control events
    /// without constructing a real `WCSession`.
    func handle(_ payload: [String: Any]) {
        for event in SyncIncomingPayload.decode(payload) {
            switch event {
            case .requestFullHistory, .ping:
                pushFullHistory()
            case .userBirthYear(let year):
                DispatchQueue.main.async {
                    UserDefaults.standard.set(year, forKey: "userBirthYear")
                    NotificationCenter.default.post(
                        name: .pulseCoachSettingsChanged,
                        object: nil
                    )
                }
            case .userMaxHROverride(let bpm):
                DispatchQueue.main.async {
                    UserDefaults.standard.set(bpm, forKey: "userMaxHROverride")
                    NotificationCenter.default.post(
                        name: .pulseCoachSettingsChanged,
                        object: nil
                    )
                }
            case .selectedTheme(let rawValue):
                DispatchQueue.main.async { self.onThemeReceived?(rawValue) }
            case .statsTrackingEnabled(let v):
                DispatchQueue.main.async { self.onStatsTrackingReceived?(v) }
            case .workoutSessionEnabled:
                break
            case .checkChangeover(let v):
                DispatchQueue.main.async { self.onChangeoverReceived?(v) }
            case .swipeHapticsEnabled(let v):
                // Written straight to UserDefaults: the views read it with
                // @AppStorage, so they redraw, and no setter runs to echo it back.
                DispatchQueue.main.async { ScoreInputHaptics.storeIncoming(v) }
            case .announcementsEnabled(let v):
                DispatchQueue.main.async { self.onAnnouncementsReceived?(v) }
            case .iPhoneInputEnabled(let v):
                DispatchQueue.main.async {
                    self.onIPhoneInputReceived?(v)
                    self.publishLiveState()
                }
            case .playerName(let v):
                DispatchQueue.main.async { self.onPlayerNameReceived?(v) }
            case .announcedName(let v):
                // Written straight to UserDefaults: HomeView reads it with
                // @AppStorage and ScoreViewModel at speak time, so no setter
                // runs to echo it back.
                DispatchQueue.main.async {
                    let defaults = UserDefaults.standard
                    guard defaults.string(forKey: MatchSyncKey.announcedName) != v else { return }
                    defaults.set(v, forKey: MatchSyncKey.announcedName)
                }
            case .scoreCommand(let cmd, let matchID):
                DispatchQueue.main.async { self.onScoreCommandReceived?(cmd, matchID) }
            case .statAction(let action, let outcome, let endingShot):
                DispatchQueue.main.async {
                    self.onStatActionReceived?(action, outcome, endingShot)
                }
            case .deleteMatchOnWatch(let id):
                // Phone asked to free this match from the watch only; the phone
                // keeps its own archive copy. Remove locally and re-publish the
                // manifest so the phone's badge flips to "iPhone only".
                historyStore.removeMatch(id: id)
                sendManifest()
            case .singleMatch(let record):
                let transferID = SyncIncomingPayload.transferID(payload)
                // A delayed transfer must never recreate the live match in history.
                if record.isInProgress && record.id == currentLiveID {
                    sendReceipt(transferID, saved: false)
                    publishLiveState()
                    continue
                }
                if !(record.isInProgress && transferID != nil),
                   let history = historyStore.loadHistoryOrNil(),
                   WatchHistory.needsArchivePush(beforeSaving: record, in: history) {
                    sendFullHistory(history)
                }
                let saved = historyStore.receiveFromPhone(record, explicit: transferID != nil)
                sendReceipt(transferID, saved: saved)
                sendManifest()
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: .watchMatchHistoryDidChange, object: nil)
                    if !record.isInProgress {
                        self.onCompletedMatchReceived?(record)
                    }
                }
            case .matchTagsUpdate(let id, let tags):
                // Metadata only. Never routed through appendMatch (hides write
                // failures) or .singleMatch (would complete a live match), and
                // never creates a record: an ID the watch doesn't hold is a
                // no-op, and the phone's reconciliation resends later.
                let saved = historyStore.updateTags(id: id, tags: tags)
                DispatchQueue.main.async {
                    self.onMatchTagsReceived?(id, tags)
                    if saved != nil {
                        NotificationCenter.default.post(name: .watchMatchHistoryDidChange, object: nil)
                    }
                }
            case .matchTypeUpdate(let id, let revision):
                // Metadata only on completed records the watch already holds; never
                // creates a record or touches a live/in-progress match.
                let saved = historyStore.updateMatchType(id: id, revision: revision)
                if saved != nil {
                    DispatchQueue.main.async {
                        NotificationCenter.default.post(name: .watchMatchHistoryDidChange, object: nil)
                    }
                }
            case .decodeError(let key, let error):
                if key == MatchSyncKey.singleMatch {
                    sendReceipt(SyncIncomingPayload.transferID(payload), saved: false)
                }
                logger.error("decode error for \(key, privacy: .public): \(error.localizedDescription, privacy: .public)")
            default:
                break
            }
        }
    }
}

extension Notification.Name {
    static let pulseCoachSettingsChanged = Notification.Name("PulseCoachSettingsChanged")
    static let watchMatchHistoryDidChange = Notification.Name("WatchMatchHistoryDidChange")
}
