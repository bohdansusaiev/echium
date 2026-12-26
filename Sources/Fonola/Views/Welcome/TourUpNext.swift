import SwiftUI

/// "Keep it playing": the pointer opens Up Next with the player's button and drags a song up in it, the Mini Player
/// beside the window.
struct TourUpNext: View {
    @State private var isOpen = false
    /// The last song has been dragged to the top.
    @State private var isMoved = false
    @State private var isLifted = false
    @State private var isDown = false
    @State private var pointer = Self.idle
    @Environment(\.tourMoves) private var moves
    @Environment(\.colorScheme) private var colorScheme

    private static let window = CGRect(x: 44, y: 18, width: 566, height: 274)
    private static let panel: CGFloat = 236, row: CGFloat = 42
    // Where the pointer goes, in the scene.
    private static let idle = CGPoint(x: 330, y: 150)
    private static let button = CGPoint(x: 570, y: 252), buttonBeside = CGPoint(x: 334, y: 252)
    private static let grip = CGPoint(x: 588, y: 263), gripMoved = CGPoint(x: 588, y: 137)

    private struct Song {
        let cover: TourCover, title: String, artist: String
    }

    private static let songs = [
        Song(cover: .djo, title: "End of Beginning", artist: "Djo"),
        Song(cover: .lowRoar, title: "Don’t Be So Serious", artist: "Low Roar"),
        Song(cover: .weeknd, title: "Save Your Tears", artist: "The Weeknd"),
        Song(cover: .astronaut, title: "Astronaut In The Ocean", artist: "Masked Wolf")
    ]

    var body: some View {
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                upNext.offset(x: Self.window.width - (isOpen ? Self.panel : 0))
                bar.offset(x: 14, y: Self.window.height - 72)
            }
            .modifier(TourWindow(size: Self.window.size))
            .offset(x: Self.window.minX, y: Self.window.minY)
            miniPlayer.offset(x: 20, y: 36)
            if moves { TourPointer(place: pointer, isDown: isDown) }
        }
        .frame(width: WelcomeTour.size.width, height: WelcomeTour.sceneHeight, alignment: .topLeading)
        .modifier(TourScript(steps: script) { (isOpen, isMoved, isLifted, isDown) = (true, false, false, false) })
    }

    private var script: [TourScript.Step] {
        [
            .init(0) {
                withAnimation(.smooth(duration: 0.4)) { (isOpen, isMoved, isLifted) = (false, false, false) }
                go(to: Self.idle)
            },
            .init(0.9) { go(to: Self.button) },
            .init(0.85) { press(true) },
            .init(0.13) { press(false); withAnimation(.smooth(duration: 0.5)) { isOpen = true } },
            .init(1) { go(to: Self.grip) },
            .init(0.85) { press(true); withAnimation(.snappy(duration: 0.2)) { isLifted = true } },
            .init(0.2) {
                withAnimation(.smooth(duration: 0.6)) { isMoved = true }
                withAnimation(.smooth(duration: 0.6)) { pointer = Self.gripMoved }
            },
            .init(0.85) { press(false); withAnimation(.snappy(duration: 0.25)) { isLifted = false } },
            .init(1.5) { go(to: Self.buttonBeside) },
            .init(0.85) { press(true) },
            .init(0.13) { press(false); withAnimation(.smooth(duration: 0.5)) { isOpen = false } },
            .init(1.1) {}
        ]
    }

    private func go(to place: CGPoint) { withAnimation(.smooth(duration: 0.75)) { pointer = place } }
    private func press(_ down: Bool) { withAnimation(.easeOut(duration: 0.12)) { isDown = down } }

    // MARK: The window

    private var bar: some View {
        HStack(spacing: 10) {
            TourArtwork(cover: .machinarium, size: 36, radius: 4)
            TourNames(title: "The Bottom", detail: "Tomáš Dvořák")
            Spacer(minLength: 0)
            Image(systemName: "backward.fill")
            Image(systemName: "pause.fill")
            Image(systemName: "forward.fill")
            Image(systemName: "list.bullet")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(isOpen ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                .frame(width: 32, height: 32)
                .background { TourRing() }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 10)
        .frame(width: Self.window.width - 28 - (isOpen ? Self.panel : 0), height: 60)
        .modifier(TourGlass(radius: 18))
    }

    private var upNext: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                TourNames(title: "Up Next", detail: "From Liked Songs", size: 13)
                Spacer()
                Text("Clear").font(.system(size: 12, weight: .medium)).foregroundStyle(.tint)
            }
            .padding(.horizontal, 8)
            .frame(height: 34)
            .padding(.bottom, 7)
            song(.machinarium, "The Bottom", "Tomáš Dvořák", isPlaying: true).padding(.bottom, 3)
            ForEach(Self.songs.indices, id: \.self) { index in
                let song = Self.songs[index], isLast = index == Self.songs.count - 1
                self.song(song.cover, song.title, song.artist, isLifted: isLast && isLifted)
                    .offset(y: isMoved ? (isLast ? -3 * Self.row : Self.row) : 0)
                    .zIndex(isLast ? 1 : 0)
            }
        }
        .padding(.horizontal, 9)
        .padding(.top, 12)
        .frame(width: Self.panel, height: Self.window.height, alignment: .top)
        .background(colorScheme == .dark ? Color(red: 0.125, green: 0.125, blue: 0.157).opacity(0.94)
                                         : Color(red: 0.98, green: 0.98, blue: 0.99).opacity(0.94))
        .overlay(alignment: .leading) { Rectangle().fill(.separator).frame(width: 0.5) }
    }

    private func song(_ cover: TourCover, _ title: String, _ artist: String, isPlaying: Bool = false,
                      isLifted: Bool = false) -> some View {
        HStack(spacing: 9) {
            TourArtwork(cover: cover, size: 30, radius: 6)
            TourNames(title: title, detail: artist, weight: isPlaying ? .semibold : .medium)
            Spacer(minLength: 0)
            if isPlaying {
                Image(systemName: "waveform").foregroundStyle(.tint)
            } else {
                Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
            }
        }
        .font(.system(size: 12))
        .padding(.horizontal, 8)
        .frame(height: Self.row)
        .background {
            let shape = RoundedRectangle(cornerRadius: 13)
            if isPlaying { shape.fill(PlayingRow()) }
            shape.fill(colorScheme == .dark ? Color(red: 0.23, green: 0.22, blue: 0.29) : .white)
                .opacity(isLifted ? 1 : 0)
                .shadow(color: .black.opacity(isLifted ? 0.28 : 0), radius: 10, y: 6)
        }
    }

    // MARK: The Mini Player

    private var miniPlayer: some View {
        TourArtwork(cover: .machinarium, size: 158, radius: 16)
            .overlay(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: "The Bottom").font(.system(size: 12, weight: .semibold))
                    Text(verbatim: "Tomáš Dvořák").font(.system(size: 11)).opacity(0.8)
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.35))
                        Capsule().fill(.white).frame(width: 45)
                    }
                    .frame(height: 3)
                    .padding(.vertical, 7)
                    HStack(spacing: 20) {
                        Image(systemName: "backward.fill")
                        Image(systemName: "pause.fill").font(.system(size: 16))
                        Image(systemName: "forward.fill")
                    }
                    .font(.system(size: 12))
                    .frame(maxWidth: .infinity)
                }
                .foregroundStyle(.white)
                .padding(EdgeInsets(top: 34, leading: 12, bottom: 10, trailing: 12))
                .background(LinearGradient(colors: [.clear, Color(red: 0.06, green: 0.03, blue: 0.02).opacity(0.8)],
                                           startPoint: .top, endPoint: .bottom))
            }
            .clipShape(.rect(cornerRadius: 16))
            .compositingGroup()
            .shadow(color: .black.opacity(0.4), radius: 18, y: 12)
    }
}

/// Around the button the words are about: a ring that goes out from it, again and again.
private struct TourRing: View {
    @Environment(\.tourMoves) private var moves

    var body: some View {
        if moves {
            Circle().stroke(.tint, lineWidth: 2.5)
                .phaseAnimator([false, true]) { ring, isOut in
                    ring.scaleEffect(isOut ? 1.4 : 0.92).opacity(isOut ? 0 : 1)
                } animation: { isOut in
                    isOut ? .easeOut(duration: 1.5) : .linear(duration: 0.01)
                }
        } else {
            Circle().stroke(.tint, lineWidth: 2.5)
        }
    }
}
