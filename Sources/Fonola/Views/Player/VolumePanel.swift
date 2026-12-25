import SwiftUI

/// The volume's slider, open or not, and where its button is: the button is in one of the players, the slider over the
/// whole window, as inside the player's own glass it would be cut off.
@MainActor @Observable final class VolumePanel {
    nonisolated static let space = "volume"
    var isOpen = false
    var button = CGRect.zero
}

/// The volume: its button grows up into a slider that stands, the speaker staying where it was, and shrinks back into
/// it.
struct VolumeButton: View {
    @Environment(Player.self) private var player
    @Environment(VolumePanel.self) private var panel: VolumePanel?
    /// Its own place, the panel's once it's pressed: as the sidebar hides, its card's button is still there for a
    /// moment beside the floating bar's, and the last to move had the slider open over it.
    @State private var frame = CGRect.zero

    var body: some View {
        Button {
            panel?.button = frame
            panel?.isOpen.toggle()
        } label: {
            Label { Text("Volume") } icon: { VolumeGlyph(volume: player.volume) }
        }
        .help("Volume")
        .opacity(panel?.isOpen == true ? 0 : 1)   // the slider's own speaker is over it
        .animation(nil, value: panel?.isOpen)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(VolumePanel.space)) } action: {
            frame = $0
            if panel?.isOpen == true { panel?.button = $0 }
        }
        .onDisappear { panel?.isOpen = false }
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
                let width = max(36, panel.button.width)
                ZStack(alignment: .bottom) {
                    if panel.isOpen {
                        VolumeCapsule(width: width) { panel.isOpen = false }
                            .transition(reduceMotion ? .opacity : .modifier(
                                active: VolumeCapsule.Grown(by: 0, width: width),
                                identity: VolumeCapsule.Grown(by: 1, width: width)))
                    }
                }
                .frame(width: width, height: width + VolumeCapsule.length, alignment: .bottom)
                .offset(x: panel.button.midX - width / 2, y: panel.button.midY - width / 2 - VolumeCapsule.length)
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
        let top = button.midY - width / 2 - VolumeCapsule.length
        return CGRect(x: button.midX - width / 2, y: top, width: width, height: width + VolumeCapsule.length)
            .contains(at)
    }
}

/// The slider itself: a glass capsule with the speaker at the bottom, over the button, and the line above it.
private struct VolumeCapsule: View {
    /// What it's longer than the button by.
    static let length: CGFloat = 128
    let width: CGFloat
    let close: () -> Void
    @Environment(Player.self) private var player

    var body: some View {
        VStack(spacing: 0) {
            VolumeLine().padding(.top, 10).frame(width: width, height: Self.length)
            Button(action: close) {
                VolumeGlyph(volume: player.volume)
                    .font(.system(size: 17))
                    .frame(width: width, height: width)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .pointingHand()
            .accessibilityLabel("Close Volume")
        }
        .modifier(Grown(by: 1, width: width))
    }

    /// The capsule on its way from the button (0) to its full length (1).
    struct Grown: ViewModifier, Animatable {
        var by: CGFloat
        let width: CGFloat
        nonisolated var animatableData: CGFloat {
            get { by }
            set { by = newValue }
        }

        init(by: CGFloat, width: CGFloat) {
            (self.by, self.width) = (by, width)
        }

        func body(content: Content) -> some View {
            content
                .frame(height: max(width, width + VolumeCapsule.length * by), alignment: .bottom)
                .clipShape(.capsule)
                .modifier(PlayerSurface(cornerRadius: width / 2))
                .opacity(min(1, max(0, by * 5)))
                // Full length all the way: what's leaving keeps its place, and shrank away from the button.
                .frame(height: width + VolumeCapsule.length, alignment: .bottom)
        }
    }
}

/// The volume as macOS's own slider, stood up, loud at the top: the same handle, and the same way of moving, as the one
/// in Now Playing (`VolumeSlider`). AppKit's, as SwiftUI has none that stands.
private struct VolumeLine: NSViewRepresentable {
    @Environment(Player.self) private var player
    @Environment(\.colorScheme) private var scheme

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSSlider {
        let slider = NSSlider(value: Double(player.volume), minValue: 0, maxValue: 1, target: context.coordinator,
                              action: #selector(Coordinator.moved))
        slider.isVertical = true
        slider.isContinuous = true
        slider.setAccessibilityLabel(String(localized: "Volume"))
        return slider
    }

    func updateNSView(_ slider: NSSlider, context: Context) {
        let player = player
        context.coordinator.set = { player.volume = $0 }
        if slider.floatValue != player.volume { slider.floatValue = player.volume }
        slider.trackFillColor = scheme == .dark ? .white : .black   // as the speaker under it
    }

    @MainActor final class Coordinator: NSObject {
        var set: (Float) -> Void = { _ in }
        @objc func moved(_ slider: NSSlider) { set(slider.floatValue) }
    }
}
