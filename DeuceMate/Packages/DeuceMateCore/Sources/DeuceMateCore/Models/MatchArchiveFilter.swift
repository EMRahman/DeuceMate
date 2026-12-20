import Foundation

/// Search only user-visible match metadata. Private notes and player profiles stay out.
public struct MatchArchiveFilter: Equatable, Sendable {
    public var query = ""
    public var inProgress: Bool?
    public var onWatch: Bool?
    public var type: MatchType?
    public var competition: CompetitionType?

    public init() {}

    public var isActive: Bool {
        !terms.isEmpty || inProgress != nil || onWatch != nil || type != nil || competition != nil
    }

    private var terms: [String] { query.split(whereSeparator: \.isWhitespace).map(String.init) }

    public func results(in records: [MatchRecord], watchIDs: Set<UUID>) -> [MatchRecord] {
        guard isActive else { return records }
        let words = terms
        return records.filter { record in
            if let inProgress, record.isInProgress != inProgress { return false }
            if let onWatch, watchIDs.contains(record.id) != onWatch { return false }
            if let type, record.matchType != type { return false }
            if let competition, record.tags?.competitionType != competition { return false }
            guard !words.isEmpty else { return true }

            let tags = record.tags
            var fields = tags?.opponents.map(\.name) ?? []
            fields.append(tags?.partner?.name ?? "")
            fields.append(tags?.competitionType?.displayLabel ?? "")
            fields.append(record.matchType == .doubles ? "Doubles" : "Singles")
            for date in Set([record.startTime, MatchChronology.date(record)]) {
                fields.append(date.formatted(date: .long, time: .omitted))
                fields.append(date.formatted(date: .numeric, time: .omitted))
                fields.append(date.formatted(date: .abbreviated, time: .omitted))
            }
            let text = fields.joined(separator: " ")
            return words.allSatisfy { text.localizedStandardContains($0) }
        }
    }
}
