import AppKit
import SwiftUI
import YTMKit

extension EnvironmentValues {
    /// The window's sign-in sheet, and the page it opens on.
    @Entry var signIn: Binding<SignInStep?>?
}

/// Whoever requests go as: at the bottom of the sidebar their picture and name, over the page while the sidebar's
/// hidden just the picture. Its menu lists every account on this Mac to switch to; Sign In when there are none.
struct AccountButton: View {
    /// A row across the sidebar, its menu opening upwards; else a round button, its menu under it.
    let isRow: Bool
    @Environment(Account.self) private var account
    @Environment(\.signIn) private var signIn
    @Environment(\.openSettings) private var openSettings
    @Environment(\.appearsActive) private var appearsActive
    @AppStorage("settingsTab") private var settingsTab = SettingsView.Pane.general
    @State private var anchor = MenuAnchor()

    var body: some View {
        if account.isSignedIn {
            Button(action: showMenu) {
                if isRow { row } else { Avatar(name: account.info?.name, photo: account.info?.photo) }
            }
            .buttonStyle(AccountButtonStyle(isRow: isRow))
            .background { MenuAnchorView(anchor: anchor) }
            .accessibilityLabel("Account")
            .accessibilityValue(account.info?.name ?? "")   // whom requests go as
            .help("Accounts and Settings")
        } else if !isRow {   // the sidebar has an offer of its own (`Sidebar`)
            Button("Sign In", systemImage: "person.crop.circle") { signIn?.wrappedValue = .before }
                .help("Sign in with your Google account")
        }
    }

    private var row: some View {
        HStack(spacing: 9) {
            Avatar(name: account.info?.name, photo: account.info?.photo, size: 26)
            Text(verbatim: account.info?.name ?? "")
                .lineLimit(1)
                .foregroundStyle(appearsActive ? AnyShapeStyle(TextOnGlass()) : AnyShapeStyle(.secondary))
            Spacer(minLength: 4)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(.leading, 6)
        .padding(.trailing, 10)
        .frame(maxWidth: .infinity, minHeight: 38)
        .contentShape(.rect)
    }

    /// A real menu: SwiftUI's can't show a subtitle or a badge. Over the row, or under the round button and flush with
    /// its right edge.
    private func showMenu() {
        guard let view = anchor.view else { return }
        let menu = AccountMenu.make(account: account, add: { signIn?.wrappedValue = .before }, manage: {
            settingsTab = .account
            openSettings()
        }, settings: { openSettings() })
        let bounds = view.bounds, down: CGFloat = view.isFlipped ? 1 : -1
        let top = view.isFlipped ? bounds.minY : bounds.maxY, bottom = view.isFlipped ? bounds.maxY : bounds.minY
        menu.popUp(positioning: nil, at: isRow
                   ? NSPoint(x: bounds.minX, y: top - down * (menu.size.height + 6))
                   : NSPoint(x: bounds.maxX - menu.size.width, y: bottom + down * 6), in: view)
    }
}

private struct AccountButtonStyle: ButtonStyle {
    let isRow: Bool

    func makeBody(configuration: Configuration) -> some View {
        if isRow {
            RowButtonStyle().makeBody(configuration: configuration)
        } else {
            configuration.label.pointingHand()
        }
    }
}

/// The main window's sign-in sheet, the welcome, and what went wrong with the account. On the window, not the button:
/// that goes with the sidebar.
struct AccountSheets: ViewModifier {
    @Environment(Account.self) private var account
    @AppStorage("welcomed") private var welcomed = false
    @State private var signingIn: SignInStep?

    func body(content: Content) -> some View {
        @Bindable var account = account
        content
            .environment(\.signIn, $signingIn)
            .task(id: account.accounts) { await AvatarImages.load(for: account.accounts) }
            .sheet(item: $signingIn) { SignInSheet($0) }
            .onChange(of: account.hasRestored, initial: true, welcome)
            .onChange(of: account.sessionEnded, initial: true) {
                if account.sessionEnded, signingIn == nil { signingIn = .again }
            }
            .alert("YouTube account", isPresented: account.sessionEnded ? .constant(false) : $account.showsProblem,
                   presenting: account.problem) { _ in
                if !account.isSignedIn { Button("Sign In…") { signingIn = .before } }
                Button("OK", role: .cancel) {}
            } message: { Text($0) }
    }

    /// Once, the first time Fonola opens with nobody signed in.
    private func welcome() {
        guard account.hasRestored, !welcomed else { return }
        welcomed = true
        if account.accounts.isEmpty, !account.sessionEnded { signingIn = .welcome }
    }
}

/// The account menu: each Google account, then the brand channels it manages, a check on the one in use, each
/// account's Premium; then Add Account…, Manage Accounts…, Settings… and Sign Out.
@MainActor
enum AccountMenu {
    static func make(account: Account, add: @escaping @MainActor () -> Void,
                     manage: @escaping @MainActor () -> Void,
                     settings: @escaping @MainActor () -> Void) -> NSMenu {
        func row(_ identity: Identity, _ name: String, _ subtitle: String, _ photo: URL?,
                 _ premium: Bool?) -> NSMenuItem {
            let item = ActionMenuItem(name, checked: account.identity == identity) {
                Task { await account.use(identity) }
            }
            item.subtitle = subtitle
            item.image = AvatarImages.image(photo, name: name)
            // macOS 27 hides menu item images unless the item asks to show them (`preferredImageVisibility`
            // `.visible`, 1). Asked by name: CI's Xcode 26 SDK doesn't declare it, and its build runs on macOS 27 too.
            if item.responds(to: NSSelectorFromString("setPreferredImageVisibility:")) {
                item.setValue(1, forKey: "preferredImageVisibility")
            }
            if let premium { item.badge = NSMenuItemBadge(string: premium ? "Premium" : "Free") }
            return item
        }
        let menu = NSMenu()
        for saved in account.accounts {
            if !menu.items.isEmpty { menu.addItem(.separator()) }
            menu.addItem(row(Identity(account: saved.id), saved.displayName, saved.handle ?? "Google account",
                             saved.photo, saved.isPremium))
            // Its channels under a header; Premium is the account's, so it shows once, on the account.
            if !saved.channels.isEmpty { menu.addItem(.sectionHeader(title: String(localized: "Brand Channels"))) }
            for channel in saved.channels {
                menu.addItem(row(Identity(account: saved.id, pageID: channel.pageID), channel.name,
                                 channel.handle ?? String(localized: "Brand channel"), channel.photo, nil))
            }
        }
        menu.addItem(.separator())
        menu.addItem(ActionMenuItem("Add Account…", handler: add))
        menu.addItem(ActionMenuItem("Manage Accounts…", handler: manage))
        menu.addItem(.separator())
        menu.addItem(ActionMenuItem("Settings…", handler: settings))
        if let current = account.current {
            menu.addItem(.separator())
            menu.addItem(ActionMenuItem("Sign Out of \(current.displayName)") { Task { await account.signOut() } })
        }
        return menu
    }
}

/// Where the account menu opens: the button's own AppKit view.
@MainActor
final class MenuAnchor {
    weak var view: NSView?
}

struct MenuAnchorView: NSViewRepresentable {
    let anchor: MenuAnchor

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        anchor.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) { anchor.view = view }
}

/// Account pictures for the menu, which shows only pictures already here: round, 24 pt, loaded as the accounts
/// change. Until one has loaded, the initial on the gradient.
@MainActor
enum AvatarImages {
    private static var loaded: [URL: NSImage] = [:]
    private static let size: CGFloat = 24

    static func load(for accounts: [SavedAccount]) async {
        let urls = accounts.flatMap { [$0.photo] + $0.channels.map(\.photo) }.compactMap(\.self)
        for url in urls where loaded[url] == nil {
            guard let (data, _) = try? await URLSession.shared.data(from: url.artwork(size: 96)),
                  let picture = NSImage(data: data) else { continue }
            loaded[url] = round(Image(nsImage: picture).resizable().scaledToFill())
        }
    }

    static func image(_ url: URL?, name: String) -> NSImage? {
        url.flatMap { loaded[$0] } ?? round(AvatarInitial(name: name, size: size))
    }

    private static func round(_ content: some View) -> NSImage? {
        let renderer = ImageRenderer(content: content.frame(width: size, height: size).clipShape(.circle))
        renderer.scale = NSScreen.main?.backingScaleFactor ?? 2
        return renderer.nsImage
    }
}

/// An account's picture in a circle; its initial on a purple gradient until the picture loads.
struct Avatar: View {
    let name: String?
    let photo: URL?
    var size: CGFloat = 36

    var body: some View {
        AsyncImage(url: photo?.artwork(size: 144)) { image in   // YouTube sends a small one
            image.resizable().scaledToFill()
        } placeholder: {
            AvatarInitial(name: name ?? "", size: size)
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .contentShape(.circle)
    }
}

/// An account's initial on the purple gradient: its picture until that loads.
struct AvatarInitial: View {
    let name: String
    let size: CGFloat

    var body: some View {
        LinearGradient(colors: [Color(red: 0.37, green: 0.36, blue: 0.9), Color(red: 0.75, green: 0.35, blue: 0.95)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                Text(name.first.map(String.init) ?? "")
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundStyle(.white)
            }
    }
}
