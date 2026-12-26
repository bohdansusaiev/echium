import SwiftUI

/// "Bring in your music": the pointer signs in, and the playlists and covers come out of the account to their places.
struct TourLibrary: View {
    @State private var isSignedIn = false
    /// The covers are in their places, not at the account's button.
    @State private var isHome = false
    @State private var isDown = false
    @State private var showsPointer = true
    @State private var pointer = Self.idle
    @Environment(\.tourMoves) private var moves
    @Environment(\.colorScheme) private var colorScheme

    private static let window = CGRect(x: 40, y: 18, width: 560, height: 274)
    private static let sidebar: CGFloat = 158, cover: CGFloat = 83, gap: CGFloat = 12
    /// Where the covers are, and the account's button they come from, in the window.
    private static let covers = CGPoint(x: 176, y: 47), account = CGPoint(x: 27, y: 247)
    private static let idle = CGPoint(x: 330, y: 210)

    var body: some View {
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                Text("Made for you").font(.system(size: 17, weight: .bold)).offset(x: Self.covers.x, y: 15)
                places
                side
                flying
            }
            .modifier(TourWindow(size: Self.window.size))
            .offset(x: Self.window.minX, y: Self.window.minY)
            if moves { TourPointer(place: pointer, isDown: isDown).opacity(showsPointer ? 1 : 0) }
        }
        .frame(width: WelcomeTour.size.width, height: WelcomeTour.sceneHeight, alignment: .topLeading)
        .modifier(TourScript(steps: script) { (isSignedIn, isHome) = (true, true) })
    }

    private var script: [TourScript.Step] {
        [
            .init(0) { withAnimation(.easeOut(duration: 0.35)) { isSignedIn = false } },
            .init(0.4) {   // out of sight, back to where they come from
                isHome = false
                pointer = Self.idle
                withAnimation(.easeOut(duration: 0.3)) { showsPointer = true }
            },
            .init(0.5) {
                withAnimation(.smooth(duration: 0.75)) {
                    pointer = CGPoint(x: Self.window.minX + Self.account.x + 6,
                                      y: Self.window.minY + Self.account.y + 3)
                }
            },
            .init(0.85) { withAnimation(.easeOut(duration: 0.12)) { isDown = true } },
            .init(0.13) {
                withAnimation(.easeOut(duration: 0.12)) { isDown = false }
                withAnimation(.smooth(duration: 0.4)) { isSignedIn = true }
                isHome = true   // each cover has its own animation for it
            },
            .init(0.8) { withAnimation(.easeOut(duration: 0.3)) { showsPointer = false } },
            .init(5) {}
        ]
    }

    // MARK: Covers

    private func place(_ index: Int) -> CGPoint {
        CGPoint(x: Self.covers.x + CGFloat(index % 4) * (Self.cover + Self.gap),
                y: Self.covers.y + CGFloat(index / 4) * (Self.cover + Self.gap))
    }

    /// Before anything's in them.
    private var places: some View {
        ForEach(TourCover.allCases.indices, id: \.self) { index in
            RoundedRectangle(cornerRadius: 9).fill(.fill.tertiary)
                .frame(width: Self.cover, height: Self.cover)
                .offset(x: place(index).x, y: place(index).y)
        }
    }

    private var flying: some View {
        ForEach(Array(TourCover.allCases.enumerated()), id: \.element) { index, cover in
            let home = place(index)
            let start = CGPoint(x: Self.account.x - Self.cover / 2, y: Self.account.y - Self.cover / 2)
            let delay = 0.1 + Double(index) * 0.07
            TourArtwork(cover: cover, size: Self.cover, radius: 9)
                .shadow(color: .black.opacity(0.22), radius: 7, y: 4)
                .scaleEffect(isHome ? 1 : 0.2)
                .offset(x: isHome ? home.x : start.x, y: isHome ? home.y : start.y)
                .animation(isHome && moves ? .spring(duration: 0.75, bounce: 0.12).delay(delay) : nil, value: isHome)
                .opacity(isSignedIn ? 1 : 0)
                .animation(isSignedIn && moves ? .easeOut(duration: 0.25).delay(delay) : .easeOut(duration: 0.3),
                           value: isSignedIn)
        }
    }

    // MARK: Sidebar

    private var side: some View {
        VStack(alignment: .leading, spacing: 0) {
            row("house", "Home")
            row(SidebarIcon.compass, "Explore")
            heading("Library")
            row("hand.thumbsup", "Liked Songs").modifier(Arrives(isHere: isSignedIn, order: 0))
            row("clock.arrow.circlepath", "History").modifier(Arrives(isHere: isSignedIn, order: 1))
            heading("Playlists").modifier(Arrives(isHere: isSignedIn, order: 2))
            row("music.note.list", "Night Drive").modifier(Arrives(isHere: isSignedIn, order: 3))
            row("music.note.list", "Deep Focus").modifier(Arrives(isHere: isSignedIn, order: 4))
            row("music.note.list", "Gym").modifier(Arrives(isHere: isSignedIn, order: 5))
            Spacer(minLength: 0)
            accountRow
        }
        .padding(EdgeInsets(top: 12, leading: 9, bottom: 9, trailing: 9))
        .frame(width: Self.sidebar, height: Self.window.height, alignment: .topLeading)
        .background(colorScheme == .dark ? Color(red: 0.125, green: 0.125, blue: 0.157).opacity(0.85)
                                         : Color(red: 0.98, green: 0.98, blue: 0.99).opacity(0.8))
        .overlay(alignment: .trailing) { Rectangle().fill(.separator).frame(width: 0.5) }
    }

    private func row(_ icon: String, _ title: LocalizedStringKey) -> some View {
        HStack(spacing: 8) {
            Group {
                if icon == SidebarIcon.compass {
                    Compass().fill(style: FillStyle(eoFill: true)).frame(width: 13, height: 13)
                } else {
                    Image(systemName: icon)
                }
            }
            .foregroundStyle(.tint)
            .frame(width: 14)
            Text(title)
        }
        .font(.system(size: 11.5))
        .padding(.horizontal, 8)
        .frame(height: 24)
    }

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            .padding(.leading, 8)
            .frame(height: 23, alignment: .bottom)
            .padding(.bottom, 2)
    }

    private var accountRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "person.fill")
                .font(.system(size: 11))
                .foregroundStyle(isSignedIn ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                .frame(width: 24, height: 24)
                .background {
                    Circle().fill(.fill.secondary)
                    Circle().fill(LinearGradient(colors: [Color(red: 0.45, green: 0.35, blue: 0.93),
                                                          Color(red: 1, green: 0.62, blue: 0.48)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                        .opacity(isSignedIn ? 1 : 0)
                }
                .scaleEffect(isSignedIn ? 1.08 : 1)
            ZStack(alignment: .leading) {
                // One goes before the other comes: they'd be read through each other.
                Text("Sign In").opacity(isSignedIn ? 0 : 1)
                    .animation(.easeOut(duration: 0.12).delay(isSignedIn ? 0 : 0.12), value: isSignedIn)
                Text("You").opacity(isSignedIn ? 1 : 0)
                    .animation(.easeOut(duration: 0.12).delay(isSignedIn ? 0.12 : 0), value: isSignedIn)
            }
            .font(.system(size: 11.5, weight: .medium))
        }
        .padding(.horizontal, 6)
        .frame(height: 36)
    }
}

/// A row of the sidebar that slides in after the one above it.
private struct Arrives: ViewModifier {
    let isHere: Bool
    let order: Int
    @Environment(\.tourMoves) private var moves

    func body(content: Content) -> some View {
        content
            .opacity(isHere ? 1 : 0)
            .offset(x: isHere ? 0 : -14)
            .animation(isHere && moves ? .smooth(duration: 0.45).delay(0.1 + Double(order) * 0.08)
                                       : .easeOut(duration: 0.3), value: isHere)
    }
}
