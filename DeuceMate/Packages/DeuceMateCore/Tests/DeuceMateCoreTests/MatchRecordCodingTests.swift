// MatchRecordCodingTests.swift — JSON round-trip for MatchRecord and PointStat.
import XCTest
@testable import DeuceMateCore

final class MatchRecordCodingTests: XCTestCase {

    func test_doublesAttribution_roundTripsAndSurvivesHealthProjection() throws {
        let point = PointStat(setIndex: 0, server: .me, winner: .opponent,
                             outcome: .doubleFault, isSecondServe: true, heartRateBPM: 140,
                             doublesOutcomePlayer: .partner)
        let data = try JSONEncoder().encode(point)
        let decoded = try JSONDecoder().decode(PointStat.self, from: data)
        XCTAssertEqual(decoded, point)
        XCTAssertEqual(point.strippingHealthData().doublesOutcomePlayer, .partner)
        XCTAssertEqual(point.strippingHealthData().fillingMissingHealthData(from: point), point)

        var legacyJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        legacyJSON.removeValue(forKey: "doublesOutcomePlayer")
        let legacyData = try JSONSerialization.data(withJSONObject: legacyJSON)
        XCTAssertNil(try JSONDecoder().decode(PointStat.self, from: legacyData).doublesOutcomePlayer)

        let pending = PendingPointInfo(server: .me, winner: .opponent, setIndex: 0,
                                       isSecondServe: true, doublesServer: .partner)
        XCTAssertEqual(try JSONDecoder().decode(PendingPointInfo.self, from: JSONEncoder().encode(pending)), pending)
    }

    func test_matchRecord_roundTrip() throws {
        let record = MatchRecord(
            id: UUID(),
            startTime: Date(timeIntervalSince1970: 1_700_000_000),
            endTime: Date(timeIntervalSince1970: 1_700_003_600),
            setScores: [
                SetScore(gamesMe: 6, gamesOpponent: 3),
                SetScore(gamesMe: 6, gamesOpponent: 4)
            ],
            stats: [
                PointStat(
                    setIndex: 0,
                    server: .me,
                    winner: .me,
                    outcome: .winner,
                    isSecondServe: false,
                    isBreakPoint: true,
                    endingShot: .serve,
                    gameScoreAtStart: GameScoreSnapshot(server: 0, returner: 0, isTiebreak: false)
                )
            ],
            iWon: true,
            matchType: .singles,
            matchFormat: .standard,
            matchElapsedSeconds: 3600,
            setElapsedSeconds: [0: 1200, 1: 2400],
            checkpointRevision: 7
        )

        let data = try JSONEncoder().encode(record)
        let decoded = try JSONDecoder().decode(MatchRecord.self, from: data)

        XCTAssertEqual(decoded.checkpointRevision, 7)
        XCTAssertEqual(decoded.id, record.id)
        XCTAssertEqual(decoded.iWon, true)
        XCTAssertEqual(decoded.setScores.count, 2)
        XCTAssertEqual(decoded.stats.count, 1)
        XCTAssertEqual(decoded.stats[0].outcome, .winner)
        XCTAssertEqual(decoded.stats[0].endingShot, .serve)
        XCTAssertEqual(decoded.stats[0].isBreakPoint, true)
        XCTAssertEqual(decoded.stats[0].gameScoreAtStart?.isTiebreak, false)
        XCTAssertEqual(decoded.matchElapsedSeconds, 3600)
        XCTAssertEqual(decoded.setElapsedSeconds[0], 1200)
        XCTAssertEqual(decoded.setElapsedSeconds[1], 2400)
    }

    func test_matchRecord_inProgress_roundTrip() throws {
        let record = MatchRecord(
            startTime: Date(),
            setScores: [SetScore()],
            stats: [],
            iWon: nil,
            matchType: .doubles,
            matchFormat: .superTiebreak,
            doublesServer: .partner,
            doublesServiceOrder: [.me, .opponentS1, .partner, .opponentS2],
            doublesServiceIndex: 2,
            tiebreakStartDoublesIndex: 1
        )

        let data = try JSONEncoder().encode(record)
        let decoded = try JSONDecoder().decode(MatchRecord.self, from: data)

        XCTAssertNil(decoded.iWon)
        XCTAssertEqual(decoded.matchType, .doubles)
        XCTAssertEqual(decoded.matchFormat, .superTiebreak)
        XCTAssertEqual(decoded.doublesServer, .partner)
        XCTAssertEqual(decoded.doublesServiceOrder, [.me, .opponentS1, .partner, .opponentS2])
        XCTAssertEqual(decoded.doublesServiceIndex, 2)
    }

    func test_endingAtCurrentScoreCompletesCheckpointWithoutChangingIdentity() {
        let id = UUID()
        let end = Date(timeIntervalSince1970: 2_000)
        let checkpoint = MatchRecord(
            id: id,
            startTime: Date(timeIntervalSince1970: 1_000),
            setScores: [
                SetScore(gamesMe: 6, gamesOpponent: 1),
                SetScore(gamesMe: 2, gamesOpponent: 0)
            ],
            stats: [],
            iWon: nil,
            currentServer: .me,
            matchFormat: .standard
        )

        let completed = checkpoint.endingAtCurrentScore(at: end)

        XCTAssertEqual(completed.id, id)
        XCTAssertEqual(completed.endTime, end)
        XCTAssertEqual(completed.iWon, true)
        XCTAssertFalse(completed.isInProgress)
    }

    func test_endingAtCurrentScoreCompletesLevelCheckpointAsDraw() {
        let checkpoint = MatchRecord(
            startTime: Date(),
            setScores: [SetScore(gamesMe: 2, gamesOpponent: 2)],
            stats: [],
            iWon: nil,
            currentPointsMe: 2,
            currentPointsOpponent: 2
        )

        let completed = checkpoint.endingAtCurrentScore()

        XCTAssertNil(completed.iWon)
        XCTAssertNotNil(completed.endTime)
        XCTAssertFalse(completed.isInProgress)
    }

    func test_pointStat_missingOptionalFields_defaultsGracefully() throws {
        // Simulate a record written before isBreakPoint / gameScoreAtStart shipped.
        let minimalJSON = """
        {
          "id": "00000000-0000-0000-0000-000000000001",
          "timestamp": 1700000000,
          "setIndex": 0,
          "server": "me",
          "winner": "me",
          "outcome": "winner",
          "isSecondServe": false
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(PointStat.self, from: minimalJSON)
        XCTAssertFalse(decoded.isBreakPoint)
        XCTAssertNil(decoded.endingShot)
        XCTAssertNil(decoded.gameScoreAtStart)
    }

    func test_pointStat_decodesPreFeatureJSONWithoutSecondServe() throws {
        // Simulates an archive written before per-point second-serve capture: the
        // isSecondServe key is absent entirely and must default to false rather
        // than failing to decode.
        let legacyJSON = """
        {
          "id": "00000000-0000-0000-0000-000000000002",
          "timestamp": 1700000000,
          "setIndex": 0,
          "server": "me",
          "winner": "me",
          "outcome": "winner"
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(PointStat.self, from: legacyJSON)
        XCTAssertFalse(decoded.isSecondServe)
        XCTAssertEqual(decoded.outcome, .winner)
    }

    func test_arrayRoundTrip_viaStatsStoring() throws {
        let records = [
            MatchRecord(startTime: Date(), setScores: [], stats: [], iWon: true),
            MatchRecord(startTime: Date(), setScores: [], stats: [], iWon: nil)
        ]
        let data = try StatsStore_Codec.encode(records)
        let decoded = try StatsStore_Codec.decode(data)
        XCTAssertEqual(decoded.count, 2)
    }

    // MARK: - Heart-rate field backward compatibility

    func test_pointStat_heartRateRoundTrips() throws {
        let original = PointStat(
            setIndex: 0,
            server: .me,
            winner: .me,
            outcome: .winner,
            isSecondServe: false,
            heartRateBPM: 156
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(PointStat.self, from: data)
        XCTAssertEqual(decoded.heartRateBPM, 156)
    }

    func test_pointStat_decodesPreFeatureJSONAsNilHeartRate() throws {
        // Simulates an archive written before heartRateBPM existed.
        let legacyJSON = """
        {
            "id": "11111111-2222-3333-4444-555555555555",
            "timestamp": 1700000000,
            "setIndex": 0,
            "server": "me",
            "winner": "me",
            "outcome": "winner",
            "isSecondServe": false,
            "isBreakPoint": false
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(PointStat.self, from: legacyJSON)
        XCTAssertNil(decoded.heartRateBPM)
        XCTAssertEqual(decoded.outcome, .winner)
    }

    // MARK: - Per-point steps field backward compatibility

    func test_pointStat_stepsCumulativeRoundTrips() throws {
        let original = PointStat(
            setIndex: 0,
            server: .me,
            winner: .me,
            outcome: .winner,
            isSecondServe: false,
            stepsCumulative: 412
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(PointStat.self, from: data)
        XCTAssertEqual(decoded.stepsCumulative, 412)
    }

    func test_pointStat_decodesPreFeatureJSONAsNilSteps() throws {
        // Simulates an archive written before stepsCumulative existed
        // (i.e. includes heartRateBPM but not steps).
        let legacyJSON = """
        {
            "id": "22222222-3333-4444-5555-666666666666",
            "timestamp": 1700000000,
            "setIndex": 0,
            "server": "me",
            "winner": "me",
            "outcome": "winner",
            "isSecondServe": false,
            "isBreakPoint": false,
            "heartRateBPM": 142
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(PointStat.self, from: legacyJSON)
        XCTAssertNil(decoded.stepsCumulative)
        XCTAssertEqual(decoded.heartRateBPM, 142)
        XCTAssertEqual(decoded.outcome, .winner)
    }

    func test_matchRecord_preservesPerPointStepsAlongsideTotal() throws {
        let record = MatchRecord(
            startTime: Date(timeIntervalSince1970: 1_700_000_000),
            setScores: [SetScore(gamesMe: 1, gamesOpponent: 0)],
            stats: [
                PointStat(setIndex: 0, server: .me, winner: .me,
                          outcome: .winner, isSecondServe: false,
                          stepsCumulative: 18),
                PointStat(setIndex: 0, server: .me, winner: .opponent,
                          outcome: .unforcedError, isSecondServe: false,
                          stepsCumulative: 47)
            ],
            iWon: true,
            totalSteps: 53
        )
        let data = try JSONEncoder().encode(record)
        let decoded = try JSONDecoder().decode(MatchRecord.self, from: data)
        XCTAssertEqual(decoded.stats.count, 2)
        XCTAssertEqual(decoded.stats[0].stepsCumulative, 18)
        XCTAssertEqual(decoded.stats[1].stepsCumulative, 47)
        XCTAssertEqual(decoded.totalSteps, 53)
    }

    // MARK: - MatchRecord decoded from the original persisted shape

    /// The oldest archived shape: only the keys that have never had a default.
    /// Every `decodeIfPresent` fallback in `MatchRecord.init(from:)` is asserted
    /// here so a future field can't quietly become required (§4 recipe).
    func test_matchRecord_decodesEarliestArchiveShapeWithAllDefaults() throws {
        let legacyJSON = """
        {
          "id": "33333333-4444-5555-6666-777777777777",
          "startTime": 1700000000,
          "setScores": [{"id":"44444444-5555-6666-7777-888888888888",
                         "gamesMe":6,"gamesOpponent":2,"isTieBreak":false,
                         "tieBreakPointsMe":0,"tieBreakPointsOpponent":0}],
          "stats": [],
          "currentPointsMe": 0,
          "currentPointsOpponent": 0,
          "gameCount": 0,
          "pointCountInTiebreak": 0
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(MatchRecord.self, from: legacyJSON)

        XCTAssertEqual(decoded.checkpointRevision, 0)
        XCTAssertEqual(decoded.setScores.count, 1)
        XCTAssertNil(decoded.endTime)
        XCTAssertNil(decoded.iWon)
        XCTAssertNil(decoded.currentServer)
        XCTAssertNil(decoded.tiebreakStartServer)
        XCTAssertNil(decoded.tiebreakFirstPointReceiver)
        XCTAssertNil(decoded.lastTiebreakPointServer)
        XCTAssertNil(decoded.doublesServer)
        XCTAssertFalse(decoded.isOnSecondServe)
        XCTAssertEqual(decoded.matchType, .singles)
        XCTAssertEqual(decoded.matchFormat, .standard)
        XCTAssertEqual(decoded.doublesServiceOrder, [])
        XCTAssertEqual(decoded.doublesServiceIndex, 0)
        XCTAssertEqual(decoded.tiebreakStartDoublesIndex, 0)
        XCTAssertEqual(decoded.matchElapsedSeconds, 0)
        XCTAssertEqual(decoded.setElapsedSeconds, [:])
        XCTAssertEqual(decoded.recentPoints, [])
        // Momentum predates its own flag, so archives without it stay enabled.
        XCTAssertTrue(decoded.momentumEnabled)
        // Health fields are optional and absent on a pre-HealthKit archive.
        XCTAssertNil(decoded.totalSteps)
        XCTAssertNil(decoded.totalDistanceMeters)
        XCTAssertNil(decoded.totalCaloriesKcal)
        XCTAssertNil(decoded.tags)
        XCTAssertNil(decoded.matchTypeRevision)
    }

    func test_matchRecord_decodeIgnoresRetiredKeys() throws {
        // A key the app no longer knows about (written by a newer build, or a
        // since-removed field) must not fail the decode of an archived match.
        let json = """
        {
          "id": "55555555-6666-7777-8888-999999999999",
          "startTime": 1700000000,
          "setScores": [],
          "stats": [],
          "currentPointsMe": 1,
          "currentPointsOpponent": 2,
          "gameCount": 3,
          "pointCountInTiebreak": 0,
          "someRetiredFlag": true
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(MatchRecord.self, from: json)
        XCTAssertEqual(decoded.currentPointsMe, 1)
        XCTAssertEqual(decoded.currentPointsOpponent, 2)
        XCTAssertEqual(decoded.gameCount, 3)
    }

    func test_matchRecord_fillingMissingHealthData_ignoresADifferentMatch() {
        let target = MatchRecord(startTime: Date(timeIntervalSince1970: 1_000),
                                 setScores: [], stats: [], iWon: true)
        let other = MatchRecord(startTime: Date(timeIntervalSince1970: 1_000),
                                setScores: [], stats: [], iWon: true,
                                totalSteps: 999, totalDistanceMeters: 999,
                                totalCaloriesKcal: 999)

        let filled = target.fillingMissingHealthData(from: other)

        XCTAssertEqual(filled, target)
        XCTAssertNil(filled.totalSteps)
        XCTAssertNil(filled.totalDistanceMeters)
        XCTAssertNil(filled.totalCaloriesKcal)
    }
}

// MARK: - Match tags (MATCH_TAGS_PLAN.md §4, CLAUDE.md §4 recipe)

extension MatchRecordCodingTests {

    private var legacyRecordJSON: String {
        """
        "id": "66666666-7777-8888-9999-000000000000",
        "startTime": 1700000000,
        "endTime": 1700003600,
        "iWon": true,
        "setScores": [],
        "stats": [],
        "currentPointsMe": 0,
        "currentPointsOpponent": 0,
        "gameCount": 0,
        "pointCountInTiebreak": 0
        """
    }

    func test_tags_roundTrip() throws {
        let tags = MatchTags(
            opponents: [TaggedPlayer(name: "Alex"), TaggedPlayer(name: "Jo")],
            partner: TaggedPlayer(name: "Sam"),
            competitionType: .league,
            updatedAt: Date(timeIntervalSince1970: 1_700_000_500)
        )
        let record = MatchRecord(startTime: Date(timeIntervalSince1970: 1_700_000_000),
                                 setScores: [], stats: [], matchType: .doubles, tags: tags)
        let decoded = try JSONDecoder().decode(MatchRecord.self, from: JSONEncoder().encode(record))
        XCTAssertEqual(decoded.tags, tags)
        XCTAssertEqual(decoded, record)
    }

    func test_tags_absentInOldJSON_decodesAsNilNotEmpty() throws {
        let decoded = try JSONDecoder().decode(MatchRecord.self, from: Data("{\(legacyRecordJSON)}".utf8))
        XCTAssertNil(decoded.tags, "nil = no information; never an implicit clear")
    }

    func test_tags_untaggedRecordOmitsTheKey() throws {
        let record = MatchRecord(startTime: Date(), setScores: [], stats: [])
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(record)) as? [String: Any]
        XCTAssertNil(object?["tags"], "an untagged record encodes exactly as it did before tags existed")
    }

    func test_tags_unknownCompetition_ladder_decodesAndReencodesRawUnchanged() throws {
        let json = """
        {\(legacyRecordJSON),
         "tags": {"opponents": [{"id": "00000000-0000-0000-0000-000000000001", "name": "Alex"}],
                  "competitionTypeRaw": "ladder", "updatedAt": 10,
                  "revisionID": "00000000-0000-0000-0000-000000000002"}}
        """
        let decoded = try JSONDecoder().decode(MatchRecord.self, from: Data(json.utf8))
        XCTAssertNil(decoded.tags?.competitionType)
        XCTAssertEqual(decoded.tags?.competitionTypeRaw, "ladder")
        XCTAssertEqual(decoded.tags?.opponents.map(\.name), ["Alex"])

        let reencoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(decoded)) as? [String: Any]
        let tags = reencoded?["tags"] as? [String: Any]
        XCTAssertEqual(tags?["competitionTypeRaw"] as? String, "ladder")
    }

    /// One malformed tags value must not take down the whole archive
    /// (both apps decode `[MatchRecord]` atomically — TECHNICAL_DEBT #18).
    func test_tags_malformedValueDegradesToNil_andArchiveStillDecodes() throws {
        let bad = "{\(legacyRecordJSON), \"tags\": \"not an object\"}"
            .replacingOccurrences(of: "66666666-7777-8888-9999-000000000000",
                                  with: "66666666-7777-8888-9999-000000000001")
        let good = "{\(legacyRecordJSON), \"tags\": {\"competitionTypeRaw\": \"league\", \"updatedAt\": 1}}"
        let archive = try JSONDecoder().decode([MatchRecord].self, from: Data("[\(bad), \(good)]".utf8))
        XCTAssertEqual(archive.count, 2)
        XCTAssertNil(archive[0].tags)
        XCTAssertEqual(archive[1].tags?.competitionType, .league)
    }

    func test_tags_survivePrivacyAndHealthProjections() {
        let tags = MatchTags(opponents: [TaggedPlayer(name: "Alex")], competitionType: .tournament,
                             updatedAt: Date(timeIntervalSince1970: 1))
        let record = MatchRecord(startTime: Date(), setScores: [], stats: [], totalSteps: 10, tags: tags)
        XCTAssertEqual(record.strippingHealthData().tags, tags, "names are not health data; iCloud keeps them")
        XCTAssertEqual(record.fillingMissingHealthData(from: record).tags, tags)
        XCTAssertEqual(record.endingAtCurrentScore().tags, tags)
    }
}

// MARK: - Match type revision (CLAUDE.md §4 recipe)

extension MatchRecordCodingTests {

    func test_matchTypeRevision_roundTrip() throws {
        let rev = MatchTypeRevision(
            matchType: .doubles,
            updatedAt: Date(timeIntervalSince1970: 1_700_000_600),
            revisionID: UUID(uuidString: "11111111-2222-3333-4444-555555555555") ?? UUID()
        )
        let record = MatchRecord(
            startTime: Date(timeIntervalSince1970: 1_700_000_000),
            setScores: [],
            stats: [],
            matchType: .doubles,
            matchTypeRevision: rev
        )
        let decoded = try JSONDecoder().decode(MatchRecord.self, from: JSONEncoder().encode(record))
        XCTAssertEqual(decoded.matchTypeRevision, rev)
        XCTAssertEqual(decoded.matchType, .doubles)
        XCTAssertEqual(decoded, record)
    }

    func test_matchTypeRevision_absentInOldJSON_decodesAsNil() throws {
        let decoded = try JSONDecoder().decode(MatchRecord.self, from: Data("{\(legacyRecordJSON)}".utf8))
        XCTAssertNil(decoded.matchTypeRevision, "nil = never edited post-completion")
    }

    func test_matchTypeRevision_nilRevisionOmitsTheKey() throws {
        let record = MatchRecord(startTime: Date(), setScores: [], stats: [])
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(record)) as? [String: Any]
        XCTAssertNil(object?["matchTypeRevision"], "a record without revision omits the key in JSON")
    }

    func test_matchTypeRevision_malformedValueDegradesToNil_andArchiveStillDecodes() throws {
        let bad = "{\(legacyRecordJSON), \"matchTypeRevision\": \"bad\"}"
            .replacingOccurrences(of: "66666666-7777-8888-9999-000000000000",
                                  with: "66666666-7777-8888-9999-000000000001")
        let good = "{\(legacyRecordJSON), \"matchTypeRevision\": {\"matchType\": \"doubles\", \"updatedAt\": 10}}"
        let archive = try JSONDecoder().decode([MatchRecord].self, from: Data("[\(bad), \(good)]".utf8))
        XCTAssertEqual(archive.count, 2)
        XCTAssertNil(archive[0].matchTypeRevision)
        XCTAssertEqual(archive[1].matchTypeRevision?.matchType, .doubles)
    }

    func test_matchTypeRevision_survivesPrivacyAndHealthProjections() {
        let rev = MatchTypeRevision(
            matchType: .singles,
            updatedAt: Date(timeIntervalSince1970: 100),
            revisionID: UUID()
        )
        let record = MatchRecord(
            startTime: Date(),
            setScores: [],
            stats: [],
            matchType: .singles,
            totalSteps: 10,
            matchTypeRevision: rev
        )
        XCTAssertEqual(record.strippingHealthData().matchTypeRevision, rev)
        XCTAssertEqual(record.fillingMissingHealthData(from: record).matchTypeRevision, rev)
        XCTAssertEqual(record.endingAtCurrentScore().matchTypeRevision, rev)
    }
}

/// Wraps the static helpers on StatsStoring for testing.
private enum StatsStore_Codec {
    static func encode(_ records: [MatchRecord]) throws -> Data {
        try JSONEncoder().encode(records)
    }
    static func decode(_ data: Data) throws -> [MatchRecord] {
        try JSONDecoder().decode([MatchRecord].self, from: data)
    }
}
