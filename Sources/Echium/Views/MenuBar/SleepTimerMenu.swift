import SwiftUI

/// The sleep timer from the menu bar panel: a length to pause after, counting down once set.
struct SleepTimerMenu: View {
    @Environment(SleepTimer.self) private var timer

    var body: some View {
        Menu {
            SleepTimerPicker(timer: timer).pickerStyle(.inline).labelsHidden()
        } label: {
            MenuRowLabel(title: "Sleep timer") {
                if let ends = timer.ends {
                    // `ends` passes a moment before the timer fires (longer after sleep): a range
                    // running backwards would trap.
                    let now = Date.now
                    Text(timerInterval: now...max(now, ends), countsDown: true).monospacedDigit()
                } else {
                    Text("Off")
                }
                Image(systemName: "chevron.right").font(.caption2.weight(.semibold)).accessibilityHidden(true)
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
    }
}

/// The lengths to choose from: the panel's, the player's ⋯ and the Controls menu's.
struct SleepTimerPicker: View {
    @Bindable var timer: SleepTimer

    var body: some View {
        Picker("Sleep Timer", systemImage: "moon.zzz", selection: $timer.minutes) {
            Text("Off").tag(0)
            ForEach(SleepTimer.choices, id: \.self) { minutes in
                Text(Duration.seconds(minutes * 60), format: .units(allowed: [.hours, .minutes], width: .wide))
                    .tag(minutes)
            }
        }
    }
}
