import AVFoundation
import Foundation
import Testing
import YTMKit
@testable import Fonola

/// Podcasts go on from where they were left, and play at a speed of their own.
@MainActor struct PodcastTests {
    private func episode(_ id: String, minutes: Double = 50, heard: Double? = nil) -> Track {
        var track = Track(videoID: id, title: id, artists: [BrowseLink(name: "Night Shift", browseID: nil)], album: nil,
                          duration: minutes * 60, thumbnails: [], isExplicit: false)
        track.isEpisode = true
        track.playedFraction = heard
        return track
    }

    @Test func howFarAnEpisodeWasHeard() {
        let progress = EpisodeProgress(), rain = episode("rain")
        #expect(progress.state(of: rain) == .new)
        progress.note(QueueItem(rain), at: 3, of: 3000)
        #expect(progress.state(of: rain) == .new, "opened, not listened to")
        progress.note(QueueItem(rain), at: 1500, of: 3000)
        #expect(progress.state(of: rain) == .started(fraction: 0.5, left: 1500))
        #expect(progress.resumePoint(of: QueueItem(rain)) == 1500)
        #expect(progress.inProgress.map(\.videoID) == ["rain"])
        progress.note(QueueItem(rain), at: 2980, of: 3000)
        #expect(progress.state(of: rain) == .played && progress.inProgress.isEmpty)
        #expect(progress.resumePoint(of: QueueItem(rain)) == 0, "again, from the start")
        progress.mark(rain, played: false)
        #expect(progress.state(of: rain) == .new)

        var song = QueueItem(rain)
        song.isEpisode = nil
        song.videoID = "song"
        progress.note(song, at: 1500, of: 3000)
        #expect(progress.heard["song"] == nil && progress.resumePoint(of: song) == 0, "songs start at the start")
    }

    /// Heard on a phone: YouTube Music's own word for it, until it's played here.
    @Test func heardElsewhere() {
        let progress = EpisodeProgress(), rain = episode("rain", heard: 0.4)
        #expect(progress.state(of: rain) == .started(fraction: 0.4, left: 1800))
        #expect(progress.resumePoint(of: QueueItem(rain)) == 1200)
        #expect(progress.state(of: episode("done", heard: 1)) == .played)
        #expect(progress.resumePoint(of: QueueItem(episode("done", heard: 1))) == 0)
        progress.note(QueueItem(rain), at: 600, of: 3000)
        #expect(progress.resumePoint(of: QueueItem(rain)) == 600)
    }

    @Test func keptPerAccountAndForgottenWithIt() throws {
        let database = try AppDatabase(), progress = EpisodeProgress()
        progress.load(from: database)
        progress.scope(to: "me")
        progress.note(QueueItem(episode("rain")), at: 1500, of: 3000)
        let reopened = EpisodeProgress()
        reopened.load(from: database)
        reopened.scope(to: "me")
        #expect(reopened.resumePoint(of: QueueItem(episode("rain"))) == 1500)
        #expect(reopened.inProgress.first?.title == "rain")
        reopened.scope(to: "someone else")
        #expect(reopened.heard.isEmpty)
        try database.forgetRecents(of: ["me"])
        reopened.scope(to: "me")
        #expect(reopened.heard.isEmpty, "signed out of: nothing of it stays")
    }

    @Test func theOldestAreLetGo() throws {
        let database = try AppDatabase()
        for n in 0..<5 {
            try database.saveEpisode(.init(track: episode("e\(n)"), seconds: 60, duration: 3000, isPlayed: false,
                                           at: Date(timeIntervalSince1970: Double(n))), for: "me", keeping: 3)
        }
        #expect(Set(try database.episodes(for: "me").map(\.track.videoID)) == ["e2", "e3", "e4"])
    }

    // MARK: On real decks

    @Test func itGoesOnFromWhereItWasLeft() async throws {
        let player = try await player()
        player.play([item("rain"), item("song", isEpisode: false)])
        try await wait { player.duration > 0 && player.position > 0 }
        player.skip(by: 30)
        try await wait { player.position > 30 }
        player.next()   // to a song, and back
        try await wait { player.current?.videoID == "song" && player.position > 0 && player.position < 5 }
        let left = try #require(player.episodes.heard["rain"]).seconds
        #expect(left >= 30 && left < 40)
        player.play([item("rain")])
        try await wait { player.current?.videoID == "rain" && player.position > left - 1 }
        player.skip(by: -15)
        #expect(player.position < 30 && player.position > 10)
        player.togglePlay()
        #expect(try #require(player.episodes.heard["rain"]).seconds < 30, "kept as it's paused")
    }

    /// The next one waits on its deck at its own place, and picking up there needs no loading.
    @Test func theNextEpisodeGoesOnFromItsPlaceToo() async throws {
        let player = try await player()
        player.episodes.note(item("clock"), at: 40, of: 60)
        player.play([item("rain"), item("clock")])
        try await wait { isReady(player) && player.position > 0 }
        player.next()
        try await wait { player.current?.videoID == "clock" && player.position > 1 }
        #expect(player.position >= 39 && player.position < 50)
    }

    @Test func itsSpeedIsItsOwn() async throws {
        let player = try await player()
        player.sound = SoundSettings()
        defer { player.sound = SoundSettings() }
        player.play([item("song", isEpisode: false), item("rain")])
        try await wait { player.position > 0 && isReady(player) }
        player.next()
        try await wait { player.current?.videoID == "rain" && player.position > 0 }
        player.speed = 1.5
        #expect(player.sound.speed == 1 && player.sound.episodeSpeed == 1.5)
        #expect(player.decks.contains { $0.rate == 1.5 })
        player.play([item("song", isEpisode: false)])
        try await wait { player.current?.videoID == "song" && player.position > 0 }
        #expect(player.speed == 1 && player.decks.allSatisfy { $0.rate == 0 || $0.rate == 1 })
    }

    @Test func skippingPastTheEndIsTheNextOne() async throws {
        let player = try await player()
        player.play([item("rain"), item("clock")])
        try await wait { player.duration > 0 && player.position > 0 }
        player.skip(by: -15)
        #expect(player.position == 0)
        player.skip(by: 59)
        player.skip(by: 30)
        try await wait { player.current?.videoID == "clock" }
        #expect(player.episodes.state(of: episode("rain", minutes: 1)) == .played)
    }

    private func item(_ id: String, isEpisode: Bool = true) -> QueueItem {
        var item = QueueItem(videoID: id, title: id, artist: "Night Shift")
        item.isEpisode = isEpisode ? true : nil
        item.duration = 60
        return item
    }

    private func player() async throws -> Player {
        let file = try await silence(seconds: 60)
        let player = Player(resolve: { _ in .local(file, duration: 60, loudnessDb: nil) })
        player.volume = 0
        return player
    }

    /// The next one waits on the other deck.
    private func isReady(_ player: Player) -> Bool { player.decks.allSatisfy { $0.currentItem != nil } }

    private func wait(for done: () -> Bool) async throws {
        for _ in 0..<300 where !done() { try await Task.sleep(for: .milliseconds(20)) }
        try #require(done())
    }
}
