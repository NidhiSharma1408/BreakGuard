import AppKit
import SwiftUI

/// A borderless panel that covers one display, above every app and Space.
final class OverlayPanel: NSPanel {
    var isEnforcing = false

    init(screen: NSScreen, content: NSView) {
        super.init(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = .black
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        ignoresMouseEvents = true
        alphaValue = 0
        contentView = content
        setFrame(screen.frame, display: true)
    }

    override var canBecomeKey: Bool { isEnforcing }
    override var canBecomeMain: Bool { isEnforcing }

    // Escape does nothing.
    override func cancelOperation(_ sender: Any?) {}

    /// Swallow Command shortcuts before the menu bar sees them, so Cmd-Q, W, H
    /// and M do nothing. Select All and Undo stay available for typing. System
    /// shortcuts such as Force Quit never reach this method.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard isEnforcing, event.modifierFlags.contains(.command) else {
            return super.performKeyEquivalent(with: event)
        }
        if let editor = firstResponder as? NSTextView {
            switch event.charactersIgnoringModifiers {
            case "a": editor.selectAll(nil)
            case "z": editor.undoManager?.undo()
            default: break
            }
        }
        return true
    }
}

/// Shows, dims and removes the panels to match the current cycle.
final class OverlayController {
    private let model: AppModel
    private var panels: [CGDirectDisplayID: OverlayPanel] = [:]
    private var primary: CGDirectDisplayID?
    private var isEnforcing = false
    private var previousApp: NSRunningApplication?
    private var observers: [NSObjectProtocol] = []

    init(model: AppModel) {
        self.model = model
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                               object: nil, queue: .main) { [weak self] _ in self?.update() },
            center.addObserver(forName: NSApplication.didResignActiveNotification,
                               object: nil, queue: .main) { [weak self] _ in
                // Let the other app finish activating before taking focus back.
                DispatchQueue.main.async { self?.holdFocus() }
            },
        ]
    }

    func update() {
        let level = model.engine.dimLevel
        guard level > 0 else { return removeAll() }

        reconcileDisplays()
        let onBreak = model.engine.phase == .onBreak
        for panel in panels.values {
            if panel.alphaValue != level { panel.alphaValue = level }
            if !panel.isVisible { panel.orderFrontRegardless() }
            if panel.isEnforcing != onBreak {
                panel.isEnforcing = onBreak
                panel.ignoresMouseEvents = !onBreak
            }
        }
        if onBreak && !isEnforcing { beginEnforcing() }
        if !onBreak && isEnforcing { endEnforcing() }
        holdFocus()
    }

    private func reconcileDisplays() {
        var screens: [CGDirectDisplayID: NSScreen] = [:]
        for screen in NSScreen.screens {
            if let id = screen.deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID {
                screens[id] = screen
            }
        }
        // The first screen is the one with the menu bar.
        let main = NSScreen.screens.first?.deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID
        let mainChanged = main != primary
        primary = main

        for (id, panel) in panels where screens[id] == nil || mainChanged {
            panel.orderOut(nil)
            panels[id] = nil
        }
        for (id, screen) in screens {
            if let panel = panels[id] {
                if panel.frame != screen.frame { panel.setFrame(screen.frame, display: true) }
            } else {
                let view = BreakView(model: model, isPrimary: id == main)
                panels[id] = OverlayPanel(screen: screen, content: NSHostingView(rootView: view))
            }
        }
    }

    private func beginEnforcing() {
        isEnforcing = true
        let front = NSWorkspace.shared.frontmostApplication
        previousApp = front == .current ? nil : front
        NSApp.activate(ignoringOtherApps: true)
        // Blocks Cmd-Tab, the Dock and the menu bar while BreakGuard is active.
        // Force Quit and logging out are deliberately left enabled.
        NSApp.presentationOptions = [.hideDock, .hideMenuBar, .disableProcessSwitching,
                                     .disableHideApplication, .disableAppleMenu]
    }

    private func endEnforcing() {
        isEnforcing = false
        NSApp.presentationOptions = []
        // Hand focus back, so typing continues where the user left off.
        if let app = previousApp, !app.isTerminated {
            NSApp.yieldActivation(to: app)
            app.activate()
        }
        previousApp = nil
    }

    /// During a break, keep the keyboard in the break screen.
    private func holdFocus() {
        guard isEnforcing, !model.isAway, let primary, let panel = panels[primary] else { return }
        if !NSApp.isActive { NSApp.activate(ignoringOtherApps: true) }
        if !panel.isKeyWindow { panel.makeKeyAndOrderFront(nil) }
    }

    private func removeAll() {
        for panel in panels.values { panel.orderOut(nil) }
        panels = [:]
        primary = nil
        if isEnforcing { endEnforcing() }
    }
}
