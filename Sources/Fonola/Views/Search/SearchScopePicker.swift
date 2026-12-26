import SwiftUI

/// "Search in [Everywhere ⌃⌄]": everywhere, or a part of what's on this Mac or in the account. At the end of its row,
/// as Sort by is on a library page.
struct SearchScopePicker: View {
    @Binding var context: SearchContext
    @Environment(Account.self) private var account
    /// Started from Liked Songs, they stay among the choices.
    @State private var offersLiked = false

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                Text("Search in")
                    .fixedSize()
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)   // the menu's own label says it
                menu
            }
            menu   // a narrow window, Up Next open
        }
        .onChange(of: context.scope, initial: true) { if context.scope == .liked { offersLiked = true } }
    }

    private var menu: some View {
        let scopes = scopes
        return PopUpMenu(label: String(localized: "Search in"), choices: scopes.map(\.label),
                         picked: scopes.firstIndex(of: context.scope)) { context.scope = scopes[$0] }
            .fixedSize()
    }

    private var scopes: [SearchScope] {
        var scopes: [SearchScope] = [.everywhere, .library, .downloads]
        if account.isSignedIn || context.scope == .history { scopes.append(.history) }
        if offersLiked || context.scope == .liked { scopes.append(.liked) }
        return scopes
    }
}
