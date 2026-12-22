// PointStat.swift — point-level data models shared between the watch and phone.
import Foundation

/// Outcome category for a scored point.
public enum PointOutcome: String, Codable, CaseIterable, Identifiable, Sendable {
    case doubleFault
    case winner
    case forcedError
    case unforcedError
    case uncategorized

    public var id: String { rawValue }

    public var displayLabel: String {
        switch self {
        case .doubleFault:   return "Double Fault"
        case .forcedError:   return "Forced Error"
        case .unforcedError: return "Unforced Error"
        case .winner:        return "Winner"
        case .uncategorized: return "—"
        }
    }

    /// Side credited with the winner or charged with the error.
    public func attributedTeam(server: Player, winner: Player) -> Player? {
        switch self {
        case .winner: return winner
        case .forcedError, .unforcedError: return winner == .me ? .opponent : .me
        case .doubleFault: return server
        case .uncategorized: return nil
        }
    }

    /// Whether the credited or charged player must be the one who received serve.
    func belongsToReceiver(endingShot: EndingShot?) -> Bool {
        switch self {
        case .forcedError: return endingShot == .serve
        case .winner, .unforcedError: return endingShot == .return
        case .doubleFault, .uncategorized: return false
        }
    }

    public var attributionQuestion: String {
        self == .winner ? "Who hit the winner?" : "Who made the error?"
    }

    public static var userSelectable: [PointOutcome] {
        [.doubleFault, .unforcedError, .forcedError, .winner]
    }
}

/// Where in the rally the point ended.
public enum EndingShot: String, Codable, CaseIterable, Identifiable, Sendable {
    case serve
    case `return`
    case servePlusOne
    case rally

    public var id: String { rawValue }

    public var displayLabel: String {
        switch self {
        case .serve:        return "Serve"
        case .return:       return "Return"
        case .servePlusOne: return "S+1"
        case .rally:        return "Rally"
        }
    }
}

/// Game score at the start of a point, from the server's perspective.
public struct GameScoreSnapshot: Codable, Equatable, Sendable {
    public let server: Int
    public let returner: Int
    public let isTiebreak: Bool

    public init(server: Int, returner: Int, isTiebreak: Bool) {
        self.server = server
        self.returner = returner
        self.isTiebreak = isTiebreak
    }
}

/// Transient state carried between "point scored" and "point classified."
/// Persisted in AppState so a kill mid-categorization resurfaces the sheet.
public struct PendingPointInfo: Codable, Equatable, Sendable {
    public let server: Player
    public let winner: Player
    public let setIndex: Int
    public let isSecondServe: Bool
    public let isBreakPoint: Bool
    public let gameScoreAtStart: GameScoreSnapshot?
    /// The individual serving before the scorer advanced the point.
    public let doublesServer: DoublesServer?

    public init(
        server: Player,
        winner: Player,
        setIndex: Int,
        isSecondServe: Bool,
        isBreakPoint: Bool = false,
        gameScoreAtStart: GameScoreSnapshot? = nil,
        doublesServer: DoublesServer? = nil
    ) {
        self.server = server
        self.winner = winner
        self.setIndex = setIndex
        self.isSecondServe = isSecondServe
        self.isBreakPoint = isBreakPoint
        self.gameScoreAtStart = gameScoreAtStart
        self.doublesServer = doublesServer
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        server        = try c.decode(Player.self, forKey: .server)
        winner        = try c.decode(Player.self, forKey: .winner)
        setIndex      = try c.decode(Int.self, forKey: .setIndex)
        isSecondServe = try c.decode(Bool.self, forKey: .isSecondServe)
        isBreakPoint  = try c.decodeIfPresent(Bool.self, forKey: .isBreakPoint) ?? false
        gameScoreAtStart = try c.decodeIfPresent(GameScoreSnapshot.self, forKey: .gameScoreAtStart)
        doublesServer = try c.decodeIfPresent(DoublesServer.self, forKey: .doublesServer)
    }
}

/// The player prompt follows the ending-shot step when detailed tracking is enabled.
public struct PendingPointAttribution: Codable, Equatable, Sendable {
    public let id: UUID
    public let endingShot: EndingShot?

    public init(endingShot: EndingShot?) {
        self.id = UUID()
        self.endingShot = endingShot
    }
}

public extension PendingPointInfo {
    /// Older iPhones echo the original fields and omit the individual server.
    func matchesLiveRequest(_ shown: PendingPointInfo) -> Bool {
        server == shown.server && winner == shown.winner && setIndex == shown.setIndex
            && isSecondServe == shown.isSecondServe && isBreakPoint == shown.isBreakPoint
            && gameScoreAtStart == shown.gameScoreAtStart
            && (shown.doublesServer == nil || doublesServer == shown.doublesServer)
    }

    func attributionChoices(for outcome: PointOutcome) -> [DoublesServer] {
        guard let team = outcome.attributedTeam(server: server, winner: winner) else { return [] }
        return DoublesServer.allCases.filter { $0.team == team }
    }

    /// The player this outcome must belong to, or `nil` when the user has to say.
    ///
    /// Aces and double faults belong to the server. A return winner, a missed
    /// return and an error forced by the serve belong to the receiver. Partners
    /// keep their receiving sides for a whole set, so one answer for either
    /// side identifies the receiver for the rest of that set.
    ///
    /// S+1 and rally shots stay a question: either partner may have hit them.
    func knownOutcomePlayer(
        for outcome: PointOutcome, endingShot: EndingShot?,
        in stats: [PointStat], noAdScoring: Bool
    ) -> DoublesServer? {
        if outcome == .doubleFault || (outcome == .winner && endingShot == .serve) {
            return doublesServer
        }
        let receivers = attributionChoices(for: outcome)
        guard outcome.belongsToReceiver(endingShot: endingShot),
              receivers.allSatisfy({ $0.team != server }),
              let side = CourtSide.of(gameScoreAtStart, noAdScoring: noAdScoring) else { return nil }
        for stat in stats.reversed() where stat.setIndex == setIndex && stat.server == server {
            guard stat.outcome.belongsToReceiver(endingShot: stat.endingShot),
                  let player = stat.doublesOutcomePlayer, receivers.contains(player),
                  let answeredSide = CourtSide.of(stat, noAdScoring: noAdScoring) else { continue }
            return answeredSide == side ? player : receivers.first { $0 != player }
        }
        return nil
    }
}

/// A single classified point in a match. All derived statistics fall out of
/// a collection of these.
public struct PointStat: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let setIndex: Int
    public let server: Player
    public let winner: Player
    public let outcome: PointOutcome
    public let isSecondServe: Bool
    public let isBreakPoint: Bool
    public let endingShot: EndingShot?
    public let gameScoreAtStart: GameScoreSnapshot?
    public let heartRateBPM: Int?
    /// Cumulative step count from match start through this point, snapshotted
    /// from the live workout builder when the point was committed. `nil` for
    /// matches recorded before per-point step capture, or when no workout
    /// session was active.
    public let stepsCumulative: Int?
    /// Winner or player who committed the error. Nil for team-only outcomes.
    public let doublesOutcomePlayer: DoublesServer?

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        setIndex: Int,
        server: Player,
        winner: Player,
        outcome: PointOutcome,
        isSecondServe: Bool = false,
        isBreakPoint: Bool = false,
        endingShot: EndingShot? = nil,
        gameScoreAtStart: GameScoreSnapshot? = nil,
        heartRateBPM: Int? = nil,
        stepsCumulative: Int? = nil,
        doublesOutcomePlayer: DoublesServer? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.setIndex = setIndex
        self.server = server
        self.winner = winner
        self.outcome = outcome
        self.isSecondServe = isSecondServe
        self.isBreakPoint = isBreakPoint
        self.endingShot = endingShot
        self.gameScoreAtStart = gameScoreAtStart
        self.heartRateBPM = heartRateBPM
        self.stepsCumulative = stepsCumulative
        self.doublesOutcomePlayer = doublesOutcomePlayer
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id            = try c.decode(UUID.self, forKey: .id)
        timestamp     = try c.decode(Date.self, forKey: .timestamp)
        setIndex      = try c.decode(Int.self, forKey: .setIndex)
        server        = try c.decode(Player.self, forKey: .server)
        winner        = try c.decode(Player.self, forKey: .winner)
        outcome       = try c.decode(PointOutcome.self, forKey: .outcome)
        // decodeIfPresent (not decode) so matches archived before per-point
        // second-serve capture still decode — §4 backward-compat rule.
        isSecondServe = try c.decodeIfPresent(Bool.self, forKey: .isSecondServe) ?? false
        isBreakPoint  = try c.decodeIfPresent(Bool.self, forKey: .isBreakPoint) ?? false
        endingShot    = try c.decodeIfPresent(EndingShot.self, forKey: .endingShot)
        gameScoreAtStart = try c.decodeIfPresent(GameScoreSnapshot.self, forKey: .gameScoreAtStart)
        heartRateBPM = try c.decodeIfPresent(Int.self, forKey: .heartRateBPM)
        stepsCumulative = try c.decodeIfPresent(Int.self, forKey: .stepsCumulative)
        doublesOutcomePlayer = try c.decodeIfPresent(DoublesServer.self, forKey: .doublesOutcomePlayer)
    }

    public var isDoubleFault: Bool { outcome == .doubleFault }
    public func wasServing(_ p: Player) -> Bool { server == p }
    public func wasWonBy(_ p: Player) -> Bool { winner == p }

    public func strippingHealthData() -> PointStat {
        PointStat(
            id: id, timestamp: timestamp, setIndex: setIndex,
            server: server, winner: winner, outcome: outcome,
            isSecondServe: isSecondServe, isBreakPoint: isBreakPoint,
            endingShot: endingShot, gameScoreAtStart: gameScoreAtStart,
            heartRateBPM: nil, stepsCumulative: nil,
            doublesOutcomePlayer: doublesOutcomePlayer
        )
    }

    public func fillingMissingHealthData(from source: PointStat) -> PointStat {
        PointStat(
            id: id, timestamp: timestamp, setIndex: setIndex,
            server: server, winner: winner, outcome: outcome,
            isSecondServe: isSecondServe, isBreakPoint: isBreakPoint,
            endingShot: endingShot, gameScoreAtStart: gameScoreAtStart,
            heartRateBPM: heartRateBPM ?? source.heartRateBPM,
            stepsCumulative: stepsCumulative ?? source.stepsCumulative,
            doublesOutcomePlayer: doublesOutcomePlayer
        )
    }
}

/// Server-attributed categories used by the iOS and interactive-HTML points
/// graphs. First serve, second serve, and double fault are mutually exclusive
/// attempt buckets; ace and serve-forced-error are more-specific tags that may
/// overlap a first- or second-serve point.
public enum ServingPointCategory: String, CaseIterable, Identifiable, Sendable {
    case firstServe
    case secondServe
    case doubleFault
    case ace
    case serveForcedError

    public var id: String { rawValue }

    public var displayLabel: String {
        switch self {
        case .firstServe:       return "1st Serve"
        case .secondServe:      return "2nd Serve"
        case .doubleFault:      return "DF"
        case .ace:              return "Ace"
        case .serveForcedError: return "Serve FE"
        }
    }

    /// Whether `point` belongs to this category for the specified server.
    /// Uncategorized points do not establish a tracked serve attempt; their
    /// default `isSecondServe == false` must not imply a first serve.
    /// Detailed Ace / Serve FE tags require the point to have ended on Serve;
    /// S+1 and rally forced errors intentionally do not match.
    public func matches(_ point: PointStat, server: Player) -> Bool {
        guard point.server == server, point.outcome != .uncategorized else { return false }
        switch self {
        case .firstServe:
            return !point.isSecondServe && point.outcome != .doubleFault
        case .secondServe:
            return point.isSecondServe && point.outcome != .doubleFault
        case .doubleFault:
            return point.outcome == .doubleFault
        case .ace:
            return point.winner == server
                && point.outcome == .winner
                && point.endingShot == .serve
        case .serveForcedError:
            return point.winner == server
                && point.outcome == .forcedError
                && point.endingShot == .serve
        }
    }
}
