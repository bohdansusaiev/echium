import SwiftUI

/// The artwork, blurred and saturated, drifting slowly; a still blur with Reduce Motion or in Low Power Mode.
struct LivingArtwork: View {
    let url: URL?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Settings › Appearance › Living artwork; off, like Reduce Motion, the blur stands still.
    @AppStorage("livingArtwork") private var living = true
    @State private var savesPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    /// The last cover that came: it stays until the next song's has.
    @State private var cover: CGImage?

    var body: some View {
        let source = url?.unboxed
        DriftingPicture(cover: cover ?? source.flatMap { Covers.cached($0) },
                        isStill: reduceMotion || !living || savesPower)
            .overlay { Color.black.opacity(0.32) }
            // The design's ground, under a cover still loading or a song without one: never the page.
            .background(Color(red: 20 / 255, green: 20 / 255, blue: 22 / 255))
            .clipped()
            .ignoresSafeArea()
            .task(id: source) {
                let new = if let source { await Covers.image(for: source) } else { nil as CGImage? }
                if !Task.isCancelled { cover = new }
            }
            .task {
                for await _ in NotificationCenter.default.notifications(named: .NSProcessInfoPowerStateDidChange)
                    .map({ _ in () }) {
                    savesPower = ProcessInfo.processInfo.isLowPowerModeEnabled
                }
            }
            .accessibilityHidden(true)
    }
}

/// The cover blurred once, small, then scaled up to cover the view and moved by macOS itself: it looks the same as
/// blurring a window-sized picture every frame, and costs Echium nothing while it moves. Moved by SwiftUI, it kept a
/// sixth of a core busy for as long as Now Playing was open.
struct DriftingPicture: NSViewRepresentable {
    let cover: CGImage?
    let isStill: Bool

    func makeNSView(context: Context) -> Drifting { Drifting() }
    func updateNSView(_ view: Drifting, context: Context) { view.show(cover, isStill: isStill) }

    final class Drifting: NSView {
        private static let base: CGFloat = 120
        private let picture = CALayer()
        private var cover: CGImage?
        private var isStill = true
        /// What the picture was last made for, and what it moves at now.
        private var made: (cover: CGImage, blur: CGFloat)?
        private var moving: CGFloat?

        init() {
            super.init(frame: .zero)
            wantsLayer = true
            picture.bounds = CGRect(x: 0, y: 0, width: Self.base, height: Self.base)
            layer?.addSublayer(picture)
        }

        @available(*, unavailable)
        required init(coder: NSCoder) { fatalError("not from a nib") }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func show(_ cover: CGImage?, isStill: Bool) {
            guard cover !== self.cover || isStill != self.isStill else { return }
            (self.cover, self.isStill) = (cover, isStill)
            needsLayout = true
        }

        /// A layer forgets its animations when its window goes.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            moving = nil
            needsLayout = true
        }

        override func layout() {
            super.layout()
            guard bounds.width > 0, bounds.height > 0 else { return }
            let fill = max(bounds.width, bounds.height) / Self.base * 1.6
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            picture.position = CGPoint(x: bounds.midX, y: bounds.midY)
            picture.transform = CATransform3DMakeScale(fill, fill, 1)
            draw(blur: max(0.25, (70 / fill * 4).rounded() / 4))   // not again for each point of a window being resized
            CATransaction.commit()
            drift(fill)
        }

        private func draw(blur: CGFloat) {
            guard let cover else {
                picture.contents = nil
                made = nil
                return
            }
            guard made?.cover !== cover || made?.blur != blur else { return }
            made = (cover, blur)
            let renderer = ImageRenderer(content: Image(decorative: cover, scale: 1).resizable().scaledToFill()
                .frame(width: Self.base, height: Self.base).blur(radius: blur).saturation(1.4))
            renderer.scale = 2
            picture.contents = renderer.cgImage.map(Covers.asDisplayed)
        }

        /// Each on a slow swing of its own, so it's never twice the same.
        private func drift(_ fill: CGFloat) {
            let wanted = isStill || window == nil ? nil : fill
            guard wanted != moving else { return }
            moving = wanted
            picture.removeAllAnimations()
            guard wanted != nil else { return }
            swing("transform.scale", around: fill, by: 0.05 * fill, pace: 9)
            swing("transform.rotation.z", around: 0, by: -6 * .pi / 180, pace: 13)
            swing("position.x", around: 0, by: 40, pace: 11, isAdded: true)
            swing("position.y", around: 0, by: 30, pace: 15, isAdded: true)
        }

        /// A sine of the time over `pace` seconds. By the clock, so it goes on from where it was when it's shown again.
        private func swing(_ path: String, around middle: Double, by reach: Double, pace: Double,
                           isAdded: Bool = false) {
            let swing = CAKeyframeAnimation(keyPath: path)
            swing.values = (0...60).map { middle + reach * sin(Double($0) / 60 * 2 * .pi) }
            swing.duration = pace * 2 * .pi
            swing.timeOffset = Date.now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: swing.duration)
            swing.repeatCount = .infinity
            swing.isAdditive = isAdded
            swing.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
            picture.add(swing, forKey: path)
        }
    }
}
