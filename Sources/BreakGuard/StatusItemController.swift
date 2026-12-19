import AppKit
import BreakGuardCore

/// The menu bar countdown.
final class StatusItemController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let model: AppModel
    private let showWindow: () -> Void

    init(model: AppModel, showWindow: @escaping () -> Void) {
        self.model = model
        self.showWindow = showWindow
        super.init()
        item.button?.imagePosition = .imageLeading
        item.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        update()
    }

    func update() {
        let running = model.engine.phase == .working || model.engine.phase == .onBreak
        let title = running ? " " + model.countdown : ""
        let symbol = running ? "cup.and.saucer.fill" : "pause.circle"
        guard let button = item.button else { return }
        if button.title != title { button.title = title }
        if button.image?.name() != symbol {
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "BreakGuard")
            image?.isTemplate = true
            image?.setName(symbol)
            button.image = image
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let engine = model.engine
        let status: String
        switch engine.phase {
        case .idle: status = "Not started"
        case .paused: status = "Paused"
        case .onBreak: status = "On a break"
        case .working: status = engine.pausePending ? "Pausing after the next break" : "Next break in \(model.countdown)"
        }
        menu.addItem(withTitle: status, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        let toggle: String
        switch engine.phase {
        case .idle: toggle = "Start"
        case .paused: toggle = "Continue"
        default: toggle = engine.pausePending ? "Cancel Pause" : "Pause After This Cycle"
        }
        menu.addItem(withTitle: toggle, action: #selector(togglePause), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Open BreakGuard", action: #selector(open), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit BreakGuard", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
    }

    @objc private func togglePause() { model.togglePause() }
    @objc private func open() { showWindow() }
}

extension AppModel {
    func togglePause() {
        switch engine.phase {
        case .idle, .paused: start()
        case .working, .onBreak: setPausePending(!engine.pausePending)
        }
    }
}
