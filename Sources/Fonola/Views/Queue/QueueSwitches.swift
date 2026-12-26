import SwiftUI

/// Autoplay and Crossfade, two capsules side by side at the top of Up Next: the accent's while they're on.
struct QueueSwitches: View {
    static let height: CGFloat = 30
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        HStack(spacing: 8) {
            Toggle("Autoplay", systemImage: "infinity", isOn: $player.autoplay)
                .help("Similar music when the queue ends")
                .accessibilityHint("Similar music when the queue ends")
            Toggle(isOn: $player.settings.enabled) {
                Label { Text("Crossfade") } icon: {
                    CrossingCurves().stroke(style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                        .frame(width: 15, height: 9)
                }
            }
                .help("The next song fades in as this one fades out")
                .accessibilityHint("The next song fades in as this one fades out")
        }
        .toggleStyle(CapsuleSwitchStyle())
    }
}

private struct CapsuleSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(isOn: configuration.$isOn) { configuration.label }
            .toggleStyle(.button)
            .buttonStyle(Look(isOn: configuration.isOn))
    }

    private struct Look: ButtonStyle {
        let isOn: Bool
        @State private var hovering = false

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .labelStyle(.titleAndIcon)
                .fontWeight(.medium)
                .lineLimit(1)
                .foregroundStyle(isOn ? AnyShapeStyle(OnAccent()) : AnyShapeStyle(.secondary))
                .frame(maxWidth: .infinity)
                .frame(height: QueueSwitches.height)
                .background(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.tertiary), in: .capsule)
                .overlay { if hovering { Capsule().fill(.primary.opacity(0.06)) } }
                .opacity(configuration.isPressed ? 0.8 : 1)
                .animation(.easeOut(duration: 0.2), value: isOn)
                .contentShape(.capsule)
                .pointingHand()
                .onHover { hovering = $0 }
        }
    }
}

/// One song going down as the next comes up. SF Symbols has no such picture.
private struct CrossingCurves: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for (from, to) in [(rect.minY, rect.maxY), (rect.maxY, rect.minY)] {
            path.move(to: CGPoint(x: rect.minX, y: from))
            path.addCurve(to: CGPoint(x: rect.maxX, y: to), control1: CGPoint(x: rect.midX, y: from),
                          control2: CGPoint(x: rect.midX, y: to))
        }
        return path
    }
}
