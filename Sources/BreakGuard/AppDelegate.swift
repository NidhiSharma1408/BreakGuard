import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private var overlay: OverlayController!
    private var status: StatusItemController!
    private var events: SystemEvents!
    private var window: NSWindow!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMenu()
        window = makeWindow()
        overlay = OverlayController(model: model)
        status = StatusItemController(model: model) { [weak self] in self?.showWindow() }
        events = SystemEvents(model: model)
        model.onUpdate = { [weak self] in
            self?.overlay.update()
            self?.status.update()
        }
        // Stay out of the way when opened automatically at login.
        if !launchedAtLogin { showWindow() }
        model.run()
        #if DEBUG
        SelfTest.startIfRequested(model: model, window: window)
        #endif
    }

    private var launchedAtLogin: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == kAEOpenApplication else { return false }
        return event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    func showWindow() {
        guard model.engine.phase != .onBreak else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Never hold up a logout, restart or shutdown: those carry a reason.
        let event = NSAppleEventManager.shared().currentAppleEvent
        let isSystemQuit = event?.attributeDescriptor(forKeyword: kAEQuitReason) != nil
        if model.engine.isEnforcing && !isSystemQuit {
            NSSound.beep()
            return .terminateCancel
        }
        return .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.tick()
        model.save()
    }

    private func makeWindow() -> NSWindow {
        let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable],
                         backing: .buffered, defer: false)
        w.title = "BreakGuard"
        w.isReleasedWhenClosed = false
        w.contentViewController = NSHostingController(rootView: MainView(model: model))
        w.center()
        return w
    }

    private func makeMenu() -> NSMenu {
        let main = NSMenu()
        func add(_ title: String, _ items: [(String, Selector, String)?]) {
            let menu = NSMenu(title: title)
            for item in items {
                if let (name, action, key) = item {
                    menu.addItem(withTitle: name, action: action, keyEquivalent: key)
                } else {
                    menu.addItem(.separator())
                }
            }
            let holder = NSMenuItem()
            holder.submenu = menu
            main.addItem(holder)
        }
        add("BreakGuard", [
            ("About BreakGuard", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""), nil,
            ("Hide BreakGuard", #selector(NSApplication.hide(_:)), "h"), nil,
            ("Quit BreakGuard", #selector(NSApplication.terminate(_:)), "q"),
        ])
        add("Window", [
            ("Close", #selector(NSWindow.performClose(_:)), "w"),
            ("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
        ])
        return main
    }
}
