import SwiftUI
import YTMKit

/// The recent searches, hanging under Home's search field while it's empty: what was opened, with its cover, and the
/// words searched for. Each can go, or all of them.
struct RecentSearchesList: View {
    static let width: CGFloat = 560

    let searches: RecentSearches
    /// The one the arrow keys have reached.
    let picked: Int?
    let choose: (RecentSearch) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Recent searches").foregroundStyle(.secondary).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Clear All") { withMotion(.snappy(duration: 0.2)) { searches.removeAll() } }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .pointingHand()
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.top, 5)
            .padding(.bottom, 7)
            ForEach(Array(searches.all.enumerated()), id: \.element) { index, search in
                RecentSearchRow(search: search, isPicked: index == picked, choose: { choose(search) }, remove: {
                    withMotion(.snappy(duration: 0.2)) { searches.remove(search) }
                })
            }
        }
        .padding(8)
        .background(.regularMaterial, in: .rect(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(.separator, lineWidth: 0.5) }
        .shadow(color: .black.opacity(0.24), radius: 20, y: 12)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Recent searches")
    }
}

private struct RecentSearchRow: View {
    let search: RecentSearch
    let isPicked: Bool
    let choose: () -> Void
    let remove: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 0) {
            Button(action: choose) {
                HStack(spacing: 11) {
                    picture.frame(width: 34, height: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: search.name).fontWeight(.medium)
                        if let kind { Text(verbatim: kind).font(.callout).foregroundStyle(.secondary) }
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 10)
                .frame(height: 46)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isPicked ? .isSelected : [])
            Button("Remove \(search.name)", systemImage: "xmark", action: remove)
                .labelStyle(.iconOnly)
                .font(.system(size: 10, weight: .semibold))
                .buttonStyle(GlyphButtonStyle(size: 26))
                .foregroundStyle(hovering || isPicked ? .secondary : .tertiary)
                .help("Remove")
                .padding(.trailing, 8)
        }
        .background(isPicked || hovering ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.clear),
                    in: .rect(cornerRadius: 10))
        .onHover { hovering = $0 }
    }

    @ViewBuilder private var picture: some View {
        switch search {
        case .words:
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
        case .item(let item):
            ArtworkView(url: item.thumbnails.url(atLeast: 80), size: .row)
                .frame(width: 34, height: 34)
                .clipShape(item.isArtist ? AnyShape(.circle) : AnyShape(.rect(cornerRadius: 5)))
        }
    }

    private var kind: String? {
        guard case .item(let item) = search else { return nil }
        return SearchSuggester.kind(of: item)
    }
}
