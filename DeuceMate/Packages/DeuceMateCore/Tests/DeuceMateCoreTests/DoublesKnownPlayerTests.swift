// DoublesKnownPlayerTests.swift — when a doubles outcome already names its
// player, so the "who?" step can be skipped, and the Us/Opp side labels.
import XCTest
@testable import DeuceMateCore

final class DoublesKnownPlayerTests: XCTestCase {

    private func pending(server: Player = .me, winner: Player = .me, set: Int = 0,
                         score: (Int, Int) = (0, 0), tiebreak: Bool = false,
                         individual: DoublesServer? = .me) -> PendingPointInfo {
        PendingPointInfo(server: server, winner: winner, setIndex: set, isSecondServe: false,
                         gameScoreAtStart: GameScoreSnapshot(server: score.0, returner: score.1, isTiebreak: tiebreak),
                         doublesServer: individual)
    }

    /// Our serve forces an error from `player` at `score`.
    private func answered(_ player: DoublesServer?, server: Player = .me, winner: Player = .me,
                          set: Int = 0, score: (Int, Int) = (0, 0),
                          outcome: PointOutcome = .forcedError, shot: EndingShot = .serve) -> PointStat {
        PointStat(setIndex: set, server: server, winner: winner, outcome: outcome, endingShot: shot,
                  gameScoreAtStart: GameScoreSnapshot(server: score.0, returner: score.1, isTiebreak: false),
                  doublesOutcomePlayer: player)
    }

    private func known(_ point: PendingPointInfo, _ outcome: PointOutcome, _ shot: EndingShot?,
                       _ stats: [PointStat] = [], noAd: Bool = false) -> DoublesServer? {
        point.knownOutcomePlayer(for: outcome, endingShot: shot, in: stats, noAdScoring: noAd)
    }

    func test_serverOwnsAcesAndDoubleFaults() {
        XCTAssertEqual(known(pending(individual: .partner), .winner, .serve), .partner)
        XCTAssertEqual(known(pending(winner: .opponent, individual: .partner), .doubleFault, .serve), .partner)
        XCTAssertNil(known(pending(individual: nil), .winner, .serve))
    }

    func test_forcedErrorOffServe_isAskedOnceThenKnownForBothSides() {
        XCTAssertNil(known(pending(), .forcedError, .serve))
        let stats = [answered(.opponentS2)]
        XCTAssertEqual(known(pending(score: (1, 1)), .forcedError, .serve, stats), .opponentS2, "same (deuce) side")
        XCTAssertEqual(known(pending(score: (1, 0)), .forcedError, .serve, stats), .opponentS1, "other (ad) side")
        XCTAssertEqual(known(pending(score: (3, 4), tiebreak: true), .forcedError, .serve, stats), .opponentS1)
    }

    func test_returnErrorsAndReturnWinnersShareTheReceivingSides() {
        let stats = [answered(.partner, server: .opponent, winner: .opponent, outcome: .unforcedError, shot: .return)]
        XCTAssertEqual(known(pending(server: .opponent, individual: .opponentS1), .winner, .return, stats), .partner)
        XCTAssertEqual(known(pending(server: .opponent, winner: .opponent, score: (0, 1), individual: .opponentS1),
                             .unforcedError, .return, stats), .me)
    }

    func test_shotsEitherPartnerCouldHitAreStillAsked() {
        let stats = [answered(.opponentS2)]
        XCTAssertNil(known(pending(), .forcedError, .rally, stats))
        XCTAssertNil(known(pending(), .winner, .servePlusOne, stats))
        XCTAssertNil(known(pending(), .unforcedError, .rally, stats))
        XCTAssertNil(known(pending(), .forcedError, nil, stats))
        XCTAssertNil(known(pending(winner: .opponent), .forcedError, .return, stats), "the return forced a server-side error")
    }

    func test_answersDoNotCrossSetsTeamsOrUnrelatedPoints() {
        XCTAssertNil(known(pending(set: 1), .forcedError, .serve, [answered(.opponentS2)]))
        XCTAssertNil(known(pending(server: .opponent, winner: .opponent, individual: .opponentS1),
                           .forcedError, .serve, [answered(.opponentS2)]))
        XCTAssertNil(known(pending(), .forcedError, .serve, [answered(nil)]), "a skipped player teaches nothing")
        XCTAssertNil(known(pending(), .forcedError, .serve, [answered(.opponentS2, shot: .rally)]))
    }

    func test_noAdDecidingPointIsAskedAndTeachesNothing() {
        let deciding = answered(.opponentS2, score: (3, 3))
        XCTAssertNil(known(pending(), .forcedError, .serve, [deciding], noAd: true))
        XCTAssertNil(known(pending(score: (3, 3)), .forcedError, .serve, [answered(.opponentS2)], noAd: true))
        XCTAssertEqual(known(pending(score: (3, 3)), .forcedError, .serve, [answered(.opponentS2)]), .opponentS2)
    }

    func test_sideLabels() {
        XCTAssertEqual([Player.me, .opponent].map(MatchType.singles.sideLabel), ["Me", "Opp"])
        XCTAssertEqual([Player.me, .opponent].map(MatchType.doubles.sideLabel), ["Us", "Opp"])
        XCTAssertEqual([Player.me, .opponent].map(MatchType.singles.statsSideLabel), ["Me", "Opp"])
        XCTAssertEqual([Player.me, .opponent].map(MatchType.doubles.statsSideLabel), ["Us", "Opponent"])
        XCTAssertEqual([Player.me, .opponent].map(MatchType.singles.possessiveSideLabel), ["My", "Opp"])
        XCTAssertEqual([Player.me, .opponent].map(MatchType.doubles.possessiveSideLabel), ["Our", "Opp"])
    }
}
