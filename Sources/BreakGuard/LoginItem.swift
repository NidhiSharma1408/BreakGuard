import ServiceManagement

enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    /// Returns a message to show if macOS did not accept the change.
    static func set(_ enabled: Bool) -> String? {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            return "macOS could not change this setting: \(error.localizedDescription)"
        }
        if enabled && SMAppService.mainApp.status == .requiresApproval {
            return "Allow BreakGuard in System Settings > General > Login Items."
        }
        return nil
    }
}
