#if DEBUG
import AppKit
import BreakGuardCore
import SwiftUI

/// Exercises the real windows from inside the app, for use where UI automation
/// has no permission. Enable with BREAKGUARD_SELFTEST=<folder for images>.
enum SelfTest {
    static func startIfRequested(model: AppModel, window: NSWindow) {
        guard let path = ProcessInfo.processInfo.environment["BREAKGUARD_SELFTEST"] else { return }
        let folder = URL(fileURLWithPath: path)
        var lastPhase = Phase.idle
        var dimLogged = false
        var lastLevel = 0.0

        func log(_ text: String) { print(text); fflush(stdout) }
        func check(_ name: String, _ ok: Bool) { log("\(ok ? "PASS" : "FAIL") \(name)") }
        func snapshot(_ view: NSView?, _ name: String) {
            guard let view, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            // Views don't draw the window background themselves.
            view.effectiveAppearance.performAsCurrentDrawingAppearance {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
                NSColor.windowBackgroundColor.setFill()
                view.bounds.fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?
                .write(to: folder.appendingPathComponent(name + ".png"))
        }
        func panel() -> OverlayPanel? { NSApp.windows.lazy.compactMap { $0 as? OverlayPanel }.first { $0.isVisible } }
        func editor(_ view: NSView?) -> TypingOnlyTextView? {
            guard let view else { return nil }
            if let e = view as? TypingOnlyTextView { return e }
            return view.subviews.lazy.compactMap { editor($0) }.first
        }
        func press(_ chars: String, _ code: UInt16, _ flags: NSEvent.ModifierFlags = []) {
            guard let p = panel(), let e = NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: p.windowNumber, context: nil, characters: chars,
                charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code) else { return }
            NSApp.sendEvent(e)
        }

        func breakChecks() {
            guard let p = panel() else { return check("panel exists", false) }
            check("covers the screen", p.frame == NSScreen.screens[0].frame && p.alphaValue == 1)
            check("app active and panel is key", NSApp.isActive && p.isKeyWindow)
            check("app switching disabled", NSApp.currentSystemPresentationOptions.contains(.disableProcessSwitching))
            check("force quit still allowed", !NSApp.currentSystemPresentationOptions.contains(.disableForceQuit))
            snapshot(p.contentView, "break")
            press("\u{1b}", 53)
            for (c, code) in [("w", 13), ("q", 12), ("h", 4), ("m", 46)] as [(String, UInt16)] { press(c, code, .command) }
            p.performClose(nil)
            p.miniaturize(nil)
            NSApp.hide(nil)
            NSApp.terminate(nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                check("break survives Esc, Cmd-W/Q/H/M, close, hide, quit",
                      p.isVisible && !NSApp.isHidden && !p.isMiniaturized && model.engine.phase == .onBreak)
                model.escapeOpen = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { escapeChecks(p) }
            }
        }

        func escapeChecks(_ p: OverlayPanel) {
            guard let e = editor(p.contentView) else { return check("escape field exists", false) }
            check("escape field has keyboard focus", p.firstResponder === e)
            // A private pasteboard, so the user's clipboard is left alone.
            let board = NSPasteboard(name: .init("BreakGuardSelfTest"))
            board.clearContents()
            board.setString("pasted", forType: .string)
            e.paste(nil); e.pasteAsPlainText(nil); e.pasteAsRichText(nil); press("v", 9, .command)
            _ = e.readSelection(from: board); _ = e.readSelection(from: board, type: .string)
            check("paste and Services insertion blocked", e.string.isEmpty)
            check("drop blocked", e.registeredDraggedTypes.isEmpty || e.acceptableDragTypes.isEmpty)
            let before = model.session.escapesRemaining
            model.confirmEscape()
            check("empty text is refused", model.engine.phase == .onBreak && model.session.escapesRemaining == before)
            press("H", 4)
            check("typing works", e.string == "H")
            e.insertText("ere is why I have to skip this break even though rest keeps me healthy and focused. A customer outage needs my attention right now and cannot wait five minutes.", replacementRange: NSRange(location: NSNotFound, length: 0))
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                snapshot(p.contentView, "escape")
                let available = model.session.escapeAvailable
                if ProcessInfo.processInfo.environment["BREAKGUARD_SELFTEST_ESCAPE"] == nil { return }
                model.confirmEscape()
                check("escape \(available ? "ends the break and uses one token" : "refused when none is available")",
                      available ? model.engine.phase == .working && model.session.escapesRemaining == before - 1
                                : model.engine.phase == .onBreak && model.session.escapesRemaining == before)
                check("text cleared after escape", !available || model.escapeText.isEmpty)
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            snapshot(window.contentView, "main")
            let settings = NSHostingView(rootView: SettingsView(model: model))
            settings.frame.size = settings.fittingSize
            snapshot(settings, "settings")
            let history = NSHostingView(rootView: HistoryView(model: model))
            history.frame.size = history.fittingSize
            snapshot(history, "history")
        }
        let timer = Timer(timeInterval: 0.05, repeats: true) { _ in
            let engine = model.engine
            if engine.isDimming {
                if let p = panel() {
                    if !dimLogged {
                        dimLogged = true
                        check("dimming panel is click-through and unfocused", p.ignoresMouseEvents && !p.isKeyWindow)
                    }
                    if p.alphaValue < lastLevel { check("dimming only gets darker", false) }
                    lastLevel = p.alphaValue
                }
            }
            if engine.phase != lastPhase {
                log("PHASE \(engine.phase.rawValue) at \(Date().timeIntervalSince1970) (last dim level \(lastLevel)) panel=\(panel() != nil) remaining=\(engine.remaining)")
                lastPhase = engine.phase
                dimLogged = false
                lastLevel = 0
                if engine.phase == .onBreak { DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: breakChecks) }
                if engine.phase == .working {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        check("screen and system controls restored", panel() == nil && NSApp.currentSystemPresentationOptions.isEmpty)
                        log("frontmost: \(NSWorkspace.shared.frontmostApplication?.localizedName ?? "?")")
                        if model.session.history.total > 0 {
                            snapshot(window.contentView, "main-after-cycle")
                            let history = NSHostingView(rootView: HistoryView(model: model))
                            history.frame.size = history.fittingSize
                            snapshot(history, "history-after-cycle")
                        }
                    }
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }
}
#endif
