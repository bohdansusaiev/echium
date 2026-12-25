import SwiftUI
import YTMKit

/// Thumbs down, beside Like: the song playing is skipped at once, as YouTube Music does. Off while signed out.
struct DislikeToggle: View {
    let videoID: String?
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account

    var body: some View {
        let disliked = videoID.map(account.dislikedIDs.contains) ?? false
        Button(disliked ? "Remove Dislike" : "Dislike",
               systemImage: disliked ? "hand.thumbsdown.fill" : "hand.thumbsdown") {
            guard let videoID else { return }
            if !disliked, player.current?.videoID == videoID { player.next() }
            Task { await account.rate(videoID, disliked ? .indifferent : .dislike) }
        }
        .contentTransition(.symbolEffect(.replace))
        .help(disliked ? "Remove Dislike" : "Dislike and skip")
        .disabled(videoID == nil || !account.isSignedIn)
    }
}
