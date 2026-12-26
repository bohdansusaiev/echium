import SwiftUI
import YTMKit

extension EnvironmentValues {
    /// The album, playlist or artist a page plays from, for Recently played; nil where songs play on their own.
    @Entry var playOrigin: ShelfItem?
    /// On the results page: where what's opened or played there goes.
    @Entry var foundBySearch: RecentSearches?
}
