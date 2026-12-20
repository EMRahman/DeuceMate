import XCTest
import DeuceMateCore

final class MatchArchiveFilterTests: XCTestCase {
    func testCombinedSearchAndFiltersPreserveOrderAndExcludePrivateFields() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let end = start.addingTimeInterval(400 * 86400)
        let draw = MatchRecord(startTime: start, endTime: end, setScores: [], stats: [],
                               matchType: .doubles,
                               tags: MatchTags(opponents: [.init(name: "Jo"), .init(name: "Renée")],
                                               partner: .init(name: "Sam", playingNotes: "secret"),
                                               competitionType: .league, updatedAt: end))
        let pending = MatchRecord(startTime: start, setScores: [], stats: [])
        let records = [pending, draw]
        var filter = MatchArchiveFilter()
        func ids() -> [UUID] { filter.results(in: records, watchIDs: [draw.id]).map(\.id) }
        XCTAssertEqual(ids(), [pending.id, draw.id])
        filter.query = "secret"
        XCTAssertEqual(ids(), [])
        filter.query = " renee  SAM league "
        XCTAssertEqual(ids(), [draw.id])
        XCTAssertFalse(filter.hasFacetFilters)
        for date in [start, end] {
            filter.query = date.formatted(date: .long, time: .omitted)
            XCTAssertEqual(ids(), [])
        }
        filter.query = ""
        filter.onWatch = false
        XCTAssertTrue(filter.hasFacetFilters)
        XCTAssertEqual(ids(), [pending.id])
        filter.onWatch = true
        filter.inProgress = true
        XCTAssertEqual(ids(), [])
        filter.inProgress = false
        filter.type = .doubles
        filter.competition = .league
        XCTAssertEqual(ids(), [draw.id])
        filter.competition = .practice
        XCTAssertEqual(ids(), [])
        filter.competition = nil
        filter.type = .singles
        XCTAssertEqual(ids(), [])
    }
}
