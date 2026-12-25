import SwiftUI
import YTMKit

/// Thumbs down, beside Like: the song plays on. Off while signed out.
struct DislikeToggle: View {
    let videoID: String?
    @Environment(Account.self) private var account

    var body: some View {
        let disliked = videoID.map(account.dislikedIDs.contains) ?? false
        Button(disliked ? "Remove Dislike" : "Dislike",
               systemImage: disliked ? "hand.thumbsdown.fill" : "hand.thumbsdown") {
            guard let videoID else { return }
            Task { await account.rate(videoID, disliked ? .indifferent : .dislike) }
        }
        .contentTransition(.symbolEffect(.replace))
        .help(disliked ? "Remove Dislike" : "Dislike")
        .disabled(videoID == nil || !account.isSignedIn)
    }
}
