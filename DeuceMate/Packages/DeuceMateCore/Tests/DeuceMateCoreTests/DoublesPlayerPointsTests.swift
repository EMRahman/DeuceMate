// DoublesPlayerPointsTests.swift — who hit and who received each doubles point.
import XCTest
@testable import DeuceMateCore

final class DoublesPlayerPointsTests: XCTestCase {

    private func point(server: Player = .me, winner: Player = .me, set: Int = 0, score: (Int, Int),
                       outcome: PointOutcome = .unforcedError, shot: EndingShot = .rally,
                       player: DoublesServer? = nil) -> PointStat {
        PointStat(setIndex: set, server: server, winner: winner, outcome: outcome, endingShot: shot,
                  gameScoreAtStart: GameScoreSnapshot(server: score.0, returner: score.1, isTiebreak: false),
                  doublesOutcomePlayer: player)
    }

    private func players(_ stats: [PointStat], format: MatchFormat = .standard) -> DoublesPlayerPoints {
        DoublesPlayerPoints(record: MatchRecord(startTime: Date(), setScores: [SetScore(), SetScore()],
                                                stats: stats, matchType: .doubles, matchFormat: format))
    }

    func test_oneReturnErrorNamesBothReceiversForThatSet() {
        let answer = point(score: (0, 0), shot: .return, player: .opponentS2)
        let deuce = point(score: (1, 1)), ad = point(score: (1, 0))
        let nextSet = point(set: 1, score: (0, 0))
        let ourReturn = point(server: .opponent, score: (0, 0))
        let result = players([answer, deuce, ad, nextSet, ourReturn])
        XCTAssertEqual(result.receivers[answer.id], .opponentS2)
        XCTAssertEqual(result.receivers[deuce.id], .opponentS2)
        XCTAssertEqual(result.receivers[ad.id], .opponentS1)
        XCTAssertNil(result.receivers[nextSet.id], "sides may swap between sets")
        XCTAssertNil(result.receivers[ourReturn.id], "the other team's sides are separate")
    }

    func test_contradictingAnswersLeaveTheSetUnknownExceptTheAnsweredPoints() {
        let first = point(score: (0, 0), shot: .return, player: .opponentS1)
        let second = point(score: (2, 0), shot: .return, player: .opponentS2)
        let other = point(score: (1, 0))
        let result = players([first, second, other])
        XCTAssertEqual(result.receivers[second.id], .opponentS2)
        XCTAssertNil(result.receivers[other.id])
    }

    func test_noAdDecidingPointIsNotGuessed() {
        let answer = point(score: (0, 0), shot: .return, player: .opponentS1)
        let deciding = point(score: (3, 3))
        XCTAssertNil(players([answer, deciding], format: .fast4).receivers[deciding.id])
    }

    func test_hitterMustBeOnTheAttributedTeam() {
        let good = point(score: (0, 0), player: .opponentS1)
        let wrongTeam = point(score: (1, 0), player: .me)
        XCTAssertEqual(players([good, wrongTeam]).hitters, [good.id: .opponentS1])
    }

    func test_singlesHasNoPlayers() {
        let record = MatchRecord(startTime: Date(), setScores: [SetScore()],
                                 stats: [point(score: (0, 0), shot: .return, player: .opponentS1)])
        XCTAssertTrue(DoublesPlayerPoints(record: record).receivers.isEmpty)
    }
}
