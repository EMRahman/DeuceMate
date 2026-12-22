// MatchTagsCaption.swift — the "vs Alex · League · Best of 3 · Singles" caption
// shown under an archive row's score. Kept out of PastMatchesView (TECHNICAL_DEBT #13);
// the player/competition wording itself is Core's `MatchTags.displayLine`, shared
// with the watch. Never shows private notes.
import SwiftUI
import DeuceMateCore

struct MatchTagsCaption: View {
    let tags: MatchTags?
    let matchType: MatchType
    /// Format and type ("Best of 3 · Singles"), appended in a quieter style
    /// so a row needs one caption line instead of two.
    var detail: String? = nil

    private var line: String? { tags?.displayLine }

    var body: some View {
        if line != nil || detail != nil {
            // HStack, not Label: a Label in a List row gets the wide icon gutter.
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if line != nil {
                    Image(systemName: matchType == .doubles ? "person.2.fill" : "person.fill")
                        .imageScale(.small)
                }
                captionText
                    .lineLimit(2)
                    .truncationMode(.tail)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([line, detail].compactMap { $0 }.joined(separator: ", "))
            .accessibilityIdentifier(line != nil ? "match-tags-caption" : "match-format-caption")
        }
    }

    private var captionText: Text {
        switch (line, detail) {
        case let (line?, detail?):
            return Text(line) + Text(" · \(detail)").foregroundStyle(.tertiary)
        case let (line?, nil):
            return Text(line)
        case let (nil, detail?):
            return Text(detail).foregroundStyle(.tertiary)
        case (nil, nil):
            return Text("")
        }
    }
}
