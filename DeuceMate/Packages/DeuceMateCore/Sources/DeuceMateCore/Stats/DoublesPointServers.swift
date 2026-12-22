// DoublesPointServers.swift — which of the four doubles players served each
// recorded point. Platform-neutral: no SwiftUI.
import Foundation

/// `PointStat.server` only names the serving team. The individual follows from
/// the match's saved four-player rotation: one place per game (a tiebreak-only
/// set counts as one game), and the live reducer's order inside a tiebreak.
public enum DoublesPointServers {
    /// Keyed by point id. A point is left out when its server can't be known:
    /// no saved rotation (converted matches), or a history that starts mid-set
    /// so the game number is uncertain. Aces and double faults that recorded
    /// their player are included either way.
    public static func byPointID(record: MatchRecord) -> [PointStat.ID: DoublesServer] {
        guard record.matchType == .doubles else { return [:] }
        let config = record.matchFormat.config
        let order = record.doublesServiceOrder

        func isTiebreakOnly(_ setIndex: Int) -> Bool {
            !config.playRegularSets || config.isDecidingSuperTiebreak(setIndex: setIndex)
        }

        var gamesInSet: [PointStat.ID: Int] = [:]
        for (setIndex, points) in Dictionary(grouping: record.stats, by: \.setIndex) {
            let games = PointGamesScore.atStart(
                of: points, setIndex: setIndex,
                matchFormat: record.matchFormat, setScores: record.setScores
            )
            for (id, score) in games { gamesInSet[id] = score.me + score.opponent }
        }

        var result: [PointStat.ID: DoublesServer] = [:]
        for point in record.stats {
            if let recorded = recordedServer(of: point) {
                result[point.id] = recorded
                continue
            }
            guard order.count == 4,
                  point.setIndex >= 0, point.setIndex <= record.setScores.count,
                  let score = point.gameScoreAtStart else { continue }

            let earlierGames = record.setScores.prefix(point.setIndex).enumerated()
                .reduce(0) { total, set in
                    total + (isTiebreakOnly(set.offset) ? 1 : set.element.gamesMe + set.element.gamesOpponent)
                }

            let thisSet: Int
            if isTiebreakOnly(point.setIndex) {
                thisSet = 0
            } else if score.isTiebreak {
                thisSet = config.regularSetTiebreakAtGames * 2
            } else if let games = gamesInSet[point.id] {
                thisSet = games
            } else {
                continue
            }

            var turn = earlierGames + thisSet
            if score.isTiebreak {
                let played = score.server + score.returner
                turn += config.fixedDeuceSide ? played : (played + 1) / 2
            }

            let player = order[turn % order.count]
            if player.team == point.server { result[point.id] = player }
        }
        return result
    }

    /// An ace or double fault belongs to the server, so its saved player is one.
    private static func recordedServer(of point: PointStat) -> DoublesServer? {
        let isServersOwn = point.outcome == .doubleFault
            || (point.outcome == .winner && point.endingShot == .serve && point.winner == point.server)
        guard isServersOwn, let player = point.doublesOutcomePlayer,
              player.team == point.server else { return nil }
        return player
    }
}
