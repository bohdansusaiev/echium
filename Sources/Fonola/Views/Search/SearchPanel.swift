import SwiftUI
import YTMKit

/// The search field's ground, which grows into the list under it: one shape, so the two never part. Closed it's the
/// field's soft capsule. The recent searches and what's found for the words typed are the same rows.
struct SearchPanel: View {
    static let fieldHeight: CGFloat = 38
    /// From the panel's side to a row's cover or symbol, which take `picture`, and from there to its name. The field's
    /// magnifier, text and × stand on the same lines.
    static let inset: CGFloat = 18, picture: CGFloat = 34, gap: CGFloat = 11
    static let removeSize: CGFloat = 26, removeInset: CGFloat = 14
    /// What goes is gone before what comes is there: two names never show through each other.
    private static let change = AnyTransition.asymmetric(insertion: .opacity,
                                                         removal: .opacity.animation(.easeOut(duration: 0.07)))
    private static let top: CGFloat = 4, bottom: CGFloat = 8

    /// Empty while it's closed.
    let sections: [SearchMenu.Section]
    /// More may come: it gets no shorter until then, or it would dip and grow again at every letter.
    let isWaiting: Bool
    /// The words typed, bold in the names.
    let typed: String
    /// The row ↑ and ↓ have reached.
    let picked: String?
    /// No taller than this: a longer list scrolls.
    let maxHeight: CGFloat
    let choose: (SearchMenu.Row) -> Void
    let remove: (RecentSearch) -> Void
    let removeAll: () -> Void
    @State private var lastHeight: CGFloat = 0
    @AppStorage("liquidGlass") private var liquidGlass = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// A heading or a row, in one list: a row in another section than before moves there.
    private enum Line: Identifiable {
        case heading(String, clears: Bool), row(SearchMenu.Row)

        var id: String {
            switch self {
            case .heading(let title, _): "heading " + title
            case .row(let row): row.id
            }
        }

        var height: CGFloat { if case .heading = self { 30 } else { 44 } }
    }

    private var lines: [Line] {
        sections.flatMap { section in
            (section.title.map { [Line.heading($0, clears: section.isRecent)] } ?? []) + section.rows.map(Line.row)
        }
    }

    private var isOpen: Bool { !sections.isEmpty }

    var body: some View {
        let lines = lines
        let list = lines.reduce(Self.top + Self.bottom) { $0 + $1.height }
        let limit = max(maxHeight, Self.fieldHeight + 74)
        let height = isOpen ? min(max(Self.fieldHeight + list, isWaiting ? lastHeight : 0), limit) : Self.fieldHeight
        let shape = RoundedRectangle(cornerRadius: Self.fieldHeight / 2)
        VStack(spacing: 0) {
            Color.clear.frame(height: Self.fieldHeight)
            if isOpen {
                ScrollViewReader { scroll in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(lines) { line in
                                view(of: line).frame(height: line.height)
                                    .geometryGroup()   // its name and its picture glide as one
                                    .transition(Self.change)
                            }
                        }
                        .padding(EdgeInsets(top: Self.top, leading: 8, bottom: Self.bottom, trailing: 8))
                    }
                    .contentMargins(.all, EdgeInsets(), for: .scrollContent)   // the page's are for the page
                    .scrollIndicators(.never)
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDisabled(height >= Self.fieldHeight + list)
                    .onChange(of: picked) { if let picked { scroll.scrollTo(picked) } }
                }
                .transition(.opacity.animation(.easeOut(duration: 0.1)))
            }
        }
        .frame(height: height, alignment: .top)
        .background { ground(shape) }
        .clipShape(shape)
        .overlay { shape.strokeBorder(.separator, lineWidth: 0.5).opacity(isOpen ? 1 : 0) }
        .background {
            shape.fill(.black.opacity(0.01)).shadow(color: .black.opacity(0.28), radius: 20, y: 12)
                .opacity(isOpen ? 1 : 0)
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.34), value: lines.map(\.id))
        .animation(reduceMotion ? nil : .smooth(duration: 0.34), value: height)
        .onChange(of: height, initial: true) { lastHeight = height }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(isOpen ? Text("Search suggestions") : Text(verbatim: ""))
        .accessibilityHidden(!isOpen)
    }

    /// Frosted at once as it opens, and until it's nearly shut: the page's colors come through, its words don't.
    private func ground(_ shape: RoundedRectangle) -> some View {
        ZStack {
            shape.fill(.fill.tertiary).opacity(isOpen && liquidGlass ? 0 : 1)
            Group {
                if reduceTransparency {
                    shape.fill(.windowBackground)
                } else if liquidGlass {
                    // Material, not glass: covers behind it show as their colors alone, never as shapes under names.
                    shape.fill(.ultraThinMaterial).overlay { shape.fill(.windowBackground).opacity(0.5) }
                } else {
                    shape.fill(.regularMaterial).overlay { shape.fill(.windowBackground).opacity(0.8) }
                }
            }
            .opacity(isOpen ? 1 : 0)
            .animation(reduceMotion ? nil : isOpen ? .easeOut(duration: 0.05) : .easeOut(duration: 0.14).delay(0.16),
                       value: isOpen)
        }
    }

    @ViewBuilder private func view(of line: Line) -> some View {
        switch line {
        case .heading(let title, let clears):
            HStack {
                Text(title).accessibilityAddTraits(.isHeader)
                Spacer()
                if clears {
                    Button("Clear") { removeAll() }
                        .buttonStyle(.plain)
                        .pointingHand()
                        .accessibilityLabel("Clear Recent Searches")
                }
            }
            .font(.subheadline.weight(.semibold))   // as the sidebar's
            .foregroundStyle(.secondary)
            .padding(.top, 6)
            .padding(.horizontal, 10)
        case .row(let row):
            SearchPanelRow(row: row, typed: typed, isPicked: row.id == picked, choose: { choose(row) }, remove: remove)
        }
    }
}

private extension SearchMenu.Section {
    var isRecent: Bool { if case .recent? = rows.first { true } else { false } }
}
