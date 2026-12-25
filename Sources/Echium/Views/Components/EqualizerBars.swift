import SwiftUI

/// Three bars bouncing in the accent colour: this song is the one playing. Still while paused or with Reduce Motion.
struct EqualizerBars: View {
    var isPlaying: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.self) private var environment
    @AppStorage("accent") private var accent = AccentChoice.standard

    var body: some View {
        BouncingBars(isMoving: isPlaying && !reduceMotion,
                     color: (accent.tint ?? .accentColor).resolve(in: environment).cgColor)
            .frame(width: 13, height: BouncingBars.height)
            .accessibilityElement()
            .accessibilityLabel(isPlaying ? "Playing" : "Paused")
    }
}

/// The bars as layers that macOS moves by itself. Moved by SwiftUI, twenty times a second for as long as music plays, they
/// were most of what an open page cost the battery. Nothing's drawn while the window's covered.
private struct BouncingBars: NSViewRepresentable {
    static let height = 12.0
    let isMoving: Bool
    let color: CGColor

    func makeNSView(context: Context) -> Bars { Bars() }
    func updateNSView(_ bars: Bars, context: Context) { bars.show(isMoving: isMoving, color: color) }

    final class Bars: NSView {
        private static let key = "bounce"
        private let bars = (0..<3).map { _ in CALayer() }
        private var isMoving = false

        init() {
            super.init(frame: .zero)
            wantsLayer = true
            for (n, bar) in bars.enumerated() {
                bar.cornerRadius = 1
                bar.anchorPoint = .zero   // it grows from the bottom
                bar.frame = CGRect(x: Double(n) * 5, y: 0, width: 3, height: 4 + 2 * Double(n % 2 + 1))
                layer?.addSublayer(bar)
            }
        }

        @available(*, unavailable)
        required init(coder: NSCoder) { fatalError("not from a nib") }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func show(isMoving: Bool, color: CGColor) {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for bar in bars where bar.backgroundColor != color { bar.backgroundColor = color }
            CATransaction.commit()
            guard isMoving != self.isMoving else { return }
            self.isMoving = isMoving
            move()
        }

        /// A layer forgets its animations when its window goes.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            move()
        }

        private func move() {
            for (n, bar) in bars.enumerated() {
                bar.removeAnimation(forKey: Self.key)
                guard isMoving, window != nil else { continue }
                let bounce = CAKeyframeAnimation(keyPath: "bounds.size.height")
                bounce.values = (0...24).map { 8 + 4 * sin(Double($0) / 24 * 2 * .pi + Double(n) * 2.1) }
                bounce.duration = 0.8
                bounce.repeatCount = .infinity
                // Plenty for bars this small; left to itself it's every frame of the display.
                bounce.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 20)
                bar.add(bounce, forKey: Self.key)
            }
        }
    }
}
