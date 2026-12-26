import SwiftUI

/// Where to search: everywhere, or a part of what's on this Mac or in the account.
struct SearchScopePicker: View {
    @Binding var context: SearchContext
    @Environment(Account.self) private var account
    /// Started from Liked Songs, they stay among the choices.
    @State private var offersLiked = false

    var body: some View {
        ViewThatFits(in: .horizontal) {
            picker.pickerStyle(.segmented).fixedSize()
            picker.pickerStyle(.menu).fixedSize()   // a narrow window, Up Next open
        }
        .onChange(of: context.scope, initial: true) { if context.scope == .liked { offersLiked = true } }
    }

    private var picker: some View {
        Picker("Scope", selection: $context.scope) {
            ForEach(scopes, id: \.self) { Text($0.label).tag($0) }
        }
        .labelsHidden()
    }

    private var scopes: [SearchScope] {
        var scopes: [SearchScope] = [.everywhere, .library, .downloads]
        if account.isSignedIn || context.scope == .history { scopes.append(.history) }
        if offersLiked || context.scope == .liked { scopes.append(.liked) }
        return scopes
    }
}
