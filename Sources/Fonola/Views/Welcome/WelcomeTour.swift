import SwiftUI

/// A page of the first tour, in order.
enum TourPage: Int, CaseIterable, Identifiable {
    case welcome, find, upNext, look, library
    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .welcome: "Welcome to Fonola"
        case .find: "Find anything"
        case .upNext: "Keep it playing"
        case .look: "Make it yours"
        case .library: "Bring in your music"
        }
    }
}

/// The first time Fonola opens, and Help › Welcome to Fonola: five pages, each with the app itself at work in small.
/// It ends with the account, which nobody has to have.
struct WelcomeTour: View {
    static let size = CGSize(width: 640, height: 530), sceneHeight: CGFloat = 308

    let signIn: () -> Void
    let close: () -> Void
    @State private var page: TourPage
    @State private var goesBack = false
    @Environment(Account.self) private var account
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ page: TourPage = .welcome, signIn: @escaping () -> Void, close: @escaping () -> Void) {
        _page = State(initialValue: page)
        (self.signIn, self.close) = (signIn, close)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                content.id(page).transition(turn)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            footer
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background { TourGlow() }
        .foregroundStyle(TextOnGlass())
        .background { arrowKeys }
        .task { await TourCover.load() }
    }

    /// The next page comes from the right, the one before from the left.
    private var turn: AnyTransition {
        if reduceMotion { return .opacity }
        return .push(from: goesBack ? .leading : .trailing)
    }

    private func turn(to next: TourPage?) {
        guard let next, next != page else { return }
        let back = next.rawValue < page.rawValue
        let turn = { withMotion(.smooth(duration: 0.45)) { page = next } }
        guard back != goesBack else { return turn() }
        goesBack = back
        Task { turn() }   // the page that goes must know which way before it does
    }

    // MARK: Page

    private var content: some View {
        VStack(spacing: 0) {
            scene
                .frame(width: Self.size.width, height: Self.sceneHeight)
                .accessibilityHidden(page != .look)   // the others are pictures of what the words say
            Text(page.title)
                .font(.system(size: 26, weight: .bold))
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 18)
                .padding(.bottom, 7)
            words
                .font(.system(size: 15))
                .foregroundStyle(QuietOnGlass())
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 480)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private var scene: some View {
        switch page {
        case .welcome: TourIcon(size: 230)
        case .find: TourSearch()
        case .upNext: TourUpNext()
        case .look: TourLook()
        case .library: TourLibrary()
        }
    }

    @ViewBuilder private var words: some View {
        switch page {
        case .welcome:
            Text("""
                YouTube Music on your Mac. The songs, playlists and likes you have on the web and your phone, now in \
                a modern Mac app.
                """)
        case .find:
            Text("Press **⌘F**, or open Home or Explore. Your library and YouTube Music show up in one list.")
        case .upNext:
            Text("""
                \(Text(Image(systemName: "list.bullet")).foregroundStyle(.tint)) opens Up Next. Drag songs there to \
                change their order. The Mini Player, **⌥⌘M**, stays on top while you work.
                """)
            .accessibilityLabel("""
                The Up Next button is in the player. Drag songs there to change their order. The Mini Player, \
                Option-Command-M, stays on top while you work.
                """)
        case .look:
            Text("Both can be changed later in Settings, **⌘,**")
        case .library:
            VStack(spacing: 7) {
                Text("Sign in with Google for your playlists, likes and history.")
                Text("""
                    \(Text(Image(systemName: "lock.fill")).foregroundStyle(.tint)) Your password goes only to Google, \
                    and your sign-in stays on this Mac. Fonola has no servers and never collects any information \
                    about you.
                    """)
                .font(.system(size: 13))
                .accessibilityLabel("""
                    Your password goes only to Google, and your sign-in stays on this Mac. Fonola has no servers and \
                    never collects any information about you.
                    """)
            }
        }
    }

    // MARK: Footer

    private var footer: some View {
        ZStack {
            HStack(spacing: 8) {
                ForEach(TourPage.allCases) { dot($0) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Page \(page.rawValue + 1) of \(TourPage.allCases.count)")
            HStack(spacing: 4) {
                if page == .welcome {
                    quiet("Skip", action: close)
                } else {
                    quiet("Back") { turn(to: TourPage(rawValue: page.rawValue - 1)) }
                }
                Spacer()
                if page != .library {
                    main("Continue") { turn(to: TourPage(rawValue: page.rawValue + 1)) }
                } else if account.isSignedIn {
                    main("Start Listening", action: close)
                } else {
                    quiet("Not Now", action: close)
                    main("Sign In…", action: signIn)
                }
            }
        }
        .controlSize(.large)
        .buttonBorderShape(.capsule)
        .padding(.horizontal, 20)
        .frame(height: 72)
    }

    private func dot(_ dot: TourPage) -> some View {
        Capsule()
            .fill(dot == page ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.secondary))
            .frame(width: dot == page ? 22 : 7, height: 7)
            .contentShape(.rect.inset(by: -5))
            .onTapGesture { turn(to: dot) }
    }

    private func main(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(title, action: action).keyboardShortcut(.defaultAction).buttonStyle(.prominent)
    }

    private func quiet(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).foregroundStyle(QuietOnGlass()).padding(.horizontal, 12) }
            .buttonStyle(GlyphButtonStyle(size: 32))
    }

    /// ← and → turn the pages too.
    private var arrowKeys: some View {
        Group {
            Button("Previous Page") { turn(to: TourPage(rawValue: page.rawValue - 1)) }
                .keyboardShortcut(.leftArrow, modifiers: [])
            Button("Next Page") { turn(to: TourPage(rawValue: page.rawValue + 1)) }
                .keyboardShortcut(.rightArrow, modifiers: [])
        }
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Help › Welcome to Fonola, and Report a Problem…, where macOS would say there's no help book.
struct HelpCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    @FocusedValue(\.signInSheet) private var sheet

    var body: some Commands {
        CommandGroup(replacing: .help) {
            Button("Welcome to Fonola") { sheet?.wrappedValue = .welcome }.disabled(sheet == nil)
            Divider()
            Button("Report a Problem…") { openWindow(id: ReportProblemView.window) }
        }
    }
}

extension FocusedValues {
    /// The main window's sign-in sheet, which the tour is a page of.
    @Entry var signInSheet: Binding<SignInStep?>?
}
