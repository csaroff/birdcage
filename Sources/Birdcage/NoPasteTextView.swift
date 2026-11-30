import AppKit
import SwiftUI

final class NoPasteNSTextView: NSTextView {
    var onPasteAttempt: (() -> Void)?

    override func paste(_ sender: Any?) {
        onPasteAttempt?()
        NSSound.beep()
    }

    override func pasteAsPlainText(_ sender: Any?) {
        onPasteAttempt?()
        NSSound.beep()
    }

    override func pasteAsRichText(_ sender: Any?) {
        onPasteAttempt?()
        NSSound.beep()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command),
           let chars = event.charactersIgnoringModifiers?.lowercased(),
           chars == "v"
        {
            onPasteAttempt?()
            NSSound.beep()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] {
        []
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        onPasteAttempt?()
        return []
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        onPasteAttempt?()
        return false
    }
}

struct NoPasteTextEditor: NSViewRepresentable {
    @Binding var text: String
    let onPasteAttempt: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false

        let textView = NoPasteNSTextView()
        textView.delegate = context.coordinator
        textView.onPasteAttempt = onPasteAttempt
        textView.isRichText = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.font = NSFont.monospacedSystemFont(ofSize: 13.5, weight: .regular)
        textView.textColor = .labelColor
        textView.backgroundColor = .clear
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true

        scrollView.documentView = textView

        DispatchQueue.main.async {
            textView.window?.makeFirstResponder(textView)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NoPasteNSTextView else { return }
        textView.onPasteAttempt = onPasteAttempt
        if textView.string != text {
            textView.string = text
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: NoPasteTextEditor

        init(_ parent: NoPasteTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            parent.text = tv.string
        }
    }
}
