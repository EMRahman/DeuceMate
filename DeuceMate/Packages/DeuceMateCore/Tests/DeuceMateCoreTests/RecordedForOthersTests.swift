// RecordedForOthersTests.swift — a match the recorder scored for someone else
// (`MatchTags.recordedForOthers`). Pins the tag's decoding, merge and caption
// behaviour, and that every cross-match "my stats" consumer leaves the match
// out: Trends, head-to-head, matchups, the previous-match baseline, the
// opponent directory, Game Plan evidence, the review prompt and exports.
// See MATCH_TAGS_PLAN.md §13.
import XCTest
@testable import DeuceMateCore

final class RecordedForOthersTests: XCTestCase {

    private typealias F = TagFixtures

    private let alex = F.player("Alex", id: TagFixtures.uuid(1))
    private let jo = F.player("Jo", id: TagFixtures.uuid(2))
    private let sam = F.player("Sam", id: TagFixtures.uuid(3))

    private func notMine(_ tags: MatchTags) -> MatchTags {
        var copy = tags
        copy.recordedForOthers = true
        return copy
    }

    // MARK: - Tag model

    func test_legacyTagsWithoutTheKey_decodeAsMine() throws {
        let json = #"{"opponents":[],"competitionTypeRaw":"league","updatedAt":0}"#
        let tags = try JSONDecoder().decode(MatchTags.self, from: Data(json.utf8))
        XCTAssertFalse(tags.recordedForOthers)
        XCTAssertEqual(tags.competitionType, .league)
    }

    func test_malformedFlag_degradesToMine_neverFailsTheDecode() throws {
        let json = #"{"opponents":[],"recordedForOthers":"yes","updatedAt":0}"#
        let tags = try JSONDecoder().decode(MatchTags.self, from: Data(json.utf8))
        XCTAssertFalse(tags.recordedForOthers)
    }

    func test_flag_roundTripsThroughAMatchRecord() throws {
        let record = F.record(tags: notMine(F.tags(opponents: [alex])))
        let decoded = try JSONDecoder().decode(MatchRecord.self, from: JSONEncoder().encode(record))
        XCTAssertTrue(decoded.isRecordedForOthers)
        XCTAssertEqual(decoded.tags, record.tags)
    }

    func test_flagAlone_isNotEmpty_andCaptionsTheMatch() {
        let flagOnly = MatchTags(recordedForOthers: true, updatedAt: F.base)
        XCTAssertFalse(flagOnly.isEmpty, "Clear Details must be offered for a flag-only match")
        XCTAssertEqual(flagOnly.displayLine, "Recorded for others")
        XCTAssertEqual(notMine(F.tags(opponents: [alex], competition: .league)).displayLine,
                       "vs Alex · League · Recorded for others")
        XCTAssertEqual(F.tags(opponents: [alex]).displayLine, "vs Alex", "unflagged caption unchanged")
    }

    func test_clear_removesTheFlag() {
        let flagged = notMine(F.tags(opponents: [alex]))
        let cleared = MatchTags.cleared(after: flagged, now: F.base)
        XCTAssertFalse(cleared.recordedForOthers)
        XCTAssertTrue(cleared.isEmpty)
        XCTAssertEqual(MatchTags.merged(flagged, cleared), cleared)
    }

    func test_newerRevision_winsEitherWay() {
        let flagged = notMine(F.tags(opponents: [alex], at: 0))
        let unflagged = F.tags(opponents: [alex], at: 10)
        XCTAssertEqual(MatchTags.merged(flagged, unflagged), unflagged)
        XCTAssertEqual(MatchTags.merged(unflagged, flagged), unflagged)

        let reflagged = flagged.revised(after: unflagged, now: F.base)
        XCTAssertTrue(reflagged.recordedForOthers)
        XCTAssertEqual(MatchTags.merged(unflagged, reflagged), reflagged)
    }

    /// An older build drops the unknown key but keeps the clock: the same
    /// revision must still resolve to the flagged copy, in either order.
    func test_sameRevisionReencodedWithoutTheFlag_neverWins() {
        let revision = UUID()
        let flagged = notMine(F.tags(opponents: [alex], at: 5, revision: revision))
        var lossy = flagged
        lossy.recordedForOthers = false
        XCTAssertTrue(flagged.supersedes(lossy))
        XCTAssertFalse(lossy.supersedes(flagged))
        XCTAssertEqual(MatchTags.merged(flagged, lossy), flagged)
        XCTAssertEqual(MatchTags.merged(lossy, flagged), flagged)
    }

    func test_flag_survivesSanitizingAndSinglesNormalizing() {
        let doubles = notMine(F.tags(opponents: [alex, jo], partner: sam))
        XCTAssertTrue(doubles.sanitized().recordedForOthers)
        XCTAssertTrue(doubles.normalizedForSingles().recordedForOthers)
    }

    func test_pendingWatchUpdates_resendsTheFlagToACopyThatLostIt() {
        let revision = UUID()
        let phone = F.record(id: F.uuid(9), tags: notMine(F.tags(opponents: [alex], revision: revision)))
        var watchCopy = phone
        watchCopy.tags?.recordedForOthers = false
        let updates = MatchTags.pendingWatchUpdates(archive: [phone], watchCopies: [watchCopy], newlyHeld: [])
        XCTAssertEqual(updates, [MatchTagsUpdate(matchID: phone.id, tags: phone.tags!)])
    }

    // MARK: - Head-to-head and matchups

    func test_matchup_isNilForAMatchRecordedForOthers() {
        XCTAssertNotNil(Matchup(record: F.record(tags: F.tags(opponents: [alex]))))
        XCTAssertNil(Matchup(record: F.record(tags: notMine(F.tags(opponents: [alex])))))
        XCTAssertNil(Matchup(record: F.record(type: .doubles,
                                              tags: notMine(F.tags(opponents: [alex, jo], partner: sam)))))
    }

    func test_headToHead_ignoresMatchesRecordedForOthers() {
        let mine = F.record(start: 0, iWon: true, tags: F.tags(opponents: [alex]))
        let theirs = F.record(start: 100, iWon: false, tags: notMine(F.tags(opponents: [alex])))
        let theirsDoubles = F.record(start: 200, iWon: false, type: .doubles,
                                     tags: notMine(F.tags(opponents: [alex, jo], partner: sam)))
        let history = [mine, theirs, theirsDoubles]

        let vsAlex = HeadToHead.record(vs: alex.id, in: history, excluding: nil, matchType: .singles)
        XCTAssertEqual(vsAlex.wins, 1)
        XCTAssertEqual(vsAlex.losses, 0)
        XCTAssertEqual(HeadToHead.record(vs: alex.id, in: history, excluding: nil, matchType: .doubles).played, 0)

        let matchup = Matchup(matchType: .singles, opponentIDs: [alex.id], partnerID: nil)
        XCTAssertEqual(HeadToHead.record(for: matchup, in: history, excluding: nil).played, 1)
        XCTAssertNil(HeadToHead.record(for: theirs, in: history), "a not-mine match has no head-to-head line")
    }

    // MARK: - Previous-match comparison

    func test_baseline_skipsMatchesRecordedForOthers() {
        let current = F.record(start: 1_000, tags: F.tags(opponents: [alex]))
        let theirsRematch = F.record(start: 900, tags: notMine(F.tags(opponents: [alex])))
        let mineRematch = F.record(start: 500, tags: F.tags(opponents: [alex]))
        let history = [current, theirsRematch, mineRematch]
        XCTAssertEqual(PreviousMatchBaseline.select(for: current, in: history).baseline?.id, mineRematch.id)
        XCTAssertEqual(PreviousMatchBaseline.pickerCandidates(for: current, in: history).map(\.id), [mineRematch.id])

        let untagged = F.record(start: 2_000)
        XCTAssertEqual(PreviousMatchBaseline.select(for: untagged, in: [untagged, theirsRematch]), .noHistory)
    }

    func test_baseline_forAMatchRecordedForOthers_offersNothing() {
        let current = F.record(start: 1_000, tags: notMine(F.tags(opponents: [alex])))
        let mine = F.record(start: 500, tags: F.tags(opponents: [alex]))
        let selection = PreviousMatchBaseline.select(for: current, in: [current, mine])
        XCTAssertEqual(selection, .recordedForOthers)
        XCTAssertNil(selection.baseline)
        XCTAssertTrue(PreviousMatchBaseline.pickerCandidates(for: current, in: [current, mine]).isEmpty)
    }

    // MARK: - Trends

    func test_trendSample_isNilForAMatchRecordedForOthers() {
        let points = F.points(MatchTrendSample.minimumCategorizedPoints + 4, won: 12)
        let mine = F.record(tags: F.tags(opponents: [alex]), stats: points)
        let theirs = F.record(tags: notMine(F.tags(opponents: [alex])), stats: points)
        XCTAssertNotNil(MatchTrendSample(record: mine))
        XCTAssertNil(MatchTrendSample(record: theirs))
        XCTAssertEqual(PerformanceTrends.samples(from: [mine, theirs]).map(\.matchID), [mine.id])
    }

    // MARK: - Opponents and Game Plan

    func test_opponentDirectory_countsOnlyTheRecordersOwnMatches() {
        let mine = F.record(start: 0, tags: F.tags(opponents: [alex]))
        let theirs = F.record(start: 100, tags: notMine(F.tags(opponents: [alex, jo])))
        let entries = OpponentDirectory.entries(from: [mine, theirs])
        XCTAssertEqual(entries.map(\.id), [alex.id], "Jo only appears in someone else's match")
        XCTAssertEqual(entries.first?.matchCount, 1)
        XCTAssertEqual(entries.first?.lastPlayed, MatchChronology.activityDate(mine))

        let theirsDoubles = F.record(type: .doubles, tags: notMine(F.tags(opponents: [alex, jo], partner: sam)))
        XCTAssertTrue(OpponentDirectory.doublesMatchups(vs: alex.id, in: [theirsDoubles]).isEmpty)
    }

    func test_roster_stillOffersPlayersFromMatchesRecordedForOthers() {
        let theirs = F.record(tags: notMine(F.tags(opponents: [jo])))
        XCTAssertEqual(PlayerRoster.entries(from: [theirs]).map(\.id), [jo.id],
                       "the players remain pickable; they just aren't the recorder's opponents")
    }

    func test_gamePlan_neverUsesAMatchRecordedForOthers() {
        let mine = F.record(start: 0, tags: F.tags(opponents: [alex]))
        let theirs = F.record(start: 100, tags: notMine(F.tags(opponents: [alex])))
        let theirsUntagged = F.record(start: 200, tags: MatchTags(recordedForOthers: true, updatedAt: F.base))
        let candidates = GamePlanEligibility.candidates(for: alex.id, in: [mine, theirs, theirsUntagged])
        XCTAssertEqual(candidates.eligible.map(\.id), [mine.id])
        XCTAssertEqual(candidates.untaggedSinglesCount, 0, "not counted as a possibly-relevant untagged match")
    }

    // MARK: - Review prompt

    func test_reviewPrompt_aWinRecordedForOthersIsNotTheUsersWin() {
        let now = F.base.addingTimeInterval(10_000)
        func should(_ record: MatchRecord, count: Int) -> Bool {
            ReviewPromptPolicy.shouldRequestReview(
                closing: record, completedMatchCount: count, reportAttention: 30,
                history: .init(), appVersion: "1.0", now: now)
        }
        let mine = F.record(iWon: true, stats: F.points(4, won: 3))
        let theirs = F.record(iWon: true, tags: MatchTags(recordedForOthers: true, updatedAt: F.base),
                              stats: F.points(4, won: 3))
        XCTAssertTrue(should(mine, count: ReviewPromptPolicy.minimumCompletedMatches))
        XCTAssertFalse(should(theirs, count: ReviewPromptPolicy.minimumCompletedMatches))
        XCTAssertTrue(should(theirs, count: ReviewPromptPolicy.completedMatchesForAnyResult))
    }

    // MARK: - Exports

    func test_exportableRecord_stripsTheRecordersHealthOnlyWhenNotTheirMatch() {
        var mine = F.record(tags: F.tags(opponents: [alex]), stats: F.points(2, won: 1))
        mine.totalSteps = 1_200
        mine.totalCaloriesKcal = 300
        XCTAssertEqual(mine.exportableRecord, mine)

        var theirs = mine
        theirs.tags = notMine(F.tags(opponents: [alex]))
        let exported = theirs.exportableRecord
        XCTAssertEqual(exported, theirs.strippingHealthData())
        XCTAssertNil(exported.totalSteps)
        XCTAssertNil(exported.totalCaloriesKcal)
        XCTAssertEqual(exported.stats.count, theirs.stats.count, "the point record is kept")
        XCTAssertTrue(exported.isRecordedForOthers)
    }

    func test_exportDetails_neverNameTheRecorderAsAPlayer() throws {
        let theirs = F.record(tags: notMine(F.tags(opponents: [alex], competition: .league)))
        let details = MatchExportDetails(record: theirs, recorderName: "Pat", includeNames: true, includeNotes: false)
        XCTAssertTrue(details.isRecordedForOthers)
        XCTAssertNil(details.recorderName)
        XCTAssertFalse(details.overviewRows.contains { $0.value == "Pat" })
        XCTAssertTrue(details.overviewRows.contains { $0.label == "Recorded for:" })
        XCTAssertEqual(details.sideNames(reader: .me).reader, ["Me"])

        let ai = try XCTUnwrap(details.aiContextSection(focal: .me))
        XCTAssertTrue(ai.contains("- Recorded for others: "))
        XCTAssertFalse(ai.contains("Pat"))
        XCTAssertNotNil(details.aiContextSection(focal: .opponent)?.range(of: "Recorded for others"))

        let mine = MatchExportDetails(record: F.record(tags: F.tags(opponents: [alex])), recorderName: "Pat",
                                      includeNames: true, includeNotes: false)
        XCTAssertFalse(mine.isRecordedForOthers)
        XCTAssertEqual(mine.recorderName, "Pat")
        XCTAssertFalse(mine.aiContextSection(focal: .me)?.contains("Recorded for others") ?? false)
    }

    func test_exportDetails_flagAlone_isStillContext_withNamesOff() {
        let theirs = F.record(tags: MatchTags(recordedForOthers: true, updatedAt: F.base))
        let details = MatchExportDetails(record: theirs, includeNames: false, includeNotes: false)
        XCTAssertFalse(details.isEmpty)
        XCTAssertNotNil(details.aiContextSection(focal: .me))
    }
}
