import SwiftUI

/// New Playlist as a square among the playlists' covers, the last of them: as large as one, in the app's color.
struct NewPlaylistCard: View {
    let make: () -> Void

    var body: some View {
        Button(action: make) {
            VStack(alignment: .leading, spacing: 5) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(.tint.opacity(0.16))
                    .aspectRatio(1, contentMode: .fit)
                    .overlay { Image(systemName: "plus").font(.system(size: 32)).foregroundStyle(.tint) }
                Text("New Playlist").fontWeight(.semibold).lineLimit(1)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .pointingHand()
        .modifier(CardHover())
    }
}
