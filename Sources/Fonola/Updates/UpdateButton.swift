import SwiftUI

/// A newer Fonola, in the main window for as long as there's one: a row over the account in the sidebar; a round button
/// over the page while the sidebar's hidden. It opens the update window.
struct UpdateButton: View {
    let isRow: Bool
    /// None in tests' windows.
    @Environment(UpdateChecker.self) private var updates: UpdateChecker?
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if let release = updates?.available {
            if isRow {
                Button(action: show) {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.down.circle").frame(width: 21).accessibilityHidden(true)
                        Text("Update to \(release.version)").fontWeight(.semibold).lineLimit(1)
                    }
                    .foregroundStyle(.tint)
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    .background(.tint.opacity(0.16), in: .rect(cornerRadius: 10))
                    .contentShape(.rect)
                }
                .buttonStyle(RowButtonStyle())
            } else {
                Button("Update to \(release.version)", systemImage: "arrow.down.circle", action: show)
                    .buttonStyle(GlyphButtonStyle(size: 36, onGlass: true))
                    .foregroundStyle(.tint)
                    .help("Fonola \(release.version) is available")
            }
        }
    }

    private func show() { UpdateWindow.show(openWindow) }
}
