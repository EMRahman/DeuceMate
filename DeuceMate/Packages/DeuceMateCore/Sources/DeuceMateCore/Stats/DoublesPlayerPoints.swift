// DoublesPlayerPoints.swift — which of a doubles match's points belong to one
// player, for the player filters on stats. Platform-neutral: no SwiftUI.
import Foundation

/// Who hit, served and received each point of one doubles match. Build it from
/// the whole record, then narrow any subset of its points (a set, say).
public struct DoublesPlayerPoints: Sendable {
    /// Who hit the winner or made the error.
    public let hitters: [PointStat.ID: DoublesServer]
    public let servers: [PointStat.ID: DoublesServer]
    public let receivers: [PointStat.ID: DoublesServer]

    public init(record: MatchRecord) {
        guard record.matchType == .doubles else {
            hitters = [:]
            servers = [:]
            receivers = [:]
            return
        }
        var hitters: [PointStat.ID: DoublesServer] = [:]
        for point in record.stats {
            guard let player = point.doublesOutcomePlayer,
                  player.team == point.outcome.attributedTeam(server: point.server, winner: point.winner)
            else { continue }
            hitters[point.id] = player
        }
        self.hitters = hitters
        servers = DoublesPointServers.byPointID(record: record)
        receivers = Self.receivers(record: record, hitters: hitters)
    }

    /// Partners keep their receiving sides for a whole set, so any point whose
    /// hitter must have been the receiver names both of them for that set. A set
    /// whose answers contradict each other stays unknown.
    private static func receivers(
        record: MatchRecord, hitters: [PointStat.ID: DoublesServer]
    ) -> [PointStat.ID: DoublesServer] {
        struct Turn: Hashable {
            let set: Int
            let team: Player
        }
        let noAd = record.matchFormat.config.noAdScoring
        var known: [PointStat.ID: DoublesServer] = [:]
        var deuceReceivers: [Turn: Set<DoublesServer>] = [:]

        for point in record.stats {
            guard point.outcome.belongsToReceiver(endingShot: point.endingShot),
                  let player = hitters[point.id], player.team != point.server else { continue }
            known[point.id] = player
            guard let side = CourtSide.of(point, noAdScoring: noAd) else { continue }
            deuceReceivers[Turn(set: point.setIndex, team: player.team), default: []]
                .insert(side == .deuce ? player : player.partner)
        }

        for point in record.stats where known[point.id] == nil {
            let turn = Turn(set: point.setIndex, team: point.server == .me ? .opponent : .me)
            guard let answers = deuceReceivers[turn], answers.count == 1, let deuce = answers.first,
                  let side = CourtSide.of(point, noAdScoring: noAd) else { continue }
            known[point.id] = side == .deuce ? deuce : deuce.partner
        }
        return known
    }
}

public extension DoublesServer {
    /// The other player on the same team.
    var partner: DoublesServer {
        switch self {
        case .me:         return .partner
        case .partner:    return .me
        case .opponentS1: return .opponentS2
        case .opponentS2: return .opponentS1
        }
    }
}
