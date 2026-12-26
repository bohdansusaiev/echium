import SwiftUI

/// "Find anything": the search field, a name typed in it, and the list that grows out of it.
struct TourSearch: View {
    @State private var typed = ""
    @State private var isOpen = false
    private static let words = "low roar"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                HStack(spacing: 1) {
                    Text(verbatim: typed)
                    Capsule().fill(.tint).frame(width: 1.5, height: 16)
                }
            }
            .font(.system(size: 13))
            .padding(.horizontal, 18)
            .frame(height: 40)
            VStack(alignment: .leading, spacing: 0) {
                heading("Best match")
                row(.lowRoar, "Low Roar", "Artist", isPicked: true)
                heading("YouTube Music")
                row(.lowRoar, "Don’t Be So Serious", "Song · Low Roar")
                row(.lowRoar, "Bones", "Song · Low Roar")
            }
            .padding(.horizontal, 8)
            .opacity(isOpen ? 1 : 0)
            .frame(height: isOpen ? 196 : 0, alignment: .top)
            .clipped()
        }
        .frame(width: 440, alignment: .leading)
        .clipShape(.rect(cornerRadius: 20))
        .modifier(TourGlass(radius: 20))
        .modifier(TourScript(steps: script) { (typed, isOpen) = (Self.words, true) })
    }

    private var script: [TourScript.Step] {
        [.init(0) { typed = ""; withAnimation(.smooth(duration: 0.4)) { isOpen = false } }, .init(0.6) {}]
            + (1...Self.words.count).map { count in
                .init(0.13) {
                    typed = String(Self.words.prefix(count))
                    if count == 3 { withAnimation(.smooth(duration: 0.45)) { isOpen = true } }
                }
            } + [.init(4.6) {}]
    }

    private func heading(_ words: LocalizedStringKey) -> some View {
        Text(words).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            .padding(.leading, 10)
            .frame(height: 28)
    }

    private func row(_ cover: TourCover, _ title: String, _ detail: String, isPicked: Bool = false) -> some View {
        HStack(spacing: 11) {
            TourArtwork(cover: cover, size: 34, radius: 5)
            TourNames(title: title, detail: detail, size: 13, weight: .medium)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(height: 44)
        .background(isPicked ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 10))
    }
}
