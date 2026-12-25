import SwiftUI

extension EnvironmentValues {
    /// 0 to 1 as Now Playing comes, and back as it goes.
    @Entry var arrival = 1.0
}

extension AnyTransition {
    /// Now Playing fades around its cover, which stays solid as it flies: fading as a whole, the title and the page
    /// showed through the cover.
    static func nowPlaying(reduceMotion: Bool) -> AnyTransition {
        let around = AnyTransition.modifier(active: Arrival(by: 0), identity: Arrival(by: 1))
        return (reduceMotion ? .opacity : around).animation(.easeOut(duration: 0.2))
    }
}

private struct Arrival: ViewModifier {
    let by: Double
    func body(content: Content) -> some View {
        // The opacity looks the same at both ends: it keeps what's leaving until the fades inside are over.
        content.environment(\.arrival, by).opacity(0.999 + 0.001 * by)
    }
}

/// One of Now Playing's parts that fade in and out around the cover.
struct FadesAroundCover: ViewModifier {
    @Environment(\.arrival) private var arrival
    func body(content: Content) -> some View { content.opacity(arrival) }
}
