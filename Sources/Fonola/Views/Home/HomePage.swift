import SwiftUI

/// Home: the search field, always at the top; under it Home's shelves, or what was searched for (`SearchView`).
struct HomePage: View {
    let owner: HomeFeed.Owner
    @Binding var query: String
    /// What the results are for; nil on Home itself.
    let submitted: String?
    @Binding var context: SearchContext
    /// Changed to put the cursor in the field.
    let focusRequest: Int
    let search: () -> Void
    /// Back to Home itself.
    let close: () -> Void
    /// The cursor leaves the field, for the page.
    let leaveField: () -> Void
    @Environment(Account.self) private var account

    var body: some View {
        SearchablePage(query: $query, submitted: submitted, context: $context, focusRequest: focusRequest,
                       search: search, close: close, leaveField: leaveField) {
            ZStack {   // not a Group, whose bar would be another one, without the cursor, for each of the two
                if let submitted {
                    SearchView(query: submitted, context: $context).id(submitted)
                        .environment(\.foundBySearch, account.searches)
                        .transition(.identity)
                } else {
                    // Signing in or out, or another account, reloads Home, as does Restricted Mode.
                    HomeView(owner: owner, feed: account.library.homeFeed(of: owner)).id(owner)
                        .transition(.identity)
                }
            }
        }
    }
}
