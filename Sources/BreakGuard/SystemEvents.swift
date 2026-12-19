import AppKit

/// Tracks whether the user can be at the screen. Actual sleep time is measured
/// from the clocks, so nothing here needs to run at the moment of sleeping.
final class SystemEvents {
    private enum Reason: Hashable { case locked, displayAsleep, switchedUser }

    private var reasons: Set<Reason> = []
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    init(model: AppModel) {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()

        func track(_ center: NotificationCenter, _ name: Notification.Name, _ reason: Reason, _ on: Bool) {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self, weak model] _ in
                guard let self, let model else { return }
                if on { self.reasons.insert(reason) } else { self.reasons.remove(reason) }
                model.isAway = !self.reasons.isEmpty
            }
            observers.append((center, token))
        }
        track(distributed, .init("com.apple.screenIsLocked"), .locked, true)
        track(distributed, .init("com.apple.screenIsUnlocked"), .locked, false)
        track(workspace, NSWorkspace.screensDidSleepNotification, .displayAsleep, true)
        track(workspace, NSWorkspace.screensDidWakeNotification, .displayAsleep, false)
        track(workspace, NSWorkspace.sessionDidResignActiveNotification, .switchedUser, true)
        track(workspace, NSWorkspace.sessionDidBecomeActiveNotification, .switchedUser, false)

        // Save before sleeping, and refresh immediately on waking.
        observers.append((workspace, workspace.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak model] _ in
                model?.tick()
                model?.save()
            }))
        observers.append((workspace, workspace.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak model] _ in
                model?.tick()
            }))
    }

    deinit { observers.forEach { $0.removeObserver($1) } }
}
