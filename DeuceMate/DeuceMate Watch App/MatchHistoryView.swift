// MatchHistoryView.swift
import SwiftUI
import DeuceMateCore

/// Renders a score string with the tiebreak parenthetical (e.g. "(7-2)") as superscript.
/// Identifies the tiebreak paren by checking that the preceding character is a digit,
/// distinguishing it from a game-score paren like "(30-0)" that follows whitespace.
func styledScore(_ score: String, superSize: CGFloat) -> AttributedString {
    var result = AttributedString(score)
    var searchStart = result.startIndex
    while searchStart < result.endIndex,
          let openParen = result[searchStart...].range(of: "(") {
        let prevIdx = openParen.lowerBound
        if prevIdx > result.startIndex &&
           result.characters[result.characters.index(before: prevIdx)].isNumber {
            guard let closeParen = result[openParen.upperBound...].range(of: ")") else { break }
            let tbRange = openParen.lowerBound..<closeParen.upperBound
            result[tbRange].swiftUI.font = .system(size: superSize, weight: .semibold).monospacedDigit()
            result[tbRange].swiftUI.baselineOffset = superSize * 0.5
            searchStart = closeParen.upperBound
        } else {
            searchStart = openParen.upperBound
        }
    }
    return result
}

/// Shows resumable matches first, newest first within each section.
/// Tapping a row drills into a `MatchStatsView`. In-progress rows include a
/// "Resume this match" button inside that drill-down.
struct MatchHistoryView: View {
    @EnvironmentObject private var viewModel: ScoreViewModel
    @State private var records: [MatchRecord] = []
    @State private var isHistoryUnreadable = false
    @State private var selected: MatchRecord?

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MMM-dd HH:mm"
        return f
    }()

    var body: some View {
        Group {
            if records.isEmpty && isHistoryUnreadable {
                VStack(spacing: 8) {
                    Label("History Unavailable", systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.orange)
                    Text("Past matches couldn't be read. They have been preserved untouched and won't be overwritten.")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding()
            } else if records.isEmpty {
                VStack(spacing: 8) {
                    Text("No past matches yet.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("Finish a match to see it here. Enable Point Outcome Tracking to include full match stats.")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding()
            } else {
                List {
                    let pending = records.filter(\.isInProgress)
                    let finished = records.filter { !$0.isInProgress }
                    if !pending.isEmpty {
                        Section("In Progress · \(pending.count)") { historyRows(pending) }
                    }
                    if !finished.isEmpty {
                        Section("Completed · \(finished.count)") { historyRows(finished) }
                    }
                    Text("Latest \(WatchHistory.completedCap) completed and \(WatchHistory.inProgressCap) in progress. Unfinished matches you send with Sync to Watch stay until completed or removed.")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .onAppear {
            reloadHistory()
        }
        .onReceive(NotificationCenter.default.publisher(for: .watchMatchHistoryDidChange)) { _ in
            reloadHistory()
        }
        .sheet(item: $selected, onDismiss: {
            reloadHistory()
        }) { record in
            MatchStatsView(stats: record.stats,
                           setScores: record.setScores,
                           title: title(for: record),
                           matchType: record.matchType,
                           matchFormat: record.matchFormat,
                           matchIsComplete: !record.isInProgress,
                           tagsLine: record.tags?.displayLine,
                           resumableRecord: record.isInProgress ? record : nil,
                           completedRecord: record.isInProgress ? nil : record,
                           setElapsedSeconds: record.setElapsedSeconds,
                           currentSetSessionStart: nil,
                           totalSteps: record.totalSteps,
                           totalCaloriesKcal: record.totalCaloriesKcal)
                .environmentObject(viewModel)
        }
    }

    private func historyRows(_ records: [MatchRecord]) -> some View {
        ForEach(records) { record in
            Button { selected = record } label: {
                rowView(for: record)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive) {
                    StatsStore.shared.removeMatch(id: record.id)
                    reloadHistory()
                    if !isHistoryUnreadable {
                        WatchMatchSyncService.shared.sendManifest()
                    }
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    private func reloadHistory() {
        if let loaded = StatsStore.shared.loadHistoryOrNil() {
            records = loaded
            isHistoryUnreadable = false
        } else {
            records = []
            isHistoryUnreadable = true
        }
    }

    @ViewBuilder
    private func rowView(for record: MatchRecord) -> some View {
        let isInProgress = record.isInProgress
        let formatLine = record.matchFormat.displayLabel
            + (record.matchType == .doubles ? " · Doubles" : " · Singles")
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(MatchChronology.caption(record, formatter: MatchHistoryView.dateFormatter))
                    .font(.system(size: 11, weight: .semibold))
                Spacer()
                if isInProgress {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 9))
                        .foregroundStyle(.yellow)
                }
            }
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(styledScore(resultLabel(for: record), superSize: 7))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(formatLine)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    // Read-only, phone-authored (v1). One truncating line so a
                    // long name or a large Dynamic Type size can't grow the row.
                    if let tagsLine = record.tags?.displayLine {
                        Text(tagsLine)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .accessibilityLabel("Match details: \(tagsLine)")
                    }
                }
                Spacer()
                if isInProgress {
                    Text("\(record.stats.count) pts")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                } else if hasPointOutcomeStats(record) {
                    Label("Match Stats", systemImage: "chart.bar")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                } else {
                    Label("Score Only", systemImage: "list.number")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func resultLabel(for record: MatchRecord) -> String {
        if record.isInProgress { return inProgressScoreLabel(for: record) }
        if record.matchFormat == .perpetualPoints, let tb = record.setScores.first {
            return "Final \(CompactScoreLine.setScore(tb, setIndex: 0, matchFormat: record.matchFormat))"
        }
        if record.matchFormat == .superTiebreak, let tb = record.setScores.first {
            let result = completedResultLabel(for: record)
            return "\(result) \(CompactScoreLine.setScore(tb, setIndex: 0, matchFormat: record.matchFormat))"
        }
        if record.matchFormat == .perpetualSuperTiebreak {
            let scores = record.setScores.enumerated().map {
                CompactScoreLine.setScore($1, setIndex: $0, matchFormat: record.matchFormat)
            }
            let scoreStr = scores.count > 4
                ? scores.prefix(3).joined(separator: ", ") + ", … (\(scores.count))"
                : scores.joined(separator: ", ")
            let result = completedResultLabel(for: record)
            return "\(result) \(scoreStr)"
        }
        let result = completedResultLabel(for: record)
        let scores = CompactScoreLine.completed(
            setScores: record.setScores,
            matchFormat: record.matchFormat,
            separator: ", "
        )
        return "\(result) \(scores)"
    }

    private func completedResultLabel(for record: MatchRecord) -> String {
        record.iWon.map { $0 ? "Won" : "Lost" } ?? "Draw"
    }

    private func inProgressScoreLabel(for record: MatchRecord) -> String {
        CompactScoreLine.inProgress(record) ?? "In Progress"
    }


    private func title(for record: MatchRecord) -> String {
        if record.isInProgress {
            return MatchChronology.caption(record, formatter: MatchHistoryView.dateFormatter)
        }
        return hasPointOutcomeStats(record) ? "Match Stats" : "Score Only Match"
    }

    private func hasPointOutcomeStats(_ record: MatchRecord) -> Bool {
        !record.stats.isEmpty
    }
}
