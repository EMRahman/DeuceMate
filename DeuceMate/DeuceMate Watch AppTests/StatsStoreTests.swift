//
//  StatsStoreTests.swift
//  DeuceMate Watch AppTests
//
//  Exercises the real `StatsStore` (not the in-memory mock) against a temp file,
//  covering the invariant that a failed/corrupt read is never treated as an
//  empty archive and never overwrites stored matches (mirrors PhoneStatsStore).
//

import Foundation
import DeuceMateCore
import Testing
@testable import DeuceMate_Watch_App

struct StatsStoreTests {

    // MARK: - Helpers

    /// A unique temp file URL that does not yet exist on disk.
    private func makeTempURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("statsstore-test-\(UUID().uuidString).json")
    }

    private func writeCorrupt(to url: URL) throws {
        try Data("not valid json {{{".utf8).write(to: url)
    }

    /// Each call gets a distinct `id` from `MatchRecord`'s default `UUID()`.
    private func makeRecord() -> MatchRecord {
        MatchRecord(
            startTime: Date(timeIntervalSince1970: 1_000_000),
            setScores: [],
            stats: []
        )
    }

    @Test func existingArchiveLoadsByFinishWithoutRewritingAndRetentionKeepsNewCompletion() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let longRunning = MatchRecord(startTime: base, endTime: base.addingTimeInterval(100_000), setScores: [], stats: [], iWon: true)
        #expect(WatchHistory.completedCap == 25)
        let others = (1...WatchHistory.completedCap).map { i in MatchRecord(startTime: base.addingTimeInterval(Double(i * 100)), endTime: base.addingTimeInterval(Double(i * 100 + 60)), setScores: [], stats: [], iWon: true) }
        let original = try JSONEncoder().encode(others + [longRunning])
        try original.write(to: url)
        let store = StatsStore(fileURL: url)
        #expect(store.loadHistory().first?.id == longRunning.id)
        #expect(try Data(contentsOf: url) == original)
        store.appendMatch(longRunning)
        #expect(store.loadHistory().count == WatchHistory.completedCap)
        #expect(store.loadHistory().last?.id == others[1].id)
        #expect(store.loadHistory().first?.id == longRunning.id)
    }

    @Test func independentLimitsKeepOldUnfinishedMatchesUntilTheirOwnListFills() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StatsStore(fileURL: url)
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let pending = (0..<16).map {
            MatchRecord(startTime: base.addingTimeInterval(Double($0)), setScores: [], stats: [])
        }
        let draws = (1...26).map {
            MatchRecord(startTime: base, endTime: base.addingTimeInterval(Double(100 + $0)),
                        setScores: [], stats: [])
        }
        store.saveHistory(Array(pending.prefix(15)))
        #expect(WatchHistory.needsArchivePush(beforeSaving: pending[15], in: store.loadHistory()))
        #expect(!WatchHistory.needsArchivePush(beforeSaving: draws[0], in: store.loadHistory()))
        for draw in draws { #expect(store.appendMatchDurably(draw)) }
        let full = store.loadHistory()
        #expect(full.count == 40)
        #expect(full.filter(\.isInProgress).count == 15)
        #expect(full.last?.id == pending[0].id)
        #expect(!full.contains { $0.id == draws[0].id })
        #expect(store.appendMatchDurably(pending[15]))
        #expect(store.loadHistory().last?.id == pending[1].id)
        #expect(!store.appendMatchDurably(pending[0]))

        let saved = try #require(store.completeStoredMatch(id: pending[1].id, at: base.addingTimeInterval(200)))
        #expect(saved.first?.id == pending[1].id)
        #expect(saved.filter(\.isInProgress).count == 14)
        #expect(saved.count == 39)
        #expect(!saved.contains { $0.id == draws[1].id })
        #expect(StatsStore(fileURL: url).loadHistory() == saved)
    }

    @Test func phoneTransferReportsLimitWhenFifteenUnfinishedOrTwentyFiveCompletedFillWatch() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StatsStore(fileURL: url)
        let oldPending = makeRecord()
        let recentPending = (1...WatchHistory.inProgressCap).map {
            MatchRecord(startTime: oldPending.startTime.addingTimeInterval(Double($0)), setScores: [], stats: [])
        }
        store.saveHistory(recentPending)
        let before = try Data(contentsOf: url)

        #expect(store.receiveFromPhone(oldPending) == .failed(.inProgressLimit))
        #expect(try Data(contentsOf: url) == before)
        #expect(!FileManager.default.fileExists(atPath: url.appendingPathExtension("protected").path))

        // Removing or finishing one unfinished match makes room for the transfer.
        store.removeMatch(id: recentPending[0].id)
        #expect(store.receiveFromPhone(oldPending) == .saved)
        #expect(store.loadHistory().contains { $0.id == oldPending.id })

        let oldCompleted = MatchRecord(startTime: oldPending.startTime,
                                       endTime: oldPending.startTime.addingTimeInterval(30),
                                       setScores: [], stats: [], iWon: true)
        let recentCompleted = (1...WatchHistory.completedCap).map { i in
            MatchRecord(startTime: oldPending.startTime.addingTimeInterval(Double(i * 100)),
                        endTime: oldPending.startTime.addingTimeInterval(Double(i * 100 + 60)),
                        setScores: [], stats: [], iWon: true)
        }
        store.saveHistory(recentCompleted)
        #expect(store.receiveFromPhone(oldCompleted) == .failed(.completedLimit))
    }

    @Test func watchReceiptsReflectActualStorageLimitAndRejectLiveDuplicates() throws {
        final class Session: MatchSyncSessing {
            let isActivated = true
            let isReachable = false
            var events: [SyncIncomingEvent] = []
            func sendMessage(_ message: [String: Any], replyHandler: (([String: Any]) -> Void)?,
                             errorHandler: ((Error) -> Void)?) {}
            func queueUserInfo(_ payload: [String: Any]) { events += SyncIncomingPayload.decode(payload) }
            func transferFile(at url: URL, metadata: [String: Any]?) {}
        }
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let record = makeRecord()
        let id = UUID()
        let payload = MatchSyncPayloadBuilder.singleRecordPayload(data: try MatchSyncMessage.encode(record), transferID: id)
        let session = Session()
        let store = StatsStore(fileURL: url)
        let service = WatchMatchSyncService(historyStore: store, transport: MatchSyncTransport(session: session))
        service.liveMatchDidChange(record.id)
        service.handle(payload)
        #expect(session.events.contains(.watchTransferReceipt(id, saved: false, reason: nil)))
        #expect(store.loadHistory().isEmpty)
        service.liveMatchDidChange(nil)
        session.events = []
        service.handle(payload)
        #expect(session.events.contains(.watchTransferReceipt(id, saved: true, reason: nil)))
        #expect(store.loadHistory().first?.id == record.id)

        // When 15 newer unfinished matches already fill the Watch, an older transfer
        // returns an explicit inProgressLimit receipt.
        let newer = (1...WatchHistory.inProgressCap).map {
            MatchRecord(startTime: record.startTime.addingTimeInterval(Double($0)), setScores: [], stats: [])
        }
        store.saveHistory(newer)
        session.events = []
        service.handle(payload)
        #expect(session.events.contains(.watchTransferReceipt(id, saved: false, reason: .inProgressLimit)))

        let failing = StatsStore(fileURL: url, writeHistory: { _, _ in throw CocoaError(.fileWriteUnknown) })
        let newestRecord = MatchRecord(startTime: Date(), setScores: [], stats: [])
        let newestPayload = MatchSyncPayloadBuilder.singleRecordPayload(
            data: try MatchSyncMessage.encode(newestRecord), transferID: id
        )
        session.events = []
        WatchMatchSyncService(historyStore: failing, transport: MatchSyncTransport(session: session)).handle(newestPayload)
        #expect(session.events.contains(.watchTransferReceipt(id, saved: false, reason: nil)))
    }

    // MARK: - Absent file == genuinely empty

    @Test func absentFileLoadsAsEmpty() {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StatsStore(fileURL: url)

        #expect(store.loadHistoryOrNil() == [])   // [] means "no history yet"…
        #expect(store.loadHistory() == [])
    }

    @Test func appendWritesWhenArchiveIsGenuinelyEmpty() {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StatsStore(fileURL: url)
        let record = makeRecord()

        // A fresh install (absent file → []) must still allow the first append —
        // the guard only blocks unreadable archives, not empty ones.
        store.appendMatch(record)
        #expect(store.loadHistory() == [record])
    }

    // MARK: - Corrupt file == unreadable (nil), never empty

    @Test func corruptFileLoadsAsNil() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try writeCorrupt(to: url)
        let store = StatsStore(fileURL: url)

        #expect(store.loadHistoryOrNil() == nil)   // …nil means "exists but unreadable"
        #expect(store.loadHistory() == [])         // UI read paths still degrade to []
    }

    @Test func appendDoesNotOverwriteCorruptFile() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try writeCorrupt(to: url)
        let before = try Data(contentsOf: url)
        let store = StatsStore(fileURL: url)

        store.appendMatch(makeRecord())

        // The corrupt bytes must be untouched — a transient read failure must not
        // clobber the archive with a single-record (or empty) history.
        let after = try Data(contentsOf: url)
        #expect(after == before)
        #expect(store.loadHistoryOrNil() == nil)
    }

    @Test func removeDoesNotOverwriteCorruptFile() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try writeCorrupt(to: url)
        let before = try Data(contentsOf: url)
        let store = StatsStore(fileURL: url)

        store.removeMatch(id: UUID())

        let after = try Data(contentsOf: url)
        #expect(after == before)
        #expect(store.loadHistoryOrNil() == nil)
    }

    @Test func version1EnvelopeLoadsAndFutureVersionRefusesOverwrite() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let record = makeRecord()
        let v1Envelope = try PersistedArchiveCodec.encodeEnvelope(
            [record],
            format: PersistedArchiveCodec.historyFormat
        )
        try v1Envelope.write(to: url)
        let store = StatsStore(fileURL: url)

        #expect(store.loadHistoryOrNil() == [record])

        let v2Envelope = Data("""
        {"format":"deucemate.matchHistory","schemaVersion":2,"items":[{"id":"not-a-uuid","outcome":"smash"}]}
        """.utf8)
        try v2Envelope.write(to: url)

        #expect(store.loadHistoryOrNil() == nil)
        #expect(!store.appendMatchDurably(makeRecord()))
        store.removeMatch(id: record.id)
        #expect(try Data(contentsOf: url) == v2Envelope)
    }

    // MARK: - Valid data round-trips

    @Test func validHistoryRoundTrips() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StatsStore(fileURL: url)
        let records = [makeRecord(), makeRecord()].sorted(by: MatchChronology.newestFirst)

        store.saveHistory(records)

        #expect(store.loadHistoryOrNil() == records)
        #expect(store.loadHistory() == records)
        #expect(try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
    }

    @Test func repeatedWritesReapplyBackupExclusion() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StatsStore(fileURL: url)

        store.saveHistory([makeRecord()])
        var values = URLResourceValues()
        values.isExcludedFromBackup = false
        var mutableURL = url
        try mutableURL.setResourceValues(values)
        #expect(try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == false)

        store.saveHistory([makeRecord(), makeRecord()])
        #expect(try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
    }

    @Test func initializerExcludesAnExistingArchiveDuringUpgrade() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try JSONEncoder().encode([makeRecord()]).write(to: url)
        #expect(try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup != true)

        _ = StatsStore(fileURL: url)

        #expect(try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
    }

    // MARK: - Confirmed history completion

    @Test func completionPersistsDrawAndReturnsExactlyTheSavedHistory() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StatsStore(fileURL: url)
        let record = makeRecord()
        let other = makeRecord()
        store.saveHistory([record, other])
        let end = Date(timeIntervalSince1970: 2_000_000)

        let saved = try #require(store.completeStoredMatch(id: record.id, at: end))

        #expect(saved == [record.endingAtCurrentScore(at: end), other])
        #expect(saved[0].endTime == end)
        #expect(saved[0].iWon == nil)
        #expect(!saved[0].isInProgress)
        #expect(StatsStore(fileURL: url).loadHistoryOrNil() == saved)
        #expect(try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
    }

    @Test func completionDoesNotCreateAnAbsentArchive() {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StatsStore(fileURL: url)

        #expect(store.completeStoredMatch(id: UUID(), at: Date()) == nil)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func completionDoesNotRewriteAnAlreadyCompletedRecord() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StatsStore(fileURL: url)
        let completed = makeRecord().endingAtCurrentScore(at: Date(timeIntervalSince1970: 2_000_000))
        store.saveHistory([completed])
        let before = try Data(contentsOf: url)

        #expect(store.completeStoredMatch(id: completed.id, at: Date()) == nil)
        #expect(try Data(contentsOf: url) == before)
    }

    enum CompletionFailure: CaseIterable {
        case unreadableArchive, missingRecord, failedWrite
    }

    @MainActor
    @Test(arguments: CompletionFailure.allCases)
    func completionFailureDoesNotDismissOrSync(_ failure: CompletionFailure) throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let sheetSnapshot = makeRecord()
        let other = makeRecord()
        try JSONEncoder().encode([sheetSnapshot, other]).write(to: url)
        var writeAttempts = 0
        let store = StatsStore(fileURL: url, writeHistory: { records, fileURL in
            writeAttempts += 1
            if failure == .failedWrite { throw CocoaError(.fileWriteNoPermission) }
            try BackupExcludedFileWriter.write(records, to: fileURL)
        })
        let viewModel = ScoreViewModel(statsStore: store, stateFileURL: makeTempURL())
        let sync = CompletionSyncSpy()
        viewModel.syncService = sync

        // Simulate the archive changing after the history sheet captured its record.
        switch failure {
        case .unreadableArchive:
            try writeCorrupt(to: url)
        case .missingRecord:
            store.removeMatch(id: sheetSnapshot.id)
        case .failedWrite:
            break
        }
        writeAttempts = 0
        let before = try Data(contentsOf: url)

        // MatchStatsView uses this Bool to gate dismissal; false shows its error.
        #expect(!viewModel.endStoredMatchAtCurrentScore(sheetSnapshot))
        #expect(sync.calls.isEmpty)
        #expect(try Data(contentsOf: url) == before)
        #expect(writeAttempts == (failure == .failedWrite ? 1 : 0))
        #expect(viewModel.currentMatchID == nil)
    }

    @MainActor
    @Test func successfulCompletionUsesLatestStoredScoreAndSyncsSavedSnapshot() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StatsStore(fileURL: url)
        let sheetSnapshot = makeRecord()
        var latest = sheetSnapshot
        latest.setScores = [SetScore(gamesMe: 0, gamesOpponent: 0)]
        latest.currentPointsOpponent = 2
        let other = makeRecord()
        store.saveHistory([latest, other])
        let viewModel = ScoreViewModel(statsStore: store, stateFileURL: makeTempURL())
        let sync = CompletionSyncSpy()
        viewModel.syncService = sync

        #expect(viewModel.endStoredMatchAtCurrentScore(sheetSnapshot))

        let saved = try #require(store.loadHistoryOrNil())
        #expect(saved.count == 2)
        #expect(saved[0].id == sheetSnapshot.id)
        #expect(saved[0].currentPointsOpponent == 2)
        #expect(saved[0].iWon == false)
        #expect(!saved[0].isInProgress)
        #expect(saved[1] == other)
        #expect(sync.calls == ["fullHistory"])
        #expect(sync.histories == [saved])
        #expect(viewModel.currentMatchID == nil)
    }

    @MainActor
    @Test func completingPausedMatchAtCompletedCapIncludesEvictedCompletedRecordInSync() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StatsStore(fileURL: url)
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let completed = (0..<WatchHistory.completedCap).map { i in
            MatchRecord(
                startTime: base.addingTimeInterval(Double(i * 100)),
                endTime: base.addingTimeInterval(Double(i * 100 + 60)),
                setScores: [],
                stats: [],
                iWon: true
            )
        }
        let paused = MatchRecord(
            startTime: base.addingTimeInterval(10_000),
            setScores: [SetScore(gamesMe: 2, gamesOpponent: 1)],
            stats: []
        )
        store.saveHistory(completed + [paused])
        let viewModel = ScoreViewModel(statsStore: store, stateFileURL: makeTempURL())
        let sync = CompletionSyncSpy()
        viewModel.syncService = sync

        #expect(viewModel.endStoredMatchAtCurrentScore(paused))

        let saved = try #require(store.loadHistoryOrNil())
        let oldestCompleted = completed[0]
        #expect(saved.count == WatchHistory.completedCap)
        #expect(!saved.contains { $0.id == oldestCompleted.id })
        #expect(sync.calls == ["fullHistory"])
        let pushed = try #require(sync.histories.first)
        #expect(pushed.contains { $0.id == paused.id && !$0.isInProgress })
        #expect(pushed.contains { $0.id == oldestCompleted.id })
    }

    private final class CompletionSyncSpy: MatchSyncService {
        var calls: [String] = []
        var histories: [[MatchRecord]] = []
        var lastSyncDate: Date? { nil }
        func start() { calls.append("start") }
        func sendMatch(_ record: MatchRecord, announcement: String?) { calls.append("match") }
        func clearActiveMatch() { calls.append("clearActiveMatch") }
        func sendFullHistory(_ records: [MatchRecord]) {
            calls.append("fullHistory")
            histories.append(records)
        }
    }
}
