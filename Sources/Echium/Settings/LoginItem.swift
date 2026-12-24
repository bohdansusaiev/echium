import ServiceManagement

/// Settings › General › Open at login: Echium as a login item, as macOS has it, not as we last set it
/// (Login Items in System Settings can turn it off behind our back).
@MainActor @Observable
final class LoginItem {
    private(set) var status = SMAppService.mainApp.status
    /// Why the last change didn't take: an unbundled or unsigned build can't be a login item.
    private(set) var problem: String?

    /// On once registered, also while macOS waits for the user's OK in Login Items.
    var isOn: Bool {
        get { status == .enabled || status == .requiresApproval }
        set {
            problem = nil
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                problem = "macOS didn't take the change: \(error.localizedDescription)"
            }
            refresh()
        }
    }

    var caption: String {
        if let problem { return problem }
        if status == .requiresApproval { return "Allow Echium in System Settings › General › Login Items." }
        return "Echium starts in the menu bar when you turn on your Mac."
    }

    func refresh() {
        status = SMAppService.mainApp.status
    }
}
