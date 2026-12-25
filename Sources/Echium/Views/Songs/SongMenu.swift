import AppKit
import SwiftUI
import YTMKit

/// A song's menu, on right-click and behind "…", in the design's order: queue it, start its radio,
/// like, dislike, add it to a playlist or download it, go to its artist or album, copy or share its link.
struct SongMenu: View {
    let track: Track
    var showsPlayNext = true
    var showsAddToQueue = true
    var showsRating = true
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads
    @Environment(\.playlistRowShaping) private var shaping

    var body: some View {
        if showsPlayNext {
            Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward", action: playNext)
        }
        if showsAddToQueue {
            Button("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward", action: addToQueue)
        }
        Button("Start Radio", systemImage: "dot.radiowaves.left.and.right", action: startRadio)
        Divider()
        if let shaping {
            PlaylistMoveItems(shaping: shaping)
            Divider()
        }
        if account.isSignedIn {
            if showsRating {
                let liked = account.likedIDs.contains(track.videoID)
                let disliked = account.dislikedIDs.contains(track.videoID)
                if liked {
                    Button("Remove from Liked Songs", systemImage: "hand.thumbsup.slash", action: toggleLike)
                } else if disliked {
                    Button("Remove Dislike", systemImage: "hand.thumbsdown.slash", action: removeDislike)
                } else {
                    Button("Like", systemImage: "hand.thumbsup", action: toggleLike)
                    Button("Dislike", systemImage: "hand.thumbsdown", action: dislike)
                }
            }
            LibraryMenu(item: .track(track))
            AddToPlaylistMenu(tracks: [track])
        }
        if track.isEpisode == true {
            let isPlayed = player.episodes.state(of: track) == .played
            Button(isPlayed ? "Mark as Unplayed" : "Mark as Played",
                   systemImage: isPlayed ? "circle" : "checkmark.circle") {
                player.episodes.mark(track, played: !isPlayed)
            }
        }
        let downloaded = downloads.contains(track.videoID)
        Button(downloaded ? "Remove Download" : "Download",
               systemImage: downloaded ? "trash" : "arrow.down.circle", action: toggleDownload)
        Divider()
        SongPageItems(track: track)
        Divider()
        Button("Copy Link", systemImage: "link", action: copyLink)
        ShareMenuItem(item: link)
        if let shaping {
            Divider()
            PlaylistRemoveItem(shaping: shaping)
        }
    }

    private var link: URL { URL(string: "https://music.youtube.com/watch?v=\(track.videoID)")! }

    private func playNext() { player.playNext([QueueItem(track)]) }
    private func addToQueue() { player.addToQueue([QueueItem(track)]) }
    private func startRadio() { Task { await player.playRadio(from: QueueItem(track)) } }

    private func toggleLike() {
        let liked = account.likedIDs.contains(track.videoID)
        Task { await account.setLiked(!liked, videoID: track.videoID) }
    }

    /// As YouTube Music does: a disliked song that's playing is skipped at once.
    private func dislike() {
        if player.current?.videoID == track.videoID { player.next() }
        Task { await account.rate(track.videoID, .dislike) }
    }

    private func removeDislike() {
        Task { await account.rate(track.videoID, .indifferent) }
    }

    private func toggleDownload() {
        if downloads.contains(track.videoID) {
            downloads.remove(videoID: track.videoID)
        } else {
            downloads.download(track)
        }
    }

    private func copyLink() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(link.absoluteString, forType: .string)
    }
}

/// A menu's Go to Artist (or Podcast) and Go to Album. Not in the Mini Player: it has no page to go to.
struct SongPageItems: View {
    let track: Track
    @Environment(\.page) private var page
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        if page != nil, let artist = track.artists.lazy.compactMap(\.browseID).first {
            let isShow = artist.hasPrefix("MPSP")
            Button(isShow ? "Go to Podcast" : "Go to Artist",
                   systemImage: isShow ? "mic" : "music.microphone") { open(.by(artist)) }
        }
        if page != nil, let album = track.album?.browseID {
            Button("Go to Album", systemImage: "square.stack") { open(.collection(album)) }
        }
    }

    /// Now Playing (its Related tab) steps aside for the page.
    private func open(_ target: SidebarItem) {
        showsNowPlaying?.wrappedValue = false
        page?.wrappedValue = target
    }
}
