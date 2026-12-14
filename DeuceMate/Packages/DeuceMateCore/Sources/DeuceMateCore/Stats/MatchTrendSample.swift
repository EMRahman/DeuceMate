// MatchTrendSample.swift — one match reduced to the raw counters trend charts
// pool and window across a whole archive. Platform-neutral: no SwiftUI.
//
// Built from a single MatchStatsSummary(focal: .me) so no counting predicate
// is ever restated — drifting from MatchStatsSummary is exactly the failure
// class CLAUDE.md §5 warns about. Field names are recorder-framed, not
// focal-relative: `forcedErrorsCaused` cannot be misread backwards the way
// `MatchStatsSummary.opponentForcedErrors` can. See
// docs/features/PERFORMANCE_TRENDS_PLAN.md §5.1.
import Foundation

/// A single eligible match, reduced to the counters `PerformanceTrends` pools
/// and windows. `init?` owns the eligibility rule (§3.5 of the plan) so no
/// call site can forget a clause — a match that fails eligibility simply
/// produces no sample and is absent from every series.
public struct MatchTrendSample: Equatable, Sendable, Identifiable {
    public var id: UUID { matchID }

    // MARK: - Identity and grouping

    public let matchID: UUID
    public let startTime: Date
    /// Finish date, or last recorded activity for provisional matches.
    public let date: Date
    public let matchType: MatchType
    public let matchFormat: MatchFormat
    /// `nil` means a draw OR a still-in-progress match — check `isInProgress`
    /// to tell them apart. In-progress matches are eligible (as of the
    /// owner's request to include them) as long as they clear the
    /// categorized-points threshold; their stats simply reflect the match
    /// so far and grow as it continues.
    public let recorderWon: Bool?
    /// Mirrors `MatchRecord.isInProgress` at the moment this sample was
    /// built. A live match's stats grow point-by-point without `endTime`/
    /// `iWon` ever changing, so callers that need to know whether a value
    /// might still change should check this rather than inferring it from
    /// `recorderWon == nil` (which a completed draw also produces).
    public let isInProgress: Bool
    /// `MatchTags.competitionTypeRaw` at build time. The raw string (not
    /// `CompetitionType`) so a future/unknown case stays "tagged, but not
    /// filterable" rather than being mistaken for untagged. `nil` = no info.
    public let competitionTypeRaw: String?
    /// Ids of the tagged opponents (never names). Empty = untagged.
    public let opponentIDs: Set<UUID>

    // MARK: - Volume

    /// The categorized* fields below are what outcome-mix trend metrics
    /// divide by (§3.6); these all-points fields serve the serve/return/
    /// pressure metrics, which are valid on uncategorized points too.
    public let totalPoints: Int
    public let categorizedPoints: Int
    public let pointsWon: Int
    public let pointsLost: Int
    public let categorizedPointsWon: Int
    public let categorizedPointsLost: Int

    /// `categorizedPoints / totalPoints`. `1.0` when tracking stayed on for
    /// the whole match; lower when the player toggled it off mid-match
    /// (§3.6). Surfaced so a thinly-tracked window can be labelled rather
    /// than silently averaged in (OQ-5).
    public var trackingCoverage: Double {
        totalPoints > 0 ? Double(categorizedPoints) / Double(totalPoints) : 0
    }

    // MARK: - Serve and return

    /// `summary.firstServeTotal` — ALL service points, not just first serves
    /// that landed (MatchStatsSummary.swift:151-154).
    public let servicePoints: Int
    public let categorizedServicePoints: Int
    public let categorizedOpponentServicePoints: Int
    public let firstServesIn: Int
    public let firstServeWins: Int
    public let secondServePoints: Int
    /// Second-serve points that landed in (outcome != .doubleFault) — the
    /// numerator for "2nd Serve In". `summary.secondServeIn`.
    public let secondServesIn: Int
    public let secondServeWins: Int
    public let doubleFaults: Int
    public let returnPointsOnFirst: Int
    public let returnWinsOnFirst: Int
    public let returnPointsOnSecond: Int
    public let returnWinsOnSecond: Int
    public let opponentDoubleFaults: Int
    public var opponentServicePoints: Int { returnPointsOnFirst + returnPointsOnSecond }

    // MARK: - Serve and return by court side

    /// The counters the Serve & Return metrics divide, for one slice of a
    /// match's points. Built only from a `MatchStatsSummary` so no serve or
    /// return predicate is restated here.
    public struct ServeReturnCounts: Equatable, Sendable {
        public let servicePoints: Int
        public let firstServesIn: Int
        public let firstServeWins: Int
        public let secondServePoints: Int
        public let secondServesIn: Int
        public let secondServeWins: Int
        public let returnPointsOnFirst: Int
        public let returnWinsOnFirst: Int
        public let returnPointsOnSecond: Int
        public let returnWinsOnSecond: Int

        public init(servicePoints: Int, firstServesIn: Int, firstServeWins: Int,
                    secondServePoints: Int, secondServesIn: Int, secondServeWins: Int,
                    returnPointsOnFirst: Int, returnWinsOnFirst: Int,
                    returnPointsOnSecond: Int, returnWinsOnSecond: Int) {
            self.servicePoints = servicePoints
            self.firstServesIn = firstServesIn
            self.firstServeWins = firstServeWins
            self.secondServePoints = secondServePoints
            self.secondServesIn = secondServesIn
            self.secondServeWins = secondServeWins
            self.returnPointsOnFirst = returnPointsOnFirst
            self.returnWinsOnFirst = returnWinsOnFirst
            self.returnPointsOnSecond = returnPointsOnSecond
            self.returnWinsOnSecond = returnWinsOnSecond
        }

        init(summary: MatchStatsSummary) {
            self.init(
                servicePoints: summary.firstServeTotal, firstServesIn: summary.firstServeIn,
                firstServeWins: summary.firstServeWins, secondServePoints: summary.secondServeTotal,
                secondServesIn: summary.secondServeIn, secondServeWins: summary.secondServeWins,
                returnPointsOnFirst: summary.returnOppsOnFirst, returnWinsOnFirst: summary.returnWinsOnFirst,
                returnPointsOnSecond: summary.returnOppsOnSecond, returnWinsOnSecond: summary.returnWinsOnSecond
            )
        }
    }

    /// Serve and return counters split by the court side each point was
    /// served from (`CourtSide.of(_:noAdScoring:)`). A side is ABSENT, not
    /// zero, when no point in the match can be placed on it — every match
    /// recorded before `gameScoreAtStart` existed — so its side charts leave a
    /// gap rather than plotting 0%. Points whose side is unknown (a no-ad
    /// deciding point) count in the whole-match figures but on neither side.
    public let serveReturnBySide: [CourtSide: ServeReturnCounts]

    /// The whole-match counters, in the same shape as a side's.
    public var serveReturn: ServeReturnCounts {
        ServeReturnCounts(
            servicePoints: servicePoints, firstServesIn: firstServesIn, firstServeWins: firstServeWins,
            secondServePoints: secondServePoints, secondServesIn: secondServesIn,
            secondServeWins: secondServeWins,
            returnPointsOnFirst: returnPointsOnFirst, returnWinsOnFirst: returnWinsOnFirst,
            returnPointsOnSecond: returnPointsOnSecond, returnWinsOnSecond: returnWinsOnSecond
        )
    }

    /// `nil` side = the whole match. A missing side = no coverage (see
    /// `serveReturnBySide`).
    public func serveReturn(on side: CourtSide?) -> ServeReturnCounts? {
        guard let side else { return serveReturn }
        return serveReturnBySide[side]
    }

    // MARK: - Outcome mix — recorder-framed, deliberately renamed

    public let winnersHit: Int              // summary.myWinners
    public let winnersConceded: Int         // summary.opponentWinners
    public let unforcedErrorsHit: Int       // summary.myUnforcedErrors
    public let unforcedErrorsDrawn: Int     // summary.opponentUnforcedErrors
    public let forcedErrorsConceded: Int    // summary.myForcedErrors
    public let forcedErrorsCaused: Int      // summary.opponentForcedErrors

    // MARK: - Pressure

    public let breakPointOpps: Int
    public let breakPointWins: Int
    public let breakPointsFaced: Int
    public let breakPointsLost: Int
    public let bigPointTotal: Int
    public let bigPointWins: Int

    // MARK: - Rally depth — keyed, never positional

    /// `MatchStatsSummary.rallyDepth` omits empty buckets, so this dictionary
    /// only ever holds the `EndingShot` cases that actually occurred.
    public struct DepthCount: Equatable, Sendable {
        public let total: Int
        public let wins: Int

        public init(total: Int, wins: Int) {
            self.total = total
            self.wins = wins
        }
    }
    public let rallyDepth: [EndingShot: DepthCount]
    public let pointsWithEndingShot: Int
    /// `rallyDepth` split by who served. The split is on `PointStat.server`,
    /// NOT on `EndingShot.serve` — that case is the *phase* a point ended in, so
    /// a point ending on the return shot is still a point I served. Getting
    /// those two axes confused is the easiest mistake available here.
    public let rallyDepthOnServe: [EndingShot: DepthCount]
    public let rallyDepthOnReturn: [EndingShot: DepthCount]
    /// Denominators for the share metrics: points on that side that carry an
    /// ending shot at all. Zero means no coverage, never "no rallies".
    public let pointsWithEndingShotOnServe: Int
    public let pointsWithEndingShotOnReturn: Int


    // MARK: - Fatigue — one slice per played set

    /// One played set's counters. Each family carries its own denominator: win
    /// rate counts every point in the set, movement only the step-sampled ones.
    /// Sharing one denominator across both would repeat §3.6's
    /// mixed-denominator mistake in a new place.
    public struct SetSlice: Equatable, Sendable {
        public let setIndex: Int
        public let points: Int
        public let pointsWon: Int
        public let stepSampledPoints: Int
        public let stepSumLoad: Int
        /// `true` when this set is the match's decider AND the format plays the
        /// decider as a 10-point super-tiebreak rather than a full set — which
        /// `.standard`, the default format, does. A super-tiebreak is a third
        /// set by position but not by workload (a dozen-odd points against
        /// sixty), so it plots as its own series rather than being averaged in
        /// with true third sets.
        public let isDecidingTiebreak: Bool

        public init(setIndex: Int, points: Int, pointsWon: Int,
                    stepSampledPoints: Int, stepSumLoad: Int,
                    isDecidingTiebreak: Bool = false) {
            self.setIndex = setIndex
            self.points = points
            self.pointsWon = pointsWon
            self.stepSampledPoints = stepSampledPoints
            self.stepSumLoad = stepSumLoad
            self.isDecidingTiebreak = isDecidingTiebreak
        }
    }

    /// One slice per played set, ordered by `setIndex`. Empty when the match
    /// can't support a per-set reading at all — see `setSlices(record:summary:)`.
    /// Coverage minimums are NOT applied here; they belong to the metrics, which
    /// need different ones for a full set and a super-tiebreak.
    public let setSlices: [SetSlice]

    /// The slice for `index`, but only when it is a genuine full set — a
    /// deciding super-tiebreak is excluded so it can't also be plotted as
    /// "Set 3".
    public func fullSetSlice(_ index: Int) -> SetSlice? {
        setSlices.first { $0.setIndex == index && !$0.isDecidingTiebreak }
    }

    /// The deciding set when the format played it as a super-tiebreak.
    public var decidingTiebreakSlice: SetSlice? {
        setSlices.first(where: \.isDecidingTiebreak)
    }

    // MARK: - Eligibility

    /// Minimum categorized points for a match to be worth trending. Same
    /// threshold `RecCoachInsights.generate` already uses to refuse thin
    /// data (RecCoachInsights.swift:78) — one number, cited not re-invented.
    public static let minimumCategorizedPoints = 20


    public init(
        matchID: UUID, startTime: Date, matchType: MatchType, matchFormat: MatchFormat,
        recorderWon: Bool?, isInProgress: Bool, totalPoints: Int, categorizedPoints: Int, pointsWon: Int,
        pointsLost: Int, categorizedPointsWon: Int, categorizedPointsLost: Int,
        servicePoints: Int, categorizedServicePoints: Int, categorizedOpponentServicePoints: Int,
        firstServesIn: Int, firstServeWins: Int, secondServePoints: Int, secondServesIn: Int, secondServeWins: Int,
        doubleFaults: Int, returnPointsOnFirst: Int, returnWinsOnFirst: Int,
        returnPointsOnSecond: Int, returnWinsOnSecond: Int, opponentDoubleFaults: Int,
        winnersHit: Int, winnersConceded: Int, unforcedErrorsHit: Int, unforcedErrorsDrawn: Int,
        forcedErrorsConceded: Int, forcedErrorsCaused: Int, breakPointOpps: Int,
        breakPointWins: Int, breakPointsFaced: Int, breakPointsLost: Int, bigPointTotal: Int,
        bigPointWins: Int, rallyDepth: [EndingShot: DepthCount], pointsWithEndingShot: Int,
        rallyDepthOnServe: [EndingShot: DepthCount] = [:],
        rallyDepthOnReturn: [EndingShot: DepthCount] = [:],
        pointsWithEndingShotOnServe: Int = 0, pointsWithEndingShotOnReturn: Int = 0,
        setSlices: [SetSlice] = [],
        serveReturnBySide: [CourtSide: ServeReturnCounts] = [:],
        competitionTypeRaw: String? = nil,
        opponentIDs: Set<UUID> = [],
        date: Date? = nil
    ) {
        self.matchID = matchID
        self.startTime = startTime
        self.date = date ?? startTime
        self.matchType = matchType
        self.matchFormat = matchFormat
        self.recorderWon = recorderWon
        self.isInProgress = isInProgress
        self.totalPoints = totalPoints
        self.categorizedPoints = categorizedPoints
        self.pointsWon = pointsWon
        self.pointsLost = pointsLost
        self.categorizedPointsWon = categorizedPointsWon
        self.categorizedPointsLost = categorizedPointsLost
        self.servicePoints = servicePoints
        self.categorizedServicePoints = categorizedServicePoints
        self.categorizedOpponentServicePoints = categorizedOpponentServicePoints
        self.firstServesIn = firstServesIn
        self.firstServeWins = firstServeWins
        self.secondServePoints = secondServePoints
        self.secondServesIn = secondServesIn
        self.secondServeWins = secondServeWins
        self.doubleFaults = doubleFaults
        self.returnPointsOnFirst = returnPointsOnFirst
        self.returnWinsOnFirst = returnWinsOnFirst
        self.returnPointsOnSecond = returnPointsOnSecond
        self.returnWinsOnSecond = returnWinsOnSecond
        self.opponentDoubleFaults = opponentDoubleFaults
        self.winnersHit = winnersHit
        self.winnersConceded = winnersConceded
        self.unforcedErrorsHit = unforcedErrorsHit
        self.unforcedErrorsDrawn = unforcedErrorsDrawn
        self.forcedErrorsConceded = forcedErrorsConceded
        self.forcedErrorsCaused = forcedErrorsCaused
        self.breakPointOpps = breakPointOpps
        self.breakPointWins = breakPointWins
        self.breakPointsFaced = breakPointsFaced
        self.breakPointsLost = breakPointsLost
        self.bigPointTotal = bigPointTotal
        self.bigPointWins = bigPointWins
        self.rallyDepth = rallyDepth
        self.pointsWithEndingShot = pointsWithEndingShot
        self.rallyDepthOnServe = rallyDepthOnServe
        self.rallyDepthOnReturn = rallyDepthOnReturn
        self.pointsWithEndingShotOnServe = pointsWithEndingShotOnServe
        self.pointsWithEndingShotOnReturn = pointsWithEndingShotOnReturn
        self.setSlices = setSlices
        self.serveReturnBySide = serveReturnBySide
        self.competitionTypeRaw = competitionTypeRaw
        self.opponentIDs = opponentIDs
    }

    /// `nil` when the match is ineligible (§3.5): a format that disables
    /// point tracking, too few categorized points so far, or a match recorded
    /// for someone else (the recorder didn't play, so it isn't their trend).
    /// In-progress matches ARE eligible once they clear the categorized-points
    /// threshold — their stats simply reflect the match as scored so far.
    public init?(record: MatchRecord) {
        guard !record.isRecordedForOthers else { return nil }
        guard !record.matchFormat.config.disablesPointTracking else { return nil }

        let summary = MatchStatsSummary(stats: record.stats, focal: .me,
                                        setElapsedSeconds: record.setElapsedSeconds, resumeEvents: record.resumeEvents)
        // MatchStatsSummary has no direct categorizedPoints field; derive it
        // from the two it does expose.
        let categorizedTotal = summary.totalPoints - summary.uncategorizedCount
        guard categorizedTotal >= Self.minimumCategorizedPoints else { return nil }
        self.init(record: record, summary: summary)
    }

    /// The same single-summary projection WITHOUT the eligibility gates —
    /// for pairwise match comparison (`MatchComparison`), where no archive or
    /// point-count minimum applies and every metric's own zero-denominator
    /// guard (`TrendMetric.ratio(in:)`) decides what is "Not recorded". Trends
    /// must keep using `init?(record:)`.
    init(record: MatchRecord, summary: MatchStatsSummary) {
        let categorizedTotal = summary.totalPoints - summary.uncategorizedCount

        func depthDictionary(_ stats: [MatchStatsSummary.RallyDepthStat]) -> [EndingShot: DepthCount] {
            var out: [EndingShot: DepthCount] = [:]
            for stat in stats {
                out[stat.shot] = DepthCount(total: stat.total, wins: stat.wins)
            }
            return out
        }
        let depth = depthDictionary(summary.rallyDepth)
        let pointsWithShot = summary.rallyDepth.reduce(0) { $0 + $1.total }
        let serveDepth = depthDictionary(summary.rallyDepthOnServe)
        let returnDepth = depthDictionary(summary.rallyDepthOnReturn)

        self.init(
            matchID: record.id, startTime: record.startTime, matchType: record.matchType,
            matchFormat: record.matchFormat, recorderWon: record.iWon,
            isInProgress: record.isInProgress,
            totalPoints: summary.totalPoints, categorizedPoints: categorizedTotal,
            pointsWon: summary.pointsWon, pointsLost: summary.lostPoints,
            categorizedPointsWon: summary.categorizedPointsWon,
            categorizedPointsLost: summary.categorizedPointsLost,
            servicePoints: summary.firstServeTotal,
            categorizedServicePoints: summary.categorizedServicePoints,
            categorizedOpponentServicePoints: summary.categorizedOpponentServicePoints,
            firstServesIn: summary.firstServeIn, firstServeWins: summary.firstServeWins,
            secondServePoints: summary.secondServeTotal, secondServesIn: summary.secondServeIn,
            secondServeWins: summary.secondServeWins,
            doubleFaults: summary.doubleFaults,
            returnPointsOnFirst: summary.returnOppsOnFirst, returnWinsOnFirst: summary.returnWinsOnFirst,
            returnPointsOnSecond: summary.returnOppsOnSecond, returnWinsOnSecond: summary.returnWinsOnSecond,
            opponentDoubleFaults: summary.opponentDoubleFaults,
            winnersHit: summary.myWinners, winnersConceded: summary.opponentWinners,
            unforcedErrorsHit: summary.myUnforcedErrors, unforcedErrorsDrawn: summary.opponentUnforcedErrors,
            forcedErrorsConceded: summary.myForcedErrors, forcedErrorsCaused: summary.opponentForcedErrors,
            breakPointOpps: summary.breakPointOpps, breakPointWins: summary.breakPointWins,
            breakPointsFaced: summary.breakPointsFaced, breakPointsLost: summary.breakPointsLost,
            bigPointTotal: summary.bigPointTotal, bigPointWins: summary.bigPointWins,
            rallyDepth: depth, pointsWithEndingShot: pointsWithShot,
            rallyDepthOnServe: serveDepth, rallyDepthOnReturn: returnDepth,
            pointsWithEndingShotOnServe: summary.rallyDepthOnServe.reduce(0) { $0 + $1.total },
            pointsWithEndingShotOnReturn: summary.rallyDepthOnReturn.reduce(0) { $0 + $1.total },
            setSlices: Self.setSlices(record: record, summary: summary),
            serveReturnBySide: Self.serveReturnBySide(record: record),
            competitionTypeRaw: record.tags?.competitionTypeRaw,
            opponentIDs: Set(record.tags?.opponents.map(\.id) ?? []),
            date: MatchChronology.date(record)
        )
    }

    // MARK: - Court-side split

    /// Serve/return counters per court side. Each side is a
    /// `MatchStatsSummary(focal: .me)` over just that side's points — the same
    /// counting the whole-match figures use, never a second set of predicates.
    /// Serve and return counts are per-point, so summarising a subset gives
    /// exactly that subset's figures.
    private static func serveReturnBySide(record: MatchRecord) -> [CourtSide: ServeReturnCounts] {
        let noAd = record.matchFormat.config.noAdScoring
        let bySide = Dictionary(grouping: record.stats.compactMap { point in
            CourtSide.of(point, noAdScoring: noAd).map { (side: $0, point: point) }
        }, by: \.side)
        return bySide.mapValues { entries in
            ServeReturnCounts(summary: MatchStatsSummary(stats: entries.map(\.point), focal: .me))
        }
    }

    // MARK: - Per-set slices

    /// One slice per played set, ordered by `setIndex`, or empty when the match
    /// can't support a per-set reading.
    ///
    /// Two structural rules live here rather than in the metrics:
    ///
    /// - **The match reached a second set.** A single-set match has nothing to
    ///   compare across, so it contributes no fatigue data at all. This also
    ///   excludes the tiebreak-only formats (`.superTiebreak`,
    ///   `.perpetualSuperTiebreak`) and `.quick4Games`, all of which play one
    ///   set. The bar counts sets REACHED, from `setScores` — a match whose
    ///   second set is under way has reached it even before its first point.
    /// - **Nothing from the set in play.** An in-progress match's current set is
    ///   still being played, so its rates would drift point by point. Only that
    ///   set is dropped: its finished sets are as good as any completed match's,
    ///   and every other counter on the sample stays valid for a live match.
    ///   Which set that is comes from `setScores`, never from the points — see
    ///   the note in the body.
    ///
    /// Point-count minimums are deliberately NOT applied here: a full set and a
    /// 10-point super-tiebreak need different ones, and that is the metrics'
    /// business (`TrendMetric.minimumFullSetPoints` / `minimumTiebreakPoints`).
    ///
    /// `record.stats` needs no sorting — every figure is a per-set count, so
    /// point order within a set is irrelevant.
    ///
    /// The step slices deliberately **drop each set's first sample**. A
    /// `stepsTimeline` entry's load is measured from the previous sample, so a
    /// set's first entry is not comparable to the rest: in the opening set it is
    /// the match-wide baseline (load 0 by definition), and in every later set it
    /// spans the whole inter-set changeover. Both distortions push the same way
    /// — "you moved more when tired" — in the metric that exists to answer that
    /// question. Two sets of identical movement read 3.87 vs 4.00 before this
    /// drop and equal after it.
    private static func setSlices(record: MatchRecord, summary: MatchStatsSummary) -> [SetSlice] {
        var pointsBySet: [Int: (points: Int, won: Int)] = [:]
        for stat in record.stats {
            var entry = pointsBySet[stat.setIndex] ?? (points: 0, won: 0)
            entry.points += 1
            if stat.winner == .me { entry.won += 1 }
            pointsBySet[stat.setIndex] = entry
        }

        // Which set is IN PLAY comes from `setScores`, not from the points.
        // `ScoringEngine.completeSet` appends the next set's empty `SetScore`
        // the instant one is won, so a live match sitting at "second set, 0-0"
        // already carries two set scores while its points still only reach set
        // index 0. Reading the set in play off the highest set index in `stats`
        // therefore pointed at the FINISHED first set and dropped it as though
        // it were still being played — and a match spends the whole changeover
        // in exactly that state, which is when a player is most likely to open
        // Trends mid-match. `LiveScoreboardView` already splits a live record
        // this way (`setScores.dropLast()` for the finished sets, `.last` for
        // the one in play); this is the same rule, stated once more here.
        //
        // The highest set index carrying points stays as a FLOOR: a record
        // whose points somehow run past its set scores must not have a set
        // still in play mistaken for a finished one. It also keeps the rule
        // working on a record with no set scores at all.
        let highestSetWithPoints = pointsBySet.keys.max() ?? -1
        let setInPlay: Int? = record.isInProgress
            ? max(record.setScores.count - 1, highestSetWithPoints)
            : nil

        // The match must have REACHED a second set. Counting sets reached —
        // rather than sets carrying points, or sets left after the drop below —
        // is what keeps this a statement about the MATCH: it still excludes the
        // one-set formats and a live match in its first set, while a best-of-3
        // that has started its second contributes the first. Judging it on what
        // survived the drop demanded two FINISHED sets, so Fatigue plotted a
        // live match only once it reached a third — the rarest state it is ever
        // in. "Set 1" is its own cross-match series, so a lone finished first
        // set belongs on it; the absent Set 2 dot is the honest gap, exactly as
        // Set 3 is absent for a completed straight-sets win.
        let setsReached = max(record.setScores.count, highestSetWithPoints + 1)
        guard setsReached >= 2 else { return [] }

        // `setInPlay` is at or above every set carrying points, so `!=` drops
        // exactly the tail — never a set from the middle.
        let playedSets = pointsBySet.keys.sorted().filter { $0 != setInPlay }
        guard let decidingIndex = playedSets.last else { return [] }

        // The decider is a super-tiebreak when the FORMAT says so — `.standard`,
        // the default, plays its third set as a 10-point tiebreak, while
        // `.bestOf3FullFinalSet` plays a real one.
        //
        // But the format only describes what the decider WOULD be; a match has
        // to actually reach it. The deciding set is the one that can only be
        // played at one-set-all, which for a best-of-(2n−1) is index 2n−2 — set
        // index 2 in a best-of-3. Testing "is this the last set played" instead
        // mislabels every straight-sets win: a 6-4 6-3 in `.standard` ends at
        // index 1, and flagging that ordinary second set as the decider drops
        // Set 2 from the chart entirely while filling the Super TB series with
        // regular second sets.
        // `MatchFormatConfig.isDecidingSuperTiebreak(setIndex:)` is that exact
        // positional test, and it additionally requires `playRegularSets` —
        // which matters now that a live match can be in scope with a single
        // finished set: the perpetual-tiebreak format's set 0 is both the
        // format's decider index and the only played set, and would otherwise be
        // labelled "Set 3 (Super TB)" the moment its second tiebreak began.
        let config = record.matchFormat.config

        // Bucket the timeline once rather than re-filtering it per set.
        let stepsBySet = Dictionary(grouping: record.resumeEvents.isEmpty ? summary.stepsTimeline : [], by: \.setIndex)

        // `decidingIndex` is the last set in scope, so for a live match it is
        // the last FINISHED one — never the decider, which the match has not
        // reached. `isDecidingSuperTiebreak(setIndex:)` below already enforces
        // that positionally; this is why it must stay rather than be simplified
        // to "the last set".
        return playedSets.map { index in
            let counts = pointsBySet[index] ?? (points: 0, won: 0)
            // `stepsTimeline` is chronological, so `dropFirst` removes this
            // set's non-comparable opening delta (see the note above).
            let steps = (stepsBySet[index] ?? []).dropFirst()
            return SetSlice(
                setIndex: index,
                points: counts.points,
                pointsWon: counts.won,
                stepSampledPoints: steps.count,
                stepSumLoad: steps.reduce(0) { $0 + $1.perPointSteps },
                isDecidingTiebreak: config.isDecidingSuperTiebreak(setIndex: index)
                    && index == decidingIndex
            )
        }
    }

}
