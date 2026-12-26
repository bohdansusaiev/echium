import SwiftUI

/// A page of the sign-in sheet.
enum SignInStep: String, Identifiable, CaseIterable {
    /// The tour, the first time Fonola opens with nobody signed in: no account is needed.
    case welcome
    /// What signing in means, before Google's page.
    case before
    /// Everything Fonola connects to.
    case connections
    case google, done
    /// Google ended the session.
    case again

    var id: Self { self }
}

/// The sign-in sheet, from the page it opens on: what happens to the password and the session first, then Google's own
/// page. It signs the person in itself.
struct SignInSheet: View {
    @Environment(Account.self) private var account
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appearsActive) private var appearsActive
    @Environment(\.tourMoves) private var tourMoves
    @State private var step: SignInStep
    /// Where Google's page goes back to.
    @State private var beforeGoogle = SignInStep.before

    init(_ start: SignInStep = .before) { _step = State(initialValue: start) }

    var body: some View {
        VStack(spacing: 0) {
            switch step {
            case .welcome: WelcomeTour(signIn: { step = .before }, close: close)
            case .before: SignInPromise(next: openGoogle, connections: { step = .connections }, close: close)
            case .connections: SignInConnections { step = .before }
            case .google: SignInView(onSignedIn: signIn) { step = beforeGoogle }
            case .done: SignInDone(close: close)
            case .again: SignInAgain(next: openGoogle, close: close)
            }
        }
        .frame(width: step == .welcome ? WelcomeTour.size.width : 480)
        .environment(\.tourMoves, tourMoves && appearsActive && !reduceMotion)
        .background {   // Escape, on the pages whose only way on is their main button
            if step == .welcome || step == .done {
                Button("Close", action: close).keyboardShortcut(.cancelAction).opacity(0)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .modifier(SignInSurface(isSolid: step == .google))
        .background { QuittableSheet() }
        // Google turned the new session down after all.
        .onChange(of: account.sessionEnded) { if account.sessionEnded, step == .done { step = .again } }
        .onDisappear { if step == .again { account.showsProblem = false } }   // Not Now, or Escape: it's been said
    }

    private func openGoogle() {
        beforeGoogle = step
        step = .google
    }

    private func signIn(cookies: String) {
        account.showsProblem = false
        step = .done
        Task { await account.signIn(cookies: cookies) }
    }

    private func close() { dismiss() }
}

/// The sheet's surface: Liquid Glass, as the player and Up Next. Solid under Google's page, where a password is typed,
/// and with Liquid Glass off; frosted on macOS 15.
private struct SignInSurface: ViewModifier {
    let isSolid: Bool
    /// The sheet's window's own, whose edge macOS draws around it.
    private static let corners: CGFloat = if #available(macOS 27, *) { 18 } else { 26 }
    @AppStorage("liquidGlass") private var liquidGlass = true
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let glass = liquidGlass && !reduceTransparency
        if #available(macOS 26, *), glass {
            let shape = RoundedRectangle(cornerRadius: Self.corners)
            content
                .background { if isSolid { shape.fill(.windowBackground) } }
                .clipShape(shape)
                .glassEffect(isSolid ? .identity : .regular, in: shape)
                .presentationBackground(.clear)
                .background { ClearSheet() }
        } else {
            content.presentationBackground(glass && !isSolid ? AnyShapeStyle(.regularMaterial)
                                                             : AnyShapeStyle(.windowBackground))
        }
    }
}

/// Lets ⌘Q quit with the sheet up. macOS refuses to otherwise, and the tour is the first thing a new person sees.
private struct QuittableSheet: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Finder() }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class Finder: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.preventsApplicationTerminationWhenModal = false
        }
    }
}

/// Takes away what macOS paints behind a sheet (a material of its own, over the whole window), which glass would lie
/// on, seeing nothing of the page. If a later macOS builds its sheets another way, they only look as they always did.
private struct ClearSheet: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Clearer() }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class Clearer: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { clear(window) }
            // macOS adds the material as the sheet comes in, after this.
            Task { [weak self] in
                if let window = self?.window { self?.clear(window) }
            }
        }

        override func viewWillDraw() {
            super.viewWillDraw()
            if let window { clear(window) }
        }

        private func clear(_ window: NSWindow) {
            window.isOpaque = false
            window.backgroundColor = .clear
            for case let material as NSVisualEffectView in window.contentView?.superview?.subviews ?? [] {
                material.isHidden = true
            }
        }
    }
}
