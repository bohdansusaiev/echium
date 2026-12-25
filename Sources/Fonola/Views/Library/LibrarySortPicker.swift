import SwiftUI
import YTMKit

/// "Sort by [Recently saved ⌃⌄]": a library page's orders, YouTube Music's own, in a pop-up button.
struct LibrarySortPicker<Sort: Hashable>: View {
    let sorts: [Sort]
    let title: KeyPath<Sort, String>
    @Binding var selection: Sort?

    var body: some View {
        HStack(spacing: 10) {
            Text("Sort by")
                .fixedSize()
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)   // the picker's own label says it
            PopUpMenu(label: String(localized: "Sort by"), choices: sorts.map { $0[keyPath: title] },
                      picked: selection.flatMap(sorts.firstIndex)) { selection = sorts[$0] }
            .fixedSize()
        }
    }
}
