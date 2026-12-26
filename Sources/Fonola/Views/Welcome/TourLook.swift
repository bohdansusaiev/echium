import SwiftUI

/// "Make it yours": light or dark, and where the player is. What's picked here is Settings' own.
struct TourLook: View {
    @AppStorage("appearance") private var appearance = AppearanceMode.automatic
    @AppStorage("playerStyle") private var style = PlayerStyle.standard

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 16) {
                TourChoice(title: "Light", isPicked: appearance == .light) { pick(.light) } picture: {
                    LookPicture(ground: Self.light)
                }
                TourChoice(title: "Dark", isPicked: appearance == .dark) { pick(.dark) } picture: {
                    LookPicture(ground: Self.dark)
                }
                TourChoice(title: "Same as Mac", isPicked: appearance == .automatic) { pick(.automatic) } picture: {
                    LookPicture(ground: Self.light).overlay {
                        LookPicture(ground: Self.dark).mask { Diagonal() }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Appearance")
            HStack(spacing: 16) {
                TourChoice(title: "Player in the sidebar", isPicked: style == .sidebar) { style = .sidebar } picture: {
                    PlayerPicture(style: .sidebar)
                }
                TourChoice(title: "Player at the bottom", isPicked: style == .bar) { style = .bar } picture: {
                    PlayerPicture(style: .bar)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Player position")
        }
        .padding(.top, 12)
    }

    private static let light = (page: Color(white: 0.955), part: Color(red: 0.87, green: 0.87, blue: 0.9))
    private static let dark = (page: Color(red: 0.086, green: 0.086, blue: 0.11),
                               part: Color(red: 0.2, green: 0.2, blue: 0.24))

    private func pick(_ mode: AppearanceMode) {
        appearance = mode
        NSApp.appearance = mode.nsAppearance
    }
}

/// A window in small, to pick.
private struct TourChoice<Picture: View>: View {
    let title: LocalizedStringKey
    let isPicked: Bool
    let pick: () -> Void
    @ViewBuilder let picture: Picture

    var body: some View {
        Button(action: pick) {
            VStack(spacing: 7) {
                picture
                    .frame(width: 142, height: 80)
                    .clipShape(.rect(cornerRadius: 9))
                    .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(.separator, lineWidth: 0.5) }
                Text(title).font(.system(size: 13, weight: isPicked ? .semibold : .regular))
            }
            .padding(8)
            .background(isPicked ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16).strokeBorder(.tint, lineWidth: 2).opacity(isPicked ? 1 : 0)
            }
            .contentShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .pointingHand()
        .animation(.snappy(duration: 0.2), value: isPicked)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}

private struct LookPicture: View {
    let ground: (page: Color, part: Color)

    var body: some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 4).fill(ground.part).frame(width: 34)
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 4).fill(ground.part).frame(height: 12)
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 4).fill(Color(red: 0.38, green: 0.27, blue: 0.85))
                    RoundedRectangle(cornerRadius: 4).fill(Color(red: 1, green: 0.62, blue: 0.48))
                }
                .frame(width: 66, height: 26)
                Spacer(minLength: 0)
            }
        }
        .padding(6)
        .background(ground.page)
    }
}

private struct PlayerPicture: View {
    let style: PlayerStyle

    var body: some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 4).fill(.fill.secondary).frame(width: 38)
                .overlay(alignment: .bottom) {
                    if style == .sidebar { RoundedRectangle(cornerRadius: 4).fill(.tint).frame(height: 30).padding(3) }
                }
            Color.clear.overlay(alignment: .bottom) {
                if style == .bar { RoundedRectangle(cornerRadius: 5).fill(.tint).frame(height: 18) }
            }
        }
        .padding(6)
        .background(.background)
    }
}

/// The half under a slanting line.
private struct Diagonal: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX + 18, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX - 18, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
