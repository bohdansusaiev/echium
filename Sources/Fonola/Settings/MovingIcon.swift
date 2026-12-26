import SwiftUI

/// The moving icon's loop, played by Core Animation: under 1% of one core. A SwiftUI animation has the whole Settings
/// pane laid out again for every frame, at 25% to 40%.
struct MovingIcon: NSViewRepresentable {
    let art: DockRecord.Art
    let size: Double

    func makeNSView(context: Context) -> NSView {
        let loop = CAKeyframeAnimation(keyPath: "contents")
        loop.values = DockRecord.loop(art, size: size)
        loop.calculationMode = .discrete
        loop.duration = DockRecord.loopTime
        loop.repeatCount = .infinity
        loop.isRemovedOnCompletion = false
        let view = NSView()
        view.wantsLayer = true
        view.layer?.add(loop, forKey: nil)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
