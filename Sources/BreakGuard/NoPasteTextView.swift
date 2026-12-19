import AppKit
import SwiftUI

/// A text view that only accepts typing: no paste, drop, Services, yank or
/// automatic text insertion.
final class TypingOnlyTextView: NSTextView {
    override func paste(_ sender: Any?) {}
    override func pasteAsPlainText(_ sender: Any?) {}
    override func pasteAsRichText(_ sender: Any?) {}
    override func yank(_ sender: Any?) {}
    override func complete(_ sender: Any?) {}
    override func readSelection(from pboard: NSPasteboard) -> Bool { false }
    override func readSelection(from pboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool { false }
    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] { [] }
    override var acceptableDragTypes: [NSPasteboard.PasteboardType] { [] }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { [] }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool { false }
    override func menu(for event: NSEvent) -> NSMenu? { nil }

    override func validRequestor(forSendType sendType: NSPasteboard.PasteboardType?,
                                 returnType: NSPasteboard.PasteboardType?) -> Any? {
        returnType == nil ? super.validRequestor(forSendType: sendType, returnType: nil) : nil
    }
}

struct TypingOnlyEditor: NSViewRepresentable {
    @Binding var text: String

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeNSView(context: Context) -> NSScrollView {
        let view = TypingOnlyTextView(frame: .zero)
        view.delegate = context.coordinator
        view.string = text
        view.isRichText = false
        view.allowsUndo = true
        view.font = .systemFont(ofSize: 16)
        view.textColor = .white
        view.insertionPointColor = .white
        view.drawsBackground = false
        view.textContainerInset = NSSize(width: 10, height: 12)
        view.autoresizingMask = [.width]
        view.isVerticallyResizable = true
        view.isAutomaticTextReplacementEnabled = false
        view.isAutomaticTextCompletionEnabled = false
        view.inlinePredictionType = .no
        if #available(macOS 15.0, *) { view.writingToolsBehavior = .none }
        view.setAccessibilityLabel("Your acknowledgement")

        let scroll = NSScrollView()
        scroll.documentView = view
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        DispatchQueue.main.async { view.window?.makeFirstResponder(view) }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? NSTextView, view.string != text else { return }
        view.string = text
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        private var text: Binding<String>
        init(text: Binding<String>) { self.text = text }
        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView else { return }
            text.wrappedValue = view.string
        }
    }
}
