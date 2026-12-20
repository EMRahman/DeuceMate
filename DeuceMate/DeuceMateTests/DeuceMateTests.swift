//
//  DeuceMateTests.swift
//  DeuceMateTests
//

import Dispatch
import Foundation
import Testing
import DeuceMateCore
@testable import DeuceMate

final class FakePhoneSyncSession: MatchSyncSessing {
    var isActivated = false
    var isReachable = true
    var resumeResponse: ((WatchResumeRequest) -> WatchResumeReply)?
    private(set) var sentMessages: [[String: Any]] = []

    func sendMessage(
        _ message: [String: Any],
        replyHandler: (([String: Any]) -> Void)?,
        errorHandler: ((Error) -> Void)?
    ) {
        sentMessages.append(message)
        if let request = SyncIncomingPayload.resumeRequest(message), let resumeResponse {
            replyHandler?((try? MatchSyncPayloadBuilder.resumeReply(resumeResponse(request))) ?? [:])
        } else {
            replyHandler?([:])
        }
    }

    func queueUserInfo(_ userInfo: [String: Any]) {}
    func transferFile(at url: URL, metadata: [String: Any]?) {}
}

struct DeuceMateTests {
    @MainActor
    @Test func unsupportedWatchConnectivityLeavesConnectingState() {
        var didTryToActivate = false
        var didScheduleTimeout = false
        let service = PhoneMatchSyncService(
            isSessionSupported: { false },
            activateSession: { _ in didTryToActivate = true },
            scheduleAfter: { _, _ in didScheduleTimeout = true }
        )

        service.beginSessionActivation()

        #expect(service.isActivating == false)
        #expect(service.activationState == "Unavailable")
        #expect(service.isActivationUnavailable)
        #expect(didTryToActivate == false)
        #expect(didScheduleTimeout == false)
    }

    @MainActor
    @Test func activationTimeoutLeavesConnectingState() {
        var scheduledWorkItem: DispatchWorkItem?
        let service = PhoneMatchSyncService(
            isSessionSupported: { true },
            activateSession: { _ in },
            scheduleAfter: { _, workItem in scheduledWorkItem = workItem }
        )

        service.beginSessionActivation()
        #expect(service.isActivating)
        #expect(service.activationState == "Activating")

        scheduledWorkItem?.perform()

        #expect(service.isActivating == false)
        #expect(service.activationState == "Timed Out")
        #expect(service.isActivationUnavailable)
    }

    @MainActor
    @Test func resolvedActivationIsNotReplacedByTimeout() {
        var scheduledWorkItem: DispatchWorkItem?
        let service = PhoneMatchSyncService(
            isSessionSupported: { true },
            activateSession: { _ in },
            scheduleAfter: { _, workItem in scheduledWorkItem = workItem }
        )

        service.beginSessionActivation()
        service.finishActivation(state: "Activated")
        scheduledWorkItem?.perform()

        #expect(service.isActivating == false)
        #expect(service.activationState == "Activated")
        #expect(service.isActivationUnavailable == false)
    }

    @MainActor
    @Test func resumeWaitsForSpecificSaveAndOpensOnlyMatchingLiveRecord() async throws {
        let session = FakePhoneSyncSession()
        session.isActivated = true
        let service = PhoneMatchSyncService(scheduleAfter: { _, _ in }, transport: MatchSyncTransport(session: session))
        let record = Self.liveRecord(id: UUID())
        var progress: [PhoneMatchSyncService.ResumeProgress] = []
        session.resumeResponse = { WatchResumeReply(id: $0.id, outcome: .missing) }
        service.resumeOnWatch(record) { progress.append($0) }
        await Task.yield()
        #expect(progress == [.confirming, .transferring])
        let id = try #require(session.sentMessages.compactMap(SyncIncomingPayload.transferID).first)
        service.handle([.watchTransferReceipt(UUID(), saved: true)])
        await Task.yield()
        #expect(progress.last == .transferring)
        let state = LiveMatchState(record: record, inputEnabled: false)
        session.resumeResponse = { WatchResumeReply(id: $0.id, outcome: .resumed,
            live: LiveMatchReply(state: state, sessionID: UUID(), sequence: 1)) }
        service.handle([.watchTransferReceipt(id, saved: true)])
        for _ in 0..<8 where progress.last != .resumed { await Task.yield() }
        #expect(progress == [.confirming, .transferring, .confirming, .resumed])
        #expect(service.liveState?.record?.id == record.id)
        #expect(session.sentMessages.compactMap(SyncIncomingPayload.resumeRequest).count == 2)
        #expect(session.sentMessages.compactMap(SyncIncomingPayload.transferID).count == 1)
    }

    @MainActor
    @Test func resumeOfflineOrExpiredNeverRestartsFromLateTransfer() async throws {
        let session = FakePhoneSyncSession()
        session.isActivated = true
        session.isReachable = false
        var timeout: DispatchWorkItem?
        let service = PhoneMatchSyncService(scheduleAfter: { seconds, item in
            if seconds == WatchResumeRequest.lifetime { timeout = item }
        }, transport: MatchSyncTransport(session: session))
        let record = Self.liveRecord(id: UUID())
        var progress: [PhoneMatchSyncService.ResumeProgress] = []
        service.resumeOnWatch(record) { progress.append($0) }
        #expect(session.sentMessages.isEmpty)
        session.isReachable = true
        session.resumeResponse = { WatchResumeReply(id: $0.id, outcome: .missing) }
        service.resumeOnWatch(record) { progress.append($0) }
        await Task.yield()
        let transfer = try #require(session.sentMessages.compactMap(SyncIncomingPayload.transferID).first)
        timeout?.perform()
        service.handle([.watchTransferReceipt(transfer, saved: true)])
        await Task.yield()
        #expect(session.sentMessages.compactMap(SyncIncomingPayload.resumeRequest).count == 1)
        #expect(service.onWatchIDs.contains(record.id))
        #expect(!progress.contains(.resumed))
        #expect(service.activeMatchID == nil)
    }

    @MainActor
    @Test func explicitTransferTimeoutRetryAndLateReceipts() async throws {
        let session = FakePhoneSyncSession()
        var timeout: DispatchWorkItem?
        let service = PhoneMatchSyncService(
            scheduleAfter: { _, item in timeout = item },
            transport: MatchSyncTransport(session: session)
        )
        let record = Self.liveRecord(id: UUID())
        service.sendMatchToWatch(record)
        #expect(service.transferStatus[record.id] == .waiting)
        let activationTimeout = timeout
        session.isActivated = true
        service.flushRecordsAwaitingActivation()
        activationTimeout?.perform()
        let first = try #require(SyncIncomingPayload.transferID(session.sentMessages[0]))
        #expect(service.transferStatus[record.id] == .sending)
        timeout?.perform()
        #expect(service.transferStatus[record.id] == .unconfirmed)
        service.sendMatchToWatch(record)
        let second = try #require(SyncIncomingPayload.transferID(session.sentMessages[1]))
        service.handle([.watchTransferReceipt(first, saved: true)])
        await Task.yield()
        #expect(service.transferStatus[record.id] == .sending)
        #expect(!service.onWatchIDs.contains(record.id))
        service.handle([.watchTransferReceipt(second, saved: false)])
        await Task.yield()
        #expect(service.transferStatus[record.id] == .failed)
        service.sendMatchToWatch(record)
        let third = try #require(SyncIncomingPayload.transferID(session.sentMessages[2]))
        service.handle([.watchTransferReceipt(third, saved: true)])
        await Task.yield()
        #expect(service.transferStatus[record.id] == nil)
        #expect(service.onWatchIDs.contains(record.id))
    }

    @MainActor
    @Test func recordPushBeforeActivationFlushesLatestVersionAfterActivation() throws {
        let session = FakePhoneSyncSession()
        let service = PhoneMatchSyncService(
            isSessionSupported: { true },
            activateSession: { _ in },
            scheduleAfter: { _, _ in },
            transport: MatchSyncTransport(session: session)
        )
        let id = UUID()
        let earlier = Self.liveRecord(id: id)
        var latest = earlier
        latest.currentPointsMe = 2

        service.sendMatchToWatch(earlier)
        service.sendMatchToWatch(latest)
        #expect(session.sentMessages.isEmpty)

        session.isActivated = true
        service.flushRecordsAwaitingActivation()

        let data = try #require(session.sentMessages.first?[MatchSyncKey.singleMatch] as? Data)
        let sent = try MatchSyncMessage.decode(data)
        #expect(session.sentMessages.count == 1)
        #expect(sent.id == id)
        #expect(sent.currentPointsMe == 2)
    }

    @MainActor
    @Test func emptyWatchManifestCompletesSyncAndPublishesZeroMatches() async {
        let service = PhoneMatchSyncService(
            isSessionSupported: { true },
            activateSession: { _ in },
            scheduleAfter: { _, _ in }
        )

        service.handle([.watchManifest([])])
        await drainMainQueue()

        #expect(service.lastSyncDate != nil)
        #expect(service.watchMatchIDs.isEmpty)
    }

    @MainActor
    @Test func swipeVibrationToggleIsPushedToTheWatchUnderItsWireKey() throws {
        let session = FakePhoneSyncSession()
        session.isActivated = true
        let service = PhoneMatchSyncService(
            isSessionSupported: { true },
            activateSession: { _ in },
            scheduleAfter: { _, _ in },
            transport: MatchSyncTransport(session: session)
        )

        service.pushSwipeHapticsEnabled(true)

        let message = try #require(session.sentMessages.first)
        #expect(session.sentMessages.count == 1)
        #expect(message[MatchSyncKey.swipeHapticsEnabled] as? Bool == true)
    }

    @MainActor
    @Test func incomingSwipeVibrationIsStoredUnderTheSettingKey() async {
        let key = MatchSyncKey.swipeHapticsEnabled
        let previous = UserDefaults.standard.object(forKey: key)
        defer {
            if let previous { UserDefaults.standard.set(previous, forKey: key) }
            else { UserDefaults.standard.removeObject(forKey: key) }
        }
        let service = PhoneMatchSyncService(
            isSessionSupported: { true },
            activateSession: { _ in },
            scheduleAfter: { _, _ in }
        )

        service.handle([.swipeHapticsEnabled(true)])
        await drainMainQueue()
        #expect(UserDefaults.standard.bool(forKey: key) == true)

        service.handle([.swipeHapticsEnabled(false)])
        await drainMainQueue()
        #expect(UserDefaults.standard.bool(forKey: key) == false)
    }

    @MainActor
    @Test func watchInstallationStateCanRefreshAfterActivation() {
        let service = PhoneMatchSyncService(
            isSessionSupported: { true },
            activateSession: { _ in },
            scheduleAfter: { _, _ in }
        )

        service.updatePublishedWatchState(
            isPaired: true,
            isWatchAppInstalled: false,
            isReachable: false,
            transfers: (userInfo: 0, files: 0)
        )
        #expect(service.isWatchAppInstalled == false)

        service.updatePublishedWatchState(
            isPaired: true,
            isWatchAppInstalled: true,
            isReachable: true,
            transfers: (userInfo: 1, files: 2)
        )

        #expect(service.isPaired)
        #expect(service.isWatchAppInstalled)
        #expect(service.isWatchReachable)
        #expect(service.pendingTransferCount == 3)
    }

    @Test func syncCompletionShowsCountsAndFreshWatchRestoreGuidance() {
        let emptyWatch = SettingsView.syncCompletionMessage(iPhoneCount: 3, watchCount: 0)
        #expect(emptyWatch.contains("iPhone: 3 matches"))
        #expect(emptyWatch.contains("Apple Watch: 0 matches"))
        #expect(emptyWatch.contains("fresh Apple Watch starts empty"))
        #expect(emptyWatch.contains("open it and choose Sync to Watch"))

        let populatedWatch = SettingsView.syncCompletionMessage(iPhoneCount: 3, watchCount: 1)
        #expect(populatedWatch.contains("iPhone: 3 matches"))
        #expect(populatedWatch.contains("Apple Watch: 1 match"))
        #expect(populatedWatch.contains("fresh Apple Watch") == false)
    }

    @MainActor
    @Test func manualEntryFooterDescribesPairedAndUnpairedBehavior() {
        let paired = ManualMatchEntryView.saveFooterText(isWatchPaired: true)
        let unpaired = ManualMatchEntryView.saveFooterText(isWatchPaired: false)

        #expect(paired.contains("Apple Watch"))
        #expect(paired.contains("resume scoring"))
        #expect(unpaired.contains("saved as in progress on this iPhone"))
        #expect(unpaired.contains("without an Apple Watch"))
    }

    // MARK: - Storage badging while a match is still on the wire

    /// The reported bug: a match scored on the Watch showed "iPhone only" in the
    /// archive for a few moments after it ended. The phone learns about it from
    /// in-progress checkpoints, which the mirror excludes and which the Watch's
    /// manifest cannot list until the match finishes — so nothing knew the Watch
    /// held it. A received record is proof, so it must badge as on-Watch at once.
    @MainActor @Test func inProgressCheckpointMarksTheMatchAsHeldOnTheWatch() async {
        let service = PhoneMatchSyncService(
            isSessionSupported: { true },
            activateSession: { _ in },
            scheduleAfter: { _, _ in }
        )
        let id = UUID()

        service.handle([.singleMatch(Self.liveRecord(id: id))])
        await drainMainQueue()

        #expect(
            service.onWatchIDs.contains(id),
            "A checkpoint received from the Watch proves the Watch holds the match"
        )
    }

    /// The optimism must not outlive the evidence: once the match is no longer
    /// live, a manifest that omits it means it was deleted on the Watch.
    @MainActor @Test func manifestRetiresAReportedMatchTheWatchNoLongerHolds() async {
        let service = PhoneMatchSyncService(
            isSessionSupported: { true },
            activateSession: { _ in },
            scheduleAfter: { _, _ in }
        )
        let id = UUID()

        service.handle([.singleMatch(Self.liveRecord(id: id))])
        await drainMainQueue()
        #expect(service.onWatchIDs.contains(id))

        service.handle([.watchManifest([])])
        await drainMainQueue()

        #expect(
            service.onWatchIDs.contains(id) == false,
            "An empty manifest with no live match retires the optimistic id"
        )
    }

    /// …but a manifest arriving *during* the match must not retire the live one,
    /// which is legitimately absent from the Watch's saved history.
    @MainActor @Test func manifestDuringALiveMatchKeepsItBadgedOnTheWatch() async {
        let service = PhoneMatchSyncService(
            isSessionSupported: { true },
            activateSession: { _ in },
            scheduleAfter: { _, _ in }
        )
        let id = UUID()

        service.handle([.activeMatchID(id), .singleMatch(Self.liveRecord(id: id))])
        await drainMainQueue()

        service.handle([.watchManifest([])])
        await drainMainQueue()

        #expect(
            service.onWatchIDs.contains(id),
            "The live match is not in the Watch's history yet — its omission is expected"
        )
    }

    /// An in-progress checkpoint, as the Watch sends on every point.
    private static func liveRecord(id: UUID) -> MatchRecord {
        MatchRecord(
            id: id,
            startTime: Date(timeIntervalSince1970: 1_000),
            endTime: nil,
            setScores: [SetScore(gamesMe: 2, gamesOpponent: 1)],
            stats: [],
            iWon: nil
        )
    }

    @MainActor
    private func drainMainQueue() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                continuation.resume()
            }
        }
    }
}
