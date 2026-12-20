import Foundation

/// Separate rolling limits keep completed matches from displacing resumable ones.
public enum WatchHistory {
    public static let completedCap = 25
    public static let inProgressCap = 15
    /// Normal capacity, excluding explicitly transferred unfinished matches.
    public static let cap = completedCap + inProgressCap

    /// Keep one chronological list. A completed draw belongs with other finishes.
    public static func retained(_ records: [MatchRecord], protectedIDs: Set<UUID> = []) -> [MatchRecord] {
        var completed = 0
        var unfinished = 0
        return records.sorted(by: MatchChronology.newestFirst).filter { record in
            if record.isInProgress {
                if protectedIDs.contains(record.id) { return true }
                unfinished += 1
                return unfinished <= inProgressCap
            }
            completed += 1
            return completed <= completedCap
        }
    }

    /// Include over-limit legacy histories in the pre-trim archive push.
    public static func needsArchivePush(beforeSaving record: MatchRecord, in history: [MatchRecord]) -> Bool {
        var completed = record.isInProgress ? 0 : 1
        var unfinished = record.isInProgress ? 1 : 0
        for stored in history where stored.id != record.id {
            if stored.isInProgress { unfinished += 1 } else { completed += 1 }
        }
        return completed > completedCap || unfinished > inProgressCap
    }

    /// The records a full-history push may carry while `liveMatchID` is live.
    ///
    /// A failed write can leave an unfinished copy in history after resume.
    /// Omit it from history pushes, including to older phones that still apply
    /// unfinished records in arrival order. Completed copies always pass.
    public static func recordsForPush(_ records: [MatchRecord], liveMatchID: UUID?) -> [MatchRecord] {
        guard let liveMatchID else { return records }
        return records.filter { $0.id != liveMatchID || !$0.isInProgress }
    }
}
