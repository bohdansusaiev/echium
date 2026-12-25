import SwiftUI

/// The volume's slider, open or not, and where its button is: the button is in one of the players, the slider over the
/// whole window, as inside the player's own glass it would be cut off.
@MainActor @Observable final class VolumePanel {
    nonisolated static let space = "volume"
    var isOpen = false
    var button = CGRect.zero
    /// Whether it grows up out of the button (the floating bar, the sidebar's card) or down (the toolbar).
    var growsUp = true
}

/// The volume: its button grows into a slider that stands, the speaker staying where it was, and shrinks back into it.
struct VolumeButton: View {
    /// The edge the slider opens over: the top in the floating bar, the bottom in the toolbar.
    var arrowEdge = Edge.bottom
    @Environment(Player.self) private var player
    @Environment(VolumePanel.self) private var panel: VolumePanel?

    var body: some View {
        Button(action: toggle) {
            Label { Text("Volume") } icon: { VolumeGlyph(volume: player.volume) }
        }
        .help("Volume")
        .opacity(panel?.isOpen == true ? 0 : 1)   // the slider's own speaker is over it
        .animation(nil, value: panel?.isOpen)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(VolumePanel.space)) } action: { panel?.button = $0 }
        .onDisappear { panel?.isOpen = false }
    }

    private func toggle() {
        panel?.growsUp = arrowEdge == .top
        panel?.isOpen.toggle()
    }
}

private struct VolumeGlyph: View {
    let volume: Float

    var body: some View {
        Image(systemName: volume == 0 ? "speaker.slash.fill" : "speaker.wave.3.fill", variableValue: Double(volume))
            .contentTransition(.symbolEffect(.replace))
    }
}

/// Lays the slider over the window, for the `VolumeButton`s in it. A click anywhere else, or Escape, closes it.
struct HoldsVolumePanel: ViewModifier {
    @State private var panel = VolumePanel()
    @State private var watch: Any?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .environment(panel)
            .coordinateSpace(.named(VolumePanel.space))
            .overlay(alignment: .topLeading) {
                let width = max(36, panel.button.width), growsUp = panel.growsUp
                ZStack(alignment: growsUp ? .bottom : .top) {
                    if panel.isOpen {
                        VolumeCapsule(growsUp: growsUp, width: width) { panel.isOpen = false }
                            .transition(reduceMotion ? .opacity : .modifier(
                                active: VolumeCapsule.Grown(by: 0, width: width, growsUp: growsUp),
                                identity: VolumeCapsule.Grown(by: 1, width: width, growsUp: growsUp)))
                    }
                }
                .frame(width: width, height: width + VolumeCapsule.length, alignment: growsUp ? .bottom : .top)
                .offset(x: panel.button.midX - width / 2,
                        y: growsUp ? panel.button.midY + width / 2 - width - VolumeCapsule.length
                                   : panel.button.midY - width / 2)
                .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.38, bounce: 0.24),
                           value: panel.isOpen)
            }
            .onChange(of: panel.isOpen) { _, isOpen in isOpen ? startWatching() : stopWatching() }
            .onDisappear(perform: stopWatching)
    }

    private func startWatching() {
        stopWatching()
        let panel = self.panel
        watch = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { event in
            let isEscape = event.type == .keyDown && event.keyCode == 53
            let isElsewhere = event.type != .keyDown && !MainActor.assumeIsolated {
                panel.contains(event.locationInWindow, height: event.window?.contentView?.bounds.height ?? 0)
            }
            if isEscape || isElsewhere { MainActor.assumeIsolated { panel.isOpen = false } }
            return isEscape ? nil : event
        }
    }

    private func stopWatching() {
        if let watch { NSEvent.removeMonitor(watch) }
        watch = nil
    }
}

private extension VolumePanel {
    /// Whether a click is on the slider. It's counted from the window's bottom, this panel's places from the top.
    func contains(_ click: CGPoint, height: CGFloat) -> Bool {
        let at = CGPoint(x: click.x, y: height - click.y)
        let width = max(36, button.width)
        let top = growsUp ? button.midY + width / 2 - width - VolumeCapsule.length : button.midY - width / 2
        return CGRect(x: button.midX - width / 2, y: top, width: width, height: width + VolumeCapsule.length)
            .contains(at)
    }
}

/// The slider itself: a glass capsule with the speaker at the button's end and the line in the rest of it.
private struct VolumeCapsule: View {
    /// What it's longer than the button by.
    static let length: CGFloat = 128
    let growsUp: Bool
    let width: CGFloat
    let close: () -> Void
    @Environment(Player.self) private var player

    var body: some View {
        VStack(spacing: 0) {
            if growsUp { line }
            Button(action: close) {
                VolumeGlyph(volume: player.volume)
                    .font(.system(size: 17))
                    .frame(width: width, height: width)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .pointingHand()
            .accessibilityLabel("Close Volume")
            if !growsUp { line }
        }
        .modifier(Grown(by: 1, width: width, growsUp: growsUp))
    }

    private var line: some View {
        VolumeLine().frame(width: width, height: Self.length)
    }

    /// The capsule on its way from the button (0) to its full length (1).
    struct Grown: ViewModifier, Animatable {
        var by: CGFloat
        let width: CGFloat
        let growsUp: Bool
        nonisolated var animatableData: CGFloat {
            get { by }
            set { by = newValue }
        }

        init(by: CGFloat, width: CGFloat, growsUp: Bool) {
            (self.by, self.width, self.growsUp) = (by, width, growsUp)
        }

        func body(content: Content) -> some View {
            content
                .frame(height: max(width, width + VolumeCapsule.length * by), alignment: growsUp ? .bottom : .top)
                .clipShape(.capsule)
                .modifier(PlayerSurface(cornerRadius: width / 2))
                .opacity(min(1, max(0, by * 5)))
                // Full length all the way: what's leaving keeps its place, and shrank away from the button.
                .frame(height: width + VolumeCapsule.length, alignment: growsUp ? .bottom : .top)
        }
    }
}

/// The volume as a line that stands, loud at the top: press or drag anywhere on it. A round handle marks where it is.
private struct VolumeLine: View {
    private static let margin: CGFloat = 14
    private static let handle: CGFloat = 16
    @Environment(Player.self) private var player
    @Environment(\.colorScheme) private var scheme
    @State private var held = false
    @State private var hovering = false

    var body: some View {
        GeometryReader { geo in
            let length = geo.size.height - 2 * Self.margin
            let ink = scheme == .dark ? Color.white : .black   // on glass, .primary comes out grey
            ZStack(alignment: .bottom) {
                Rectangle().fill(ink.opacity(0.18))
                Rectangle().fill(ink.opacity(0.9)).frame(height: length * CGFloat(player.volume))
            }
            .frame(width: held ? 10 : hovering ? 8 : 6, height: length)
            .clipShape(.capsule)
            .overlay(alignment: .bottom) {
                // The handle, always there: at full volume the line alone was a plain bar, with nothing to hold.
                // White in light mode too, as macOS's own.
                Circle().fill(.white)
                    .overlay { Circle().strokeBorder(.black.opacity(0.12), lineWidth: 0.5) }
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                    .frame(width: Self.handle, height: Self.handle)
                    .scaleEffect(held ? 1.15 : 1)
                    .offset(y: Self.handle / 2 - length * CGFloat(player.volume))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    let volume = Float(min(1, max(0, 1 - (drag.location.y - Self.margin) / length)))
                    // A press somewhere else on the line glides there; a drag follows the pointer.
                    withAnimation(held ? nil : .snappy(duration: 0.2)) { player.volume = volume }
                    held = true
                }
                .onEnded { _ in held = false })
            .onHover { hovering = $0 }
            .animation(.snappy(duration: 0.2), value: held)
            .animation(.snappy(duration: 0.2), value: hovering)
        }
        .accessibilityRepresentation {
            @Bindable var player = player
            Slider(value: $player.volume, in: 0...1) { Text("Volume") }
        }
    }
}
