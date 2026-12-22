// PastMatchesView.swift — iPhone equivalent of the watch's MatchHistoryView.
import SwiftUI
import StoreKit
import DeuceMateCore

/// Renders a score string with the tiebreak parenthetical (e.g. "(7-2)") as superscript.
/// The tiebreak paren is identified by being directly preceded by a digit, which
/// distinguishes it from a game-score paren like "(30-0)" that follows whitespace.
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
            result[tbRange].swiftUI.font = .system(size: superSize, weight: .bold).monospacedDigit()
            result[tbRange].swiftUI.baselineOffset = superSize * 0.45
            searchStart = closeParen.upperBound
        } else {
            searchStart = openParen.upperBound
        }
    }
    return result
}

/// Publishes visible archive-row frames in global coordinates. Permanent-delete
/// presentation snapshots one of these frames before the swipe cell is torn down,
/// so the dialog can remain owned by the stable List without losing its row origin.
private struct MatchRowFramePreferenceKey: PreferenceKey {
    static var defaultValue: [UUID: CGRect] = [:]

    static func reduce(
        value: inout [UUID: CGRect],
        nextValue: () -> [UUID: CGRect]
    ) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

/// Non-publishing cache for row geometry. Swipe actions translate their row while
/// UIKit animates; keeping those rapidly-changing frames out of SwiftUI `@State`
/// prevents geometry observation from rebuilding the List mid-gesture.
@MainActor
private final class MatchRowFrameCache {
    private var frames: [UUID: CGRect] = [:]

    func replace(with frames: [UUID: CGRect]) {
        self.frames = frames
    }

    func frame(for id: UUID) -> CGRect? {
        frames[id]
    }
}

/// Reveals the top search bar when the user pulls down at the top of the list.
/// Requiring an active drag prevents initial layout or bounce-back from opening
/// search unexpectedly.
private struct PullToRevealSearchModifier: ViewModifier {
    @Binding var isRevealed: Bool
    @Binding var isDragging: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .onScrollPhaseChange { _, newPhase in
                    isDragging = newPhase == .interacting
                }
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    geometry.contentOffset.y + geometry.contentInsets.top
                } action: { _, overscroll in
                    if isDragging && !isRevealed && overscroll <= -24 {
                        withAnimation(.snappy) { isRevealed = true }
                    }
                }
        } else {
            content
        }
    }
}

struct WatchTransferControl: View {
    @EnvironmentObject private var syncService: PhoneMatchSyncService
    let record: MatchRecord
    let idleText: String

    var body: some View {
        let status = syncService.transferStatus[record.id]
        Label(status?.message ?? idleText, systemImage: status == nil ? "iphone" : "applewatch")
        Spacer()
        if status == nil || status?.canRetry == true {
            Button(status == nil ? "Sync to Watch" : "Retry") {
                syncService.sendMatchToWatch(record)
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("watch-transfer-\(record.id.uuidString)")
        } else {
            ProgressView().controlSize(.small)
        }
    }
}

struct PastMatchesView: View {
    @EnvironmentObject private var store: PhoneStatsStore
    @EnvironmentObject private var syncService: PhoneMatchSyncService
    @ObservedObject private var notesStore: MatchNotesStore = .shared
    @ObservedObject private var reminderCoordinator: ArchiveExportReminderCoordinator = .shared
    @Environment(\.appTheme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase

    @State private var archiveFilter = MatchArchiveFilter()
    @State private var showArchiveSearch = false
    @State private var isListDragging = false
    @State private var showICloudStatusPopover = false
    @State private var pendingICloudAction: PendingICloudAction?
    @FocusState private var isSearchFieldFocused: Bool
    @State private var selected: MatchRecord?
    @State private var reviewPrompt = ReviewPromptCoordinator()
    @State private var showSettings = false
    @State private var scoreboard = LiveScoreboardPresentation()
    @State private var showManualEntry = false
    @State private var showICloudGuide = false
    @State private var showRestorePrompt = false
    @State private var showArchiveExport = false
    @State private var archiveExportStatus: ArchiveTransferStatus?
    @State private var deferExportReminderUntilNextAppear = false
    @State private var showArchiveDiagnostics = false
    @State private var pendingDelete: PendingDelete?
    @State private var matchRowFrameCache = MatchRowFrameCache()
    // Retain the origin through dismissal; clearing the pending item must not
    // move the popover's source while its dismissal animation is still running.
    @State private var deleteSourceFrame: CGRect?

    /// A match awaiting permanent-deletion confirmation. Permanent deletion is the
    /// one destructive action: it drops the phone's retained copy and, when the
    /// match is also on the watch, issues a watch-side delete — so it's gone
    /// everywhere. The everyday "Remove from Watch" only frees watch space (the
    /// iPhone keeps its copy) and is never routed here.
    ///
    /// This is a snapshot taken at the moment of the tap, so the confirmation copy
    /// can't drift from what `performPermanentDelete` will actually do. The source
    /// frame is stored separately so it also survives confirmation dismissal.
    private struct PendingDelete: Identifiable {
        let record: MatchRecord
        let onWatch: Bool
        var id: UUID { record.id }
    }

    private enum PendingICloudAction {
        case guide
        case diagnostics
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    private var archiveSearch: some View {
        Section {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search players", text: $archiveFilter.query)
                    .focused($isSearchFieldFocused)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                if !archiveFilter.query.isEmpty {
                    Button("Clear search", systemImage: "xmark.circle.fill") { archiveFilter.query = "" }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.secondary)
                        .buttonStyle(.borderless)
                }
                Menu {
                    Picker("Status", selection: $archiveFilter.inProgress) {
                        Text("All statuses").tag(nil as Bool?)
                        Text("In Progress").tag(true as Bool?)
                        Text("Completed").tag(false as Bool?)
                    }
                    if syncService.isPaired {
                        Picker("Storage", selection: $archiveFilter.onWatch) {
                            Text("All devices").tag(nil as Bool?)
                            Text("On Watch").tag(true as Bool?)
                            Text("iPhone Only").tag(false as Bool?)
                        }
                    }
                    Picker("Match type", selection: $archiveFilter.type) {
                        Text("All types").tag(nil as MatchType?)
                        Text("Singles").tag(MatchType.singles as MatchType?)
                        Text("Doubles").tag(MatchType.doubles as MatchType?)
                    }
                    Picker("Competition", selection: $archiveFilter.competition) {
                        Text("All competitions").tag(nil as CompetitionType?)
                        ForEach(CompetitionType.allCases) { competition in
                            Text(competition.displayLabel).tag(competition as CompetitionType?)
                        }
                    }
                } label: {
                    Label(
                        "Filter matches",
                        systemImage: archiveFilter.hasFacetFilters
                            ? "line.3.horizontal.decrease.circle.fill"
                            : "line.3.horizontal.decrease.circle"
                    )
                    .labelStyle(.iconOnly)
                }
                .menuStyle(.borderlessButton)
                Button("Cancel") {
                    isSearchFieldFocused = false
                    archiveFilter = MatchArchiveFilter()
                    withAnimation(.snappy) { showArchiveSearch = false }
                }
                .font(.subheadline)
                .buttonStyle(.borderless)
            }
            if archiveFilter.isActive {
                let labels = [
                    archiveFilter.inProgress.map { $0 ? "In Progress" : "Completed" },
                    archiveFilter.onWatch.map { $0 ? "On Watch" : "iPhone Only" },
                    archiveFilter.type.map { $0 == .singles ? "Singles" : "Doubles" },
                    archiveFilter.competition?.displayLabel
                ].compactMap { $0 }
                HStack {
                    if !labels.isEmpty {
                        Text(labels.joined(separator: " · ")).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Clear all") { archiveFilter = MatchArchiveFilter() }
                        .buttonStyle(.borderless)
                }
                .font(.subheadline)
            }
        }
    }

    /// The archive list, extracted from `body`.
    ///
    /// `body` had grown large enough that the Swift type-checker gave up on it
    /// as a single expression once the Trends section gained a second stored
    /// property — the exact symptom TECHNICAL_DEBT #13 predicts for this file.
    /// This is a pure move: no behaviour change, no reordering.
    @ViewBuilder
    private var archiveList: some View {
        List {
            // Compute archive data once at the top so both sections can
            // reference pastRecords (e.g. the live-match footer needs it).
            let archiveIDs = Set(store.history.map(\.id))
            let activeID = syncService.activeMatchID
            // Exclude permanently-deleted (tombstoned) ids: a queued watch
            // delete may not have pruned the cached mirror yet, and a stale
            // "On Apple Watch only" row must not let "Sync to iPhone" undo a
            // permanent delete.
            let watchOnly = syncService.isPaired
                ? syncService.watchMirror.filter {
                    !archiveIDs.contains($0.id) && !store.tombstoneIDs.contains($0.id)
                  }
                : []
            // store.history is already newest-first; only combine and
            // re-sort when there are watch-only rows (rare), so the
            // common path skips re-sorting the whole archive each render.
            let pastRecords: [MatchRecord] = watchOnly.isEmpty
                ? store.history.filter { $0.id != activeID }
                : (store.history + watchOnly)
                    .filter { $0.id != activeID }
                    .sorted(by: MatchChronology.newestFirst)

            let storedLive = store.history.first(where: { $0.id == activeID })
            let compactLive = syncService.liveState?.record
            let hasLiveMatch = liveSectionDisplayRecord(stored: storedLive, live: compactLive) != nil

            let results = archiveFilter.results(in: pastRecords, watchIDs: syncService.isPaired ? syncService.onWatchIDs : [])
            let inProgressResults = results.filter(\.isInProgress)
            let completedResults = results.filter { !$0.isInProgress }

            if showArchiveSearch || archiveFilter.isActive {
                archiveSearch
            }

            // Inline iCloud banner only when backup needs attention or is
            // restoring. Healthy / pending-upload / intentionally-off states
            // stay quiet in the navigation bar so the screen isn't cluttered.
            if !archiveFilter.isActive {
                iCloudBannerSection
            }

            // Periodic manual archive export reminder — above Trends when due,
            // hidden while a live match is active, while a restore prompt is
            // open, or on the dismissal that requested a review
            // (ARCHIVE_EXPORT_REMINDER_PLAN.md §2.1, §5.4).
            exportReminderSection(hasLiveMatch: hasLiveMatch)

            // Combined headerless overview card: Trends + Opponents.
            // Trends reads store.history directly, not pastRecords,
            // since watch-mirror rows may carry no stats (§6.1 of
            // docs/features/PERFORMANCE_TRENDS_PLAN.md).
            if !archiveFilter.isActive {
                Section {
                    TrendsSection(records: store.history)
                    OpponentsSection(records: store.history, forgotten: store.forgottenPlayers)
                }
            }

            // Live Match section
            liveMatchSection(activeID: activeID)

            // Matches — the phone archive plus matches still on the watch but
            // removed from the phone (rendered from the watch mirror, badged
            // "On Apple Watch only"). Mirror rows are hidden when no watch is
            // paired. In-progress matches appear first in their own section,
            // matching the Watch history layout.
            if results.isEmpty && archiveFilter.isActive {
                ContentUnavailableView("No matching matches", systemImage: "magnifyingglass",
                                       description: Text("Try another player or filter."))
            }
            if !inProgressResults.isEmpty {
                Section {
                    ForEach(inProgressResults) { record in
                        pastMatchRow(record, archiveIDs: archiveIDs)
                    }
                } header: {
                    Text("In Progress · \(inProgressResults.count)")
                }
            }
            if !completedResults.isEmpty {
                Section {
                    ForEach(completedResults) { record in
                        pastMatchRow(record, archiveIDs: archiveIDs)
                    }
                } header: {
                    Text("Completed · \(completedResults.count)")
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(12)
        .contentMargins(.top, 8, for: .scrollContent)
        .scrollDismissesKeyboard(.immediately)
        .modifier(PullToRevealSearchModifier(isRevealed: $showArchiveSearch, isDragging: $isListDragging))
        .accessibilityAction(named: "Search matches") {
            withAnimation(.snappy) { showArchiveSearch = true }
        }
        .onChange(of: syncService.isPaired) { _, paired in
            if !paired { archiveFilter.onWatch = nil }
        }
        .refreshable {
            if #unavailable(iOS 18.0) {
                withAnimation(.snappy) { showArchiveSearch = true }
            }
            syncService.requestFullHistorySync()
        }
        .onPreferenceChange(MatchRowFramePreferenceKey.self) { frames in
            matchRowFrameCache.replace(with: frames)
        }
        // Keep the presenter mounted before, during and after a request. Both
        // measurements use global coordinates: an overlay added outside the
        // List's named coordinate-space modifier cannot resolve that space.
        .overlay {
            GeometryReader { geometry in
                let overlayFrame = geometry.frame(in: .global)
                let sourceY = deleteSourceFrame.map {
                    min(max($0.midY - overlayFrame.minY, 0), geometry.size.height)
                } ?? geometry.size.height / 2

                Color.clear
                    .allowsHitTesting(false)
                    .frame(width: 1, height: 1)
                    .popover(
                        item: $pendingDelete,
                        attachmentAnchor: .rect(.bounds),
                        arrowEdge: nil
                    ) { pending in
                        permanentDeletePopover(for: pending)
                    }
                    // Attach to the one-point view BEFORE positioning it:
                    // position's wrapper fills the overlay and has different bounds.
                    // Ignore the row's temporary horizontal swipe translation.
                    .position(x: geometry.size.width / 2, y: sourceY)
            }
        }
    }

    /// The screen's content and its toolbar, split out from `body`'s presentation
    /// chain (four sheets, a cover and an alert; `archiveList` owns the permanent-
    /// delete presenter). Swift type-checks a modifier chain as one expression, and
    /// this one had grown past the compiler's budget.
    @ViewBuilder
    private var screenContent: some View {
        Group {
            if hasNoRows {
                ScrollView {
                    emptyStateView
                        .padding(.top, 60)
                }
                .refreshable {
                    syncService.requestFullHistorySync()
                }
            } else {
                archiveList
            }
        }
        .navigationTitle("Matches")
        .navigationBarTitleDisplayMode(.inline)
        .tint(theme.colors.me)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    showManualEntry = true
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .accessibilityLabel("Manual match entry")
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                iCloudToolbarButton
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gear")
                }
                .accessibilityLabel("Settings")
            }
        }
        .archiveExportFlow(
            isPresented: $showArchiveExport,
            store: store,
            notesStore: notesStore,
            reminderCoordinator: reminderCoordinator
        ) { outcome in
            switch outcome {
            case .exported:
                archiveExportStatus = ArchiveTransferStatus(
                    message: "Archive exported",
                    isSuccess: true
                )
            case .failed(let message):
                archiveExportStatus = ArchiveTransferStatus(
                    message: "Export failed: \(message)",
                    isSuccess: false
                )
            case .cancelled:
                break
            }
        }
    }

    var body: some View {
        NavigationStack {
            screenContent
            .sheet(item: $selected, onDismiss: requestReviewIfEarned) { record in
                NavigationStack {
                    MatchDetailView(record: record)
                        .environmentObject(syncService)
                        .environmentObject(store)
                }
            }
            .fullScreenCover(isPresented: $scoreboard.isPresented) {
                LiveScoreboardView { scoreboard.isPresented = false }
                    .environmentObject(store)
                    .environmentObject(syncService)
            }
            .sheet(isPresented: $showSettings) {
                NavigationStack {
                    SettingsView()
                        .environmentObject(syncService)
                }
            }
            .sheet(isPresented: $showManualEntry) {
                ManualMatchEntryView()
                    .environmentObject(store)
                    .environmentObject(syncService)
            }
            .sheet(isPresented: $showArchiveDiagnostics) {
                NavigationStack {
                    ArchiveDiagnosticsView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { showArchiveDiagnostics = false }
                            }
                        }
                }
            }
            .sheet(isPresented: $showICloudGuide) {
                iCloudGuideSheet
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
            }
            .alert(
                "iCloud Backup Found",
                isPresented: $showRestorePrompt,
                presenting: store.pendingRestorePreview
            ) { preview in
                Button("Restore") { store.confirmRestore() }
                Button("Not Now", role: .cancel) { store.declineRestore() }
            } message: { preview in
                let dateStr: String = {
                    guard let date = preview.newestMatchDate else { return "" }
                    return ", latest \(Self.dateFormatter.string(from: date))"
                }()
                Text("Found a backup with \(preview.recordCount) match\(preview.recordCount == 1 ? "" : "es")\(dateStr). Restore it to this iPhone?")
            }
            .onChange(of: selected?.id) { _, id in
                if let id {
                    archiveExportStatus = nil
                    reviewPrompt.reportOpened(matchID: id, isActive: scenePhase == .active)
                }
            }
            .onChange(of: showSettings) { _, presented in
                if presented {
                    archiveExportStatus = nil
                } else {
                    deferExportReminderUntilNextAppear = false
                }
            }
            .onChange(of: scenePhase) { oldPhase, phase in
                reviewPrompt.scenePhaseChanged(isActive: phase == .active)
                if phase == .active && oldPhase == .background {
                    deferExportReminderUntilNextAppear = false
                }
            }
            .onAppear {
                deferExportReminderUntilNextAppear = false
            }
            .onChange(of: store.pendingRestorePreview) { _, preview in
                if preview != nil { showRestorePrompt = true }
            }
        }
    }

    // MARK: - Empty states

    @ViewBuilder
    private var emptyStateView: some View {
        if syncService.isActivating {
            VStack(spacing: 12) {
                ProgressView()
                Text("Connecting to Apple Watch…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } else if !syncService.isPaired {
            VStack(spacing: 16) {
                ContentUnavailableView(
                    syncService.isActivationUnavailable
                        ? "Apple Watch Unavailable"
                        : "No Apple Watch Paired",
                    systemImage: "applewatch.slash",
                    description: Text(
                        syncService.isActivationUnavailable
                            ? "Watch connectivity couldn't be started. You can still create, review, and export matches on this iPhone."
                            : "Pair an Apple Watch with DeuceMate installed to sync your match history here."
                    )
                )
                Button {
                    showManualEntry = true
                } label: {
                    Label("Enter a match manually", systemImage: "square.and.pencil")
                }
                .buttonStyle(.bordered)
            }
        } else {
            VStack(spacing: 16) {
                ContentUnavailableView(
                    "No Matches Yet",
                    systemImage: "figure.tennis",
                    description: Text("Open DeuceMate on your Apple Watch — your match history will sync automatically.")
                )
                Button {
                    showManualEntry = true
                } label: {
                    Label("Enter a match manually", systemImage: "square.and.pencil")
                }
                .buttonStyle(.bordered)
                if showsInlineICloudBanner(store.iCloudBackupStatus) {
                    iCloudStatusLabel
                        .font(.footnote)
                }
            }
        }
    }

    // MARK: - iCloud status

    /// Inline iCloud backup status: a Label when backed up, a tappable Button
    /// when off or unavailable (opening the iCloud guide) or paused for a
    /// damaged archive copy (opening Archive Diagnostics). Font and padding are left to
    /// the call site so this can appear in section headers, footers and empty states.
    @ViewBuilder
    private var iCloudStatusLabel: some View {
        let status = store.iCloudBackupStatus
        switch status {
        case .backedUp, .restoring, .pendingUpload:
            Label(status.text, systemImage: status.systemImage)
                .foregroundStyle(.secondary)
        case .pausedDamagedArchive:
            Button { showArchiveDiagnostics = true } label: {
                HStack(spacing: 4) {
                    Label(status.text, systemImage: status.systemImage)
                    Image(systemName: "chevron.right").font(.caption2)
                }
                .foregroundStyle(.orange)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Archive Diagnostics")
        case .pendingRestore:
            Button { showRestorePrompt = true } label: {
                HStack(spacing: 4) {
                    Label(status.text, systemImage: status.systemImage)
                    Image(systemName: "chevron.right").font(.caption2)
                }
                .foregroundStyle(.blue)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows iCloud restore options")
        case .notBackedUp, .unavailable:
            Button { showICloudGuide = true } label: {
                HStack(spacing: 4) {
                    Label(status.text, systemImage: status.systemImage)
                    Image(systemName: "chevron.right").font(.caption2)
                }
                .foregroundStyle(status == .unavailable ? .orange : .secondary)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows steps to enable iCloud Drive")
        }
    }

    // MARK: - iCloud guide sheet

    @ViewBuilder
    private var iCloudGuideSheet: some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.icloud.fill")
                .font(.system(size: 48))
                .foregroundStyle(.orange)

            Text("iCloud Drive Unavailable")
                .font(.headline)

            Text("Your matches are stored on this iPhone only. To keep DeuceMate's app-managed archive in iCloud Drive, follow these steps:")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 12) {
                iCloudStep(number: "1.circle.fill", text: "Tap **Open Settings** below")
                iCloudStep(number: "2.circle.fill", text: "Return to the main Settings screen, then tap your **Apple Account**")
                iCloudStep(number: "3.circle.fill", text: "Tap **iCloud** → **Drive**, then turn on **Sync this iPhone**")
                iCloudStep(number: "4.circle.fill", text: "Under **Saved to iCloud**, tap **See All** and turn on **DeuceMate**")
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            Text("Automatic restores keep matches, scores, and non-health stats, but not recorded heart rate, steps, distance, or calories. To move those fitness metrics to a new iPhone, use Settings → Backup & Transfer → Export before switching, then Import on the new phone.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)

            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } label: {
                Text("Open Settings")
                    .bold()
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding()
    }

    private func iCloudStep(number: String, text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: number)
                .foregroundStyle(.blue)
            Text(text)
        }
        .font(.callout)
    }

    // MARK: - Row actions

    private var hasNoRows: Bool {
        Self.showsEmptyArchive(hasHistory: !store.history.isEmpty,
                               hasLiveMatch: syncService.liveState?.record != nil,
                               hasWatchRows: syncService.isPaired && !syncService.watchMirror.isEmpty)
    }

    static func showsEmptyArchive(hasHistory: Bool, hasLiveMatch: Bool, hasWatchRows: Bool) -> Bool {
        !hasHistory && !hasLiveMatch && !hasWatchRows
    }

    /// A tappable past-match row with storage-aware swipe and context actions.
    /// `archiveIDs` is built once per render by the caller so membership is O(1).
    @ViewBuilder
    private func pastMatchRow(_ record: MatchRecord, archiveIDs: Set<UUID>) -> some View {
        let onWatch = syncService.isPaired && syncService.onWatchIDs.contains(record.id)
        let location = rowLocation(for: record, inHistory: archiveIDs.contains(record.id))
        Button {
            selected = record
        } label: {
            rowView(for: record, location: location)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("match-row-\(record.id.uuidString)")
        .background {
            GeometryReader { geometry in
                Color.clear.preference(
                    key: MatchRowFramePreferenceKey.self,
                    value: [
                        record.id: geometry.frame(in: .global)
                    ]
                )
            }
        }
        // Full-swipe is reserved for the safe, recoverable "Remove from Watch" (only
        // offered on `.both`, where it is the first-declared action). Permanent
        // deletion is never a full-swipe outcome: it always takes a deliberate tap
        // plus the confirmation dialog.
        .swipeActions(edge: .trailing, allowsFullSwipe: location == .both) {
            rowDeleteSwipe(for: record, location: location, onWatch: onWatch)
        }
        .contextMenu {
            rowContextActions(for: record, location: location, onWatch: onWatch)
        }
    }

    /// App-owned confirmation content shared by swipe and context-menu deletion.
    /// Compact iPhone layouts retain popover presentation so the arrow continues
    /// to identify the match row rather than adapting into an unrelated sheet.
    @ViewBuilder
    private func permanentDeletePopover(for pending: PendingDelete) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Delete permanently?", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.red)

            Group {
                if pending.onWatch || syncService.transferStatus[pending.record.id] != nil {
                    Text("This deletes the match from iPhone and Apple Watch for good — this can't be undone.")
                } else {
                    Text("This deletes the match from iPhone for good — this can't be undone.")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Divider()

            Button(role: .destructive) {
                performPermanentDelete(pending)
            } label: {
                Text("Delete Permanently")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)

            Button(role: .cancel) {
                pendingDelete = nil
            } label: {
                Text("Cancel")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .frame(width: 320)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("permanent-delete-popover")
        .presentationCompactAdaptation(.popover)
    }

    /// Resolves a row's storage location from the phone archive and the watch
    /// manifest (consulted only when paired). `.watchOnly` means the match is on the
    /// watch but not yet in the iPhone archive — the at-risk-while-freeing-space case.
    private func rowLocation(for record: MatchRecord, inHistory: Bool) -> MatchStorageLocation {
        MatchStorageResolver.location(
            matchID: record.id,
            onPhone: inHistory,
            watchIDs: syncService.isPaired ? syncService.onWatchIDs : []
        )
    }

    @ViewBuilder
    private func rowDeleteSwipe(for record: MatchRecord, location: MatchStorageLocation, onWatch: Bool) -> some View {
        switch location {
        case .both:
            // Declared first, so it sits outermost on the trailing edge and is the
            // action a full swipe triggers — keeping that gesture on the recoverable
            // free-up-space one: the iPhone keeps its archive copy and only the watch
            // copy is dropped, and "Sync to Watch" can push it back later.
            removeFromWatchButton(record)
                .tint(.orange)
            deleteSwipeButton(record, onWatch: onWatch)
        case .phoneOnly, .watchOnly:
            // Nothing to free up on the watch, so permanent deletion is the only
            // action left. Full-swipe is off for these rows (see `pastMatchRow`).
            deleteSwipeButton(record, onWatch: onWatch)
        }
    }

    @ViewBuilder
    private func rowContextActions(for record: MatchRecord, location: MatchStorageLocation, onWatch: Bool) -> some View {
        switch location {
        case .both:
            removeFromWatchButton(record)
            deletePermanentlyButton(record, onWatch: onWatch)
        case .phoneOnly:
            if syncService.isPaired {
                Button {
                    syncService.sendMatchToWatch(record)
                } label: {
                    Label(syncService.transferStatus[record.id]?.canRetry == true ? "Retry Sync to Watch" : "Sync to Watch",
                          systemImage: "applewatch")
                }
                .disabled(syncService.transferStatus[record.id]?.canRetry == false)
            }
            deletePermanentlyButton(record, onWatch: onWatch)
        case .watchOnly:
            Button {
                store.syncToPhone(record)
            } label: {
                Label("Sync to iPhone", systemImage: "iphone")
            }
            deletePermanentlyButton(record, onWatch: onWatch)
        }
    }

    /// "Remove from Watch" — frees watch space while the iPhone keeps its archive
    /// copy. Reversible via "Sync to Watch". Shared by the swipe and context menu.
    @ViewBuilder
    private func removeFromWatchButton(_ record: MatchRecord) -> some View {
        Button {
            syncService.sendDeleteMatchOnWatch(record.id)
        } label: {
            Label("Remove from Watch", systemImage: "applewatch.slash")
        }
    }

    /// Swipe-action flavour of permanent deletion. Titled just "Delete" because a
    /// swipe button has no room for the full phrase; the dialog it opens carries the
    /// "permanently" warning. The context menu, which has the room, uses
    /// `deletePermanentlyButton`.
    @ViewBuilder
    private func deleteSwipeButton(_ record: MatchRecord, onWatch: Bool) -> some View {
        // A destructive swipe role optimistically removes the cell as soon as
        // it is tapped. This action only asks for confirmation; the red tint is
        // intentional, but the destructive role belongs to the final confirmation.
        Button {
            requestPermanentDelete(record, onWatch: onWatch)
        } label: {
            Label("Delete", systemImage: "trash")
        }
        .tint(.red)
    }

    @ViewBuilder
    private func deletePermanentlyButton(_ record: MatchRecord, onWatch: Bool) -> some View {
        Button(role: .destructive) {
            requestPermanentDelete(record, onWatch: onWatch)
        } label: {
            Label("Delete Permanently", systemImage: "trash")
        }
    }

    /// Stages the permanent-delete confirmation on the next runloop so the swipe or
    /// context-menu action can begin dismissing first. The presenter is owned by the
    /// stable List and uses the row frame captured above, so it does not need to wait
    /// for UIKit to finish replacing the swiped cell.
    private func requestPermanentDelete(_ record: MatchRecord, onWatch: Bool) {
        // Capture before UIKit closes and replaces the swipe/context-menu cell.
        deleteSourceFrame = matchRowFrameCache.frame(for: record.id)
        DispatchQueue.main.async {
            pendingDelete = PendingDelete(
                record: record,
                onWatch: onWatch
            )
        }
    }

    /// Permanent deletion: drop the phone's retained copy and, when the match is
    /// also on the watch, issue the watch-side delete so it can't re-sync back.
    private func performPermanentDelete(_ pending: PendingDelete) {
        store.deletePermanently(id: pending.record.id)
        // Permanent deletion also removes the match's private note (§4.1). If
        // the notes file is unreadable it is left untouched rather than
        // rewritten; the orphaned entry is harmless and never displayed.
        try? MatchNotesStore.shared.removeNotes(for: [pending.record.id])
        if pending.onWatch || syncService.transferStatus[pending.record.id] != nil {
            syncService.sendDeleteMatchOnWatch(pending.record.id)
        }
        pendingDelete = nil
    }

    // MARK: - Archive export reminder

    @ViewBuilder
    private func exportReminderSection(hasLiveMatch: Bool) -> some View {
        if let status = archiveExportStatus {
            Section {
                Text(status.message)
                    .font(.footnote)
                    .foregroundStyle(status.isSuccess ? .green : .red)
                    .accessibilityIdentifier("archive-export-status")
            }
        }
        if case let .due(count, missing) = currentExportReminder(hasLiveMatch: hasLiveMatch) {
            ArchiveExportReminderCard(
                count: count,
                missing: missing,
                onExport: {
                    archiveExportStatus = nil
                    showArchiveExport = true
                },
                onLater: {
                    archiveExportStatus = nil
                    reminderCoordinator.snooze()
                },
                onDisable: {
                    archiveExportStatus = nil
                    reminderCoordinator.disable()
                }
            )
        }
    }

    private func currentExportReminder(hasLiveMatch: Bool) -> ArchiveExportReminderPolicy.Reminder {
        guard !ScreenshotMode.isActive,
              !hasLiveMatch,
              !deferExportReminderUntilNextAppear,
              !showRestorePrompt,
              store.pendingRestorePreview == nil,
              !store.isRestoringFromICloud,
              !store.isCanonicalArchiveUnreadable
        else {
            return .hidden
        }
        let icloudStatus = store.iCloudBackupStatus
        let matchIDsWithNotes = Set(notesStore.notes.values.filter { !$0.isCleared }.map(\.matchID))
        return reminderCoordinator.reminder(
            for: store.history,
            matchIDsWithNotes: matchIDsWithNotes,
            archiveOpenedNormally: true,
            icloudStatus: icloudStatus
        )
    }

    // MARK: - Review prompt

    /// Runs when a match report closes, the moment the player has just finished
    /// reading their stats. `requestReview` may show nothing; that's Apple's call.
    private func requestReviewIfEarned() {
        let closedAt = Date()
        Task { @MainActor in
            // Let the list settle, and let a save made on the way out (End at
            // Current Score) reach `store.history`.
            try? await Task.sleep(for: .seconds(1))
            guard selected == nil, pendingDelete == nil, scenePhase == .active,
                  !showSettings, !scoreboard.isPresented, !showManualEntry,
                  !showICloudGuide, !showICloudStatusPopover, !showRestorePrompt,
                  !showArchiveExport, !showArchiveDiagnostics,
                  reviewPrompt.shouldRequestReviewOnClose(history: store.history, now: closedAt)
            else {
                deferExportReminderUntilNextAppear = false
                return
            }
            // §5.4: wait until the next time the Matches screen appears before
            // showing the export reminder card on a dismissal that asks for a review.
            deferExportReminderUntilNextAppear = true
            reviewPrompt.recordRequest()
            requestReview()
        }
    }

    // MARK: - Row

    @ViewBuilder
    private func rowView(for record: MatchRecord, location: MatchStorageLocation) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center) {
                // Date only: the section already says whether the match is
                // finished or in progress, so "Finished" / "Last activity"
                // would repeat it.
                Text(Self.rowDateText(MatchChronology.date(record)))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                HStack(spacing: 6) {
                    statusBadge(for: record)
                    storageBadge(for: record, location: location)
                }
            }

            HStack(alignment: .firstTextBaseline) {
                if let score = record.isInProgress ? inProgressScoreString(for: record) : scoreString(for: record) {
                    Text(styledScore(score, superSize: 11))
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(.primary)
                }
                Spacer(minLength: 8)
                resultPill(for: record)
            }

            // Players, competition, format and type on one line.
            MatchTagsCaption(tags: record.tags, matchType: record.matchType, detail: formatLabel(for: record))
            if let status = syncService.transferStatus[record.id], syncService.isPaired {
                Label(status.message, systemImage: status.canRetry ? "exclamationmark.circle" : "applewatch")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }

    /// Won / Lost / Draw, on the score line. Nothing while in progress.
    @ViewBuilder
    private func resultPill(for record: MatchRecord) -> some View {
        if !record.isInProgress && record.iWon == nil {
            pill("Draw", tint: theme.colors.server)
        } else if let won = didWin(record) {
            pill(won ? "Won" : "Lost", tint: won ? theme.colors.me : theme.colors.opponent)
        }
    }

    private func pill(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(tint.opacity(0.15)))
    }

    /// "19 Dec 2026 · 20:34" in the user's locale and clock.
    static func rowDateText(_ date: Date) -> String {
        "\(date.formatted(date: .abbreviated, time: .omitted)) · \(date.formatted(date: .omitted, time: .shortened))"
    }

    @ViewBuilder
    private func statusBadge(for record: MatchRecord) -> some View {
        if record.isInProgress && record.id == syncService.activeMatchID {
            Label("Live", systemImage: "arrow.triangle.2.circlepath")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(theme.colors.server)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(theme.colors.server.opacity(0.15)))
        } else if record.isInProgress {
            // The section title already says "In Progress"; the bare glyph is enough.
            Image(systemName: "pause.circle")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .accessibilityLabel("In progress")
        } else if hasPointStats(record) {
            // Most matches have point stats, so only the exception is badged.
            EmptyView()
        } else {
            Label("Score only", systemImage: "list.number")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color(.secondarySystemFill)))
        }
    }

    /// Small badge reflecting the row's state. The cross-device badges (both /
    /// iPhone-only / watch-only) show only when a watch is paired — without one,
    /// every match is simply on the phone and the badge would be noise. The
    /// "Removed from iPhone" badge shows regardless: it's a phone-local signal that
    /// the match was retired from the active list but kept.
    @ViewBuilder
    private func storageBadge(for record: MatchRecord, location: MatchStorageLocation) -> some View {
        switch location {
        case .both:
            HStack(spacing: 2) {
                Image(systemName: "applewatch")
                Image(systemName: "iphone")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Stored on Apple Watch and iPhone")
        case .phoneOnly:
            if syncService.isPaired {
                Image(systemName: "iphone")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Stored on iPhone only")
            }
        case .watchOnly:
            // On the watch but not yet in the iPhone archive — at risk if the user
            // frees watch space before syncing it down. Flag it as not-backed-up so
            // "Sync to iPhone" is the obvious next step. (The watch-side free-space
            // delete can't itself confirm the phone has a copy — this is the surface
            // that warns the user before that happens.)
            badgeCapsule(tint: .orange) {
                HStack(spacing: 2) {
                    Image(systemName: "applewatch")
                    Image(systemName: "exclamationmark.icloud")
                }
                .accessibilityLabel("On Apple Watch only — not yet backed up to iPhone")
            }
        }
    }

    /// Shared chrome for the storage badge — small glyph in a capsule. `tint`
    /// defaults to secondary; the watch-only "not backed up" badge passes `.orange`.
    @ViewBuilder
    private func badgeCapsule<Content: View>(
        tint: Color = .secondary,
        @ViewBuilder _ content: () -> Content
    ) -> some View {
        content()
            .font(.caption2)
            .foregroundStyle(tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color(.secondarySystemFill)))
    }

    // MARK: - Helpers

    /// Shown in the iCloud status popover: where the history lives and the
    /// Watch's rolling limits.
    private var archiveDetailsText: String {
        "Your full history stays on this iPhone. Apple Watch keeps up to \(WatchHistory.completedCap) completed and \(WatchHistory.inProgressCap) in progress."
    }

    /// States that need the user's attention (or are actively restoring) and
    /// therefore surface as a compact inline banner at the top of the list.
    private func showsInlineICloudBanner(_ status: ICloudBackupCopy) -> Bool {
        switch status {
        case .pausedDamagedArchive, .unavailable, .pendingRestore, .restoring:
            return true
        case .backedUp, .pendingUpload, .notBackedUp:
            return false
        }
    }

    /// Compact inline top banner shown only when iCloud backup is paused,
    /// unavailable, waiting for restore, or actively restoring. Keeps critical
    /// states visible without scrolling while taking zero space when healthy.
    @ViewBuilder
    private var iCloudBannerSection: some View {
        let status = store.iCloudBackupStatus
        if showsInlineICloudBanner(status) {
            Section {
                switch status {
                case .pausedDamagedArchive:
                    Button { showArchiveDiagnostics = true } label: {
                        HStack(spacing: 6) {
                            Label(status.text, systemImage: status.systemImage)
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.orange)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.orange)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("icloud-status-banner")
                    .accessibilityHint("Opens Archive Diagnostics")
                case .unavailable:
                    Button { showICloudGuide = true } label: {
                        HStack(spacing: 6) {
                            Label(status.text, systemImage: status.systemImage)
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.orange)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.orange)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("icloud-status-banner")
                    .accessibilityHint("Shows steps to enable iCloud Drive")
                case .pendingRestore:
                    Button { showRestorePrompt = true } label: {
                        HStack(spacing: 6) {
                            Label(status.text, systemImage: status.systemImage)
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.blue)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.blue)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("icloud-status-banner")
                    .accessibilityHint("Shows iCloud restore options")
                case .restoring:
                    Label(status.text, systemImage: status.systemImage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("icloud-status-banner")
                case .backedUp, .pendingUpload, .notBackedUp:
                    EmptyView()
                }
            }
        }
    }

    /// Quiet cloud icon in the trailing navigation bar beside Settings.
    /// Paused-backup and pending-restore states go straight to their fix;
    /// every other state opens a lightweight popover with status, Watch
    /// storage limits, and a shortcut to Archive Diagnostics (and the iCloud
    /// Drive guide when off/unavailable).
    @ViewBuilder
    private var iCloudToolbarButton: some View {
        let status = store.iCloudBackupStatus
        Button {
            switch status {
            case .pausedDamagedArchive:
                showArchiveDiagnostics = true
            case .pendingRestore:
                showRestorePrompt = true
            case .pendingUpload:
                store.refreshICloudUploadStatus()
                showICloudStatusPopover = true
            case .backedUp, .restoring, .notBackedUp, .unavailable:
                showICloudStatusPopover = true
            }
        } label: {
            if let tint = iCloudTint(status) {
                Image(systemName: status.systemImage)
                    .foregroundStyle(tint)
            } else {
                Image(systemName: status.systemImage)
            }
        }
        .accessibilityLabel(status.text)
        .accessibilityIdentifier("icloud-status-button")
        .popover(isPresented: $showICloudStatusPopover, arrowEdge: .top) {
            iCloudStatusPopover
        }
    }

    @ViewBuilder
    private var iCloudStatusPopover: some View {
        let status = store.iCloudBackupStatus
        VStack(alignment: .leading, spacing: 10) {
            Label(status.text, systemImage: status.systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(status == .unavailable ? AnyShapeStyle(.orange) : AnyShapeStyle(.primary))

            Text(archiveDetailsText)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            if status == .notBackedUp || status == .unavailable {
                Button {
                    pendingICloudAction = .guide
                    showICloudStatusPopover = false
                } label: {
                    Label("Turn On iCloud Drive…", systemImage: "icloud")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .font(.subheadline)
                .foregroundStyle(.blue)
                .accessibilityIdentifier("icloud-popover-guide")
            }

            Button {
                pendingICloudAction = .diagnostics
                showICloudStatusPopover = false
            } label: {
                Label("Archive Diagnostics…", systemImage: "doc.text.magnifyingglass")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .font(.subheadline)
            .foregroundStyle(.primary)
            .accessibilityIdentifier("icloud-popover-diagnostics")
        }
        .padding()
        .frame(width: 280)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("icloud-status-popover")
        .presentationCompactAdaptation(.popover)
        .onDisappear {
            guard let action = pendingICloudAction else { return }
            pendingICloudAction = nil
            DispatchQueue.main.async {
                switch action {
                case .guide: showICloudGuide = true
                case .diagnostics: showArchiveDiagnostics = true
                }
            }
        }
    }

    private func iCloudTint(_ status: ICloudBackupCopy) -> Color? {
        switch status {
        case .backedUp: return nil
        case .unavailable, .pausedDamagedArchive: return .orange
        case .pendingRestore: return .blue
        case .notBackedUp, .pendingUpload, .restoring: return .secondary
        }
    }

    @ViewBuilder
    private func liveMatchSection(activeID: UUID?) -> some View {
        let storedLive = store.history.first(where: { $0.id == activeID })
        let compactLive = syncService.liveState?.record
        if let displayRecord = liveSectionDisplayRecord(stored: storedLive, live: compactLive) {
            Section {
                Button {
                    if let storedLive {
                        selected = storedLive
                    } else {
                        scoreboard.isPresented = true
                    }
                } label: {
                    let location = storedLive != nil
                        ? rowLocation(for: displayRecord, inHistory: true)
                        : .watchOnly
                    rowView(for: displayRecord, location: location)
                }
                .buttonStyle(.plain)
                Button {
                    scoreboard.isPresented = true
                } label: {
                    Label("Live Scoreboard", systemImage: "tv.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(theme.colors.server)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 2)
                }
                .buttonStyle(.plain)
            } header: {
                Text("Live Match")
            }
        }
    }

    /// Overlay the compact live snapshot's score onto the stored archive record
    /// for display so `PastMatchesView` shows synced scores immediately (e.g.
    /// from `applicationContext` while the Watch screen is dim) without
    /// mutating or stripping `store.history`'s stats or tags.
    private func liveSectionDisplayRecord(stored: MatchRecord?, live: MatchRecord?) -> MatchRecord? {
        if var stored {
            if let live, live.id == stored.id, stored.isInProgress, live.checkpointRevision >= stored.checkpointRevision {
                stored.setScores = live.setScores
                stored.currentPointsMe = live.currentPointsMe
                stored.currentPointsOpponent = live.currentPointsOpponent
                stored.currentServer = live.currentServer
                stored.isOnSecondServe = live.isOnSecondServe
                stored.recentPoints = live.recentPoints
            }
            return stored
        }
        return live
    }

    private func hasPointStats(_ record: MatchRecord) -> Bool { !record.stats.isEmpty }

    private func formatLabel(for record: MatchRecord) -> String {
        var parts: [String] = []
        switch record.matchFormat {
        case .standard:               parts.append("Best of 3")
        case .bestOf3FullFinalSet:    parts.append("Best of 3 (Full Final Set)")
        case .superTiebreak:          parts.append("Super Tiebreak")
        case .perpetualSuperTiebreak: parts.append("Perpetual Tiebreak")
        case .quick4Games:            parts.append("Quick 4 Games")
        case .shortSets:              parts.append("Short Sets")
        case .fast4:                  parts.append("FAST4")
        case .perpetualPoints:        parts.append("Perpetual Points")
        }
        parts.append(record.matchType == .doubles ? "Doubles" : "Singles")
        return parts.joined(separator: " · ")
    }

    /// Score string for in-progress matches: completed set scores + current set
    /// games + current game score (e.g. "6–4  2–1  (30–0)").
    private func inProgressScoreString(for record: MatchRecord) -> String? {
        guard !record.setScores.isEmpty else { return nil }
        var parts = record.setScores.enumerated().map { index, set in
            SetScoreLabel.string(
                for: set,
                setIndex: index,
                matchFormat: record.matchFormat
            )
        }

        if record.matchFormat.config.playRegularSets,
           record.setScores.last?.isTieBreak == false,
           let game = MatchRecord.gameScoreString(
               mePoints: record.currentPointsMe,
               oppPoints: record.currentPointsOpponent
           ) {
            parts.append("(\(game))")
        }

        return parts.joined(separator: "  ")
    }


    private func scoreString(for record: MatchRecord) -> String? {
        guard !record.isInProgress else { return nil }
        guard !record.setScores.isEmpty else { return nil }
        let parts = record.setScores.enumerated().map { index, set in
            SetScoreLabel.string(
                for: set,
                setIndex: index,
                matchFormat: record.matchFormat
            )
        }

        if record.matchFormat == .perpetualSuperTiebreak, parts.count > 4 {
            return parts.prefix(3).joined(separator: "  ") + "  …(\(parts.count))"
        }
        return parts.joined(separator: "  ")
    }

    private func didWin(_ record: MatchRecord) -> Bool? {
        guard !record.isInProgress else { return nil }
        return record.iWon  // nil = draw
    }
}
