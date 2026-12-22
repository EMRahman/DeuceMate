import SwiftUI
import DeuceMateCore

/// Compact archive entry point for the opponent directory, rendered inside the
/// combined top section on `PastMatchesView`.
struct OpponentsSection: View {
    let records: [MatchRecord]
    let forgotten: ForgottenPlayerLedger

    private var opponents: [RosterEntry] {
        OpponentDirectory.entries(from: records, forgotten: forgotten)
    }

    var body: some View {
        NavigationLink {
            OpponentsView()
        } label: {
            HStack {
                Label("Opponents", systemImage: "person.2")
                Spacer()
                Text(opponents.count.formatted())
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .accessibilityIdentifier("opponents-section-link")
    }
}
