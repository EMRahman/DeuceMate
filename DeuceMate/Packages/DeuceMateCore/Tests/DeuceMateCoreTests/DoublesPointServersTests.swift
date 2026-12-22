// DoublesPointServersTests.swift — the derived doubles server must agree with
// the live reducer's rotation, and stay unknown when it can't be derived.
import XCTest
@testable import DeuceMateCore

final class DoublesPointServersTests: XCTestCase {

    private let order: [DoublesServer] = [.partner, .opponentS1, .me, .opponentS2]

    /// Plays a doubles match through the reducer, noting who served each point.
    private func play(_ format: MatchFormat, seed: UInt64, limit: Int = 600)
        -> (record: MatchRecord, served: [DoublesServer]) {
        var state = ScoringState(
            sets: [SetScore(isTieBreak: !format.config.playRegularSets)],
            currentServer: order[0].team,
            matchType: .doubles, matchFormat: format,
            doublesServer: order[0], doublesServiceOrder: order
        )
        if !format.config.playRegularSets {
            state.tiebreakStartServer = order[0].team
            state.tiebreakFirstPointReceiver = .opponent
        }
        var random = seed
        var stats: [PointStat] = []
        var served: [DoublesServer] = []
        var sets = state.sets
        for _ in 0..<limit {
            random = random &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let winner: Player = (random >> 33) & 1 == 0 ? .me : .opponent
            guard let server = state.currentServer, let individual = state.doublesServer,
                  let set = state.sets.last else { break }
            let serverPoints: (Int, Int) = set.isTieBreak
                ? (set.tieBreakPointsMe, set.tieBreakPointsOpponent)
                : (state.currentPointsMe, state.currentPointsOpponent)
            let oriented = server == .me ? serverPoints : (serverPoints.1, serverPoints.0)
            stats.append(PointStat(
                setIndex: state.sets.count - 1, server: server, winner: winner, outcome: .uncategorized,
                gameScoreAtStart: GameScoreSnapshot(server: oriented.0, returner: oriented.1,
                                                    isTiebreak: set.isTieBreak)
            ))
            served.append(individual)
            let result = ScoringEngine.pointWon(by: winner, in: state)
            state = result.state
            sets = state.sets
            if ScoringEngine.isMatchComplete(state) { break }
        }
        let record = MatchRecord(startTime: Date(), setScores: sets, stats: stats,
                                 matchType: .doubles, matchFormat: format,
                                 doublesServiceOrder: order)
        return (record, served)
    }

    func test_matchesTheReducerRotationInEveryFormat() {
        for format in MatchFormat.allCases {
            for seed in UInt64(1)...25 {
                let match = play(format, seed: seed)
                let derived = DoublesPointServers.byPointID(record: match.record)
                for (point, expected) in zip(match.record.stats, match.served) {
                    XCTAssertEqual(derived[point.id], expected,
                                   "\(format) seed \(seed) set \(point.setIndex) \(String(describing: point.gameScoreAtStart))")
                    if derived[point.id] != expected { return }
                }
            }
        }
    }

    func test_withoutARotationOnlyRecordedServesAreKnown() {
        let ace = PointStat(setIndex: 0, server: .me, winner: .me, outcome: .winner, endingShot: .serve,
                            doublesOutcomePlayer: .partner)
        let rally = PointStat(setIndex: 0, server: .me, winner: .me, outcome: .winner, endingShot: .rally,
                              gameScoreAtStart: GameScoreSnapshot(server: 0, returner: 0, isTiebreak: false),
                              doublesOutcomePlayer: .me)
        let record = MatchRecord(startTime: Date(), setScores: [SetScore()], stats: [ace, rally],
                                 matchType: .doubles)
        XCTAssertEqual(DoublesPointServers.byPointID(record: record), [ace.id: .partner])
    }

    func test_singlesHasNoIndividualServers() {
        var record = play(.standard, seed: 1).record
        record.matchType = .singles
        XCTAssertTrue(DoublesPointServers.byPointID(record: record).isEmpty)
    }
}
