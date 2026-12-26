import SwiftUI

/// The covers in the tour's pictures: YouTube Music's own, asked for as the tour opens and not kept in the app, whose
/// they aren't. Offline there's a colour in each one's place.
enum TourCover: String, CaseIterable {
    case machinarium, lowRoar, djo, gwent, bellaCiao, weeknd, astronaut, clutter

    /// All of them, before the pages they're on.
    static func load() async {
        await withTaskGroup { group in
            for url in allCases.compactMap(\.url) {
                group.addTask { _ = await Covers.image(for: url, .card) }
            }
        }
    }

    var url: URL? {
        if self == .machinarium { return URL(string: "https://i.ytimg.com/vi/XHPjpflNssY/maxresdefault.jpg") }
        return URL(string: "https://yt3.googleusercontent.com/\(id)=w400-h400-l90-rj")
    }

    private var id: String {
        switch self {
        case .machinarium: ""
        case .lowRoar: "LQGJvqh1bnFf8RvlC-WXmzgUySgsPUjSO7smdr1eseivtaId5KJGse748Iebz8G68hhrZCvyxeuM2Ks"
        case .djo: "k3a_2PTpRBfIG8KoKYcUFEAFLGGc5TIuEdAF4cF0yIeWkuKRYQ5T4eEwxuDAvJAoIfb8VYCRCWTTFVk"
        case .gwent: "FoYKskTdJ5GlbP4lbMYGzlcgXeiDPOPEviIQupjs4cDV_TgFBUVwIXDu4mXRIyikyF4nQ80yHBNS4bY"
        case .bellaCiao: "v6zKg8G00Bq7G4FTDVzx8RdV3ZEdQRIMwbWfnjnD7R9042CgRJqSTUz1GZ62Wn483IQqSydIaflTNx42"
        case .weeknd: "JDKz3Anlyo49xBhFcFx13QD_Tk4-kqdiYTo15gtkL93nE8biWyZ7o0BPyW6RnXVxcXaJ5DgU5nJ_0NjJ"
        case .astronaut: "CjYJD2IOmMqq8jWSK19tgPka1hB6BQsgs5QXO0UKC2h3cga7ODmxb6AoZesN1bnugV-O5wMUT6_v2G8E"
        case .clutter: "CD2iiTJe475HNaOXzJDwD6NULLJ5h48ZqxnXzrsQzIT8kEADgCZrqqPNbQiVbN4tA61HlUWTCJJ6YM4g"
        }
    }

    fileprivate var colors: [Color] {
        let hue = Double(Self.allCases.firstIndex(of: self) ?? 0) / Double(Self.allCases.count)
        return [Color(hue: hue, saturation: 0.45, brightness: 0.85), Color(hue: hue, saturation: 0.7, brightness: 0.4)]
    }
}

struct TourArtwork: View {
    let cover: TourCover
    let size: CGFloat
    let radius: CGFloat
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            LinearGradient(colors: cover.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            if let image = image ?? cover.url.flatMap({ Covers.cached($0, .card) }) {
                Image(decorative: image, scale: 1).resizable().scaledToFill()
                    .frame(width: size, height: size)
                    .offset(x: cover == .machinarium ? -size * 0.24 : 0)   // past the title, which is at its left
                    .transaction { $0.animation = nil }
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: radius))
        .geometryGroup()   // one that loads as the page turns comes along with it
        .task { if let url = cover.url { image = await Covers.image(for: url, .card) } }
    }
}

/// A song's line: its name, and who it's by.
struct TourNames: View {
    let title: String
    let detail: String
    var size: CGFloat = 12
    var weight = Font.Weight.semibold

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: title).font(.system(size: size, weight: weight))
            Text(verbatim: detail).font(.system(size: size - 1)).foregroundStyle(.secondary)
        }
        .lineLimit(1)
    }
}

/// The pointer in the tour's pictures: `place` is its tip.
struct TourPointer: View {
    let place: CGPoint
    let isDown: Bool

    var body: some View {
        Image(nsImage: NSCursor.arrow.image)
            .scaleEffect(isDown ? 0.84 : 1, anchor: .topLeading)
            .shadow(color: .black.opacity(0.3), radius: 1.5, y: 1)
            .offset(x: place.x - NSCursor.arrow.hotSpot.x, y: place.y - NSCursor.arrow.hotSpot.y)
    }
}

/// The ground of a window in small: the page, in the colours of a cover.
struct TourWindow: ViewModifier {
    let size: CGSize
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20)
        content
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .background {
                ZStack {
                    Rectangle().fill(colorScheme == .dark ? Color(red: 0.06, green: 0.06, blue: 0.075)
                                                          : Color(red: 0.953, green: 0.953, blue: 0.965))
                    EllipticalGradient(colors: [Color(red: 0.8, green: 0.59, blue: 0.27).opacity(0.5), .clear],
                                       center: UnitPoint(x: 0.3, y: -0.1), endRadiusFraction: 0.75)
                    EllipticalGradient(colors: [Color(red: 0.38, green: 0.27, blue: 0.85).opacity(0.3), .clear],
                                       center: UnitPoint(x: 0.95, y: 0), endRadiusFraction: 0.6)
                }
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(.separator, lineWidth: 0.5) }
            .compositingGroup()
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.2), radius: 22, y: 14)
    }
}

/// Glass as it's drawn in small, over the sheet's own: real glass sees nothing through glass.
struct TourGlass: ViewModifier {
    let radius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius), dark = colorScheme == .dark
        content
            .background {
                shape.fill(dark ? Color(red: 0.16, green: 0.14, blue: 0.24).opacity(0.6) : .white.opacity(0.6))
                    .shadow(color: .black.opacity(dark ? 0.35 : 0.14), radius: 14, y: 9)
            }
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [.white.opacity(dark ? 0.28 : 0.95),
                                                           .white.opacity(dark ? 0.1 : 0.5)],
                                                  startPoint: .top, endPoint: .bottom), lineWidth: 0.75)
            }
    }
}

/// The colours that drift behind the pages: violet, and the warm one of the icon's.
struct TourGlow: View {
    @Environment(\.tourMoves) private var moves
    @Environment(\.colorScheme) private var colorScheme
    @State private var drifts = false

    var body: some View {
        let dark = colorScheme == .dark
        ZStack(alignment: .topLeading) {
            blob(.tint.opacity(dark ? 0.62 : 0.5), size: CGSize(width: 480, height: 390))
                .offset(x: drifts ? 46 : 0, y: drifts ? -64 : -90)
            blob(dark ? Color(red: 0.84, green: 0.35, blue: 0.47).opacity(0.36)
                      : Color(red: 1, green: 0.59, blue: 0.43).opacity(0.42),
                 size: CGSize(width: 430, height: 360))
                .offset(x: drifts ? 230 : 280, y: drifts ? 46 : 20)
        }
        .frame(width: WelcomeTour.size.width, height: WelcomeTour.size.height, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: moves, initial: true) {
            if moves {
                withAnimation(.easeInOut(duration: 11).repeatForever(autoreverses: true)) { drifts = true }
            } else {
                withAnimation(.smooth(duration: 1)) { drifts = false }
            }
        }
    }

    private func blob(_ color: some ShapeStyle, size: CGSize) -> some View {
        Rectangle().fill(color)
            .frame(width: size.width, height: size.height)
            .mask {   // soft to its edge, with no blur to draw at every frame
                EllipticalGradient(stops: [(1, 0), (0.55, 0.35), (0.14, 0.7), (0, 1)].map {
                    Gradient.Stop(color: .black.opacity($0.0), location: $0.1)
                })
            }
    }
}

/// The icon, its notes floating as they do in the Dock.
struct TourIcon: View {
    let size: Double
    @Environment(\.tourMoves) private var moves
    @Environment(\.colorScheme) private var colorScheme
    @State private var start = Date.now

    var body: some View {
        if let art = PlayingIcon.art(isDark: colorScheme == .dark) {
            TimelineView(.animation(paused: !moves)) { time in
                let passed = max(0, time.date.timeIntervalSince(start))
                DockNotes(shifts: moves ? DockNotes.shifts(at: passed / DockNotes.loopTime, strength: min(1, passed))
                                        : DockNotes.atRest, art: art, size: size)
            }
            .onChange(of: moves) { start = .now }
        } else {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: size, height: size)
        }
    }
}

extension EnvironmentValues {
    /// Whether the tour's pictures play: not with Reduce Motion, nor behind another app. Then each shows its end.
    @Entry var tourMoves = true
}

/// Plays a scene over and over while it's shown: each step waits for its time, then changes something.
struct TourScript: ViewModifier {
    struct Step {
        let wait: Double
        let act: @MainActor () -> Void

        init(_ wait: Double, _ act: @escaping @MainActor () -> Void) { (self.wait, self.act) = (wait, act) }
    }

    let steps: [Step]
    /// What's shown when nothing moves.
    let rest: @MainActor () -> Void
    @Environment(\.tourMoves) private var moves

    func body(content: Content) -> some View {
        content.task(id: moves) {
            guard moves else { return rest() }
            while !Task.isCancelled {
                for step in steps {
                    try? await Task.sleep(for: .seconds(step.wait))
                    if Task.isCancelled { return }
                    step.act()
                }
            }
        }
    }
}
