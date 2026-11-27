import SwiftUI
import AppKit

public struct SearchFieldView: NSViewRepresentable {
    @Binding public var text: String
    public var placeholder: String
    public var onUpArrow: () -> Void
    public var onDownArrow: () -> Void
    public var onEnter: () -> Void
    public var onEscape: () -> Void
    public var onNumberShortcut: ((Int) -> Void)?

    public init(
        text: Binding<String>,
        placeholder: String = "Search clipboard (FTS5)...",
        onUpArrow: @escaping () -> Void,
        onDownArrow: @escaping () -> Void,
        onEnter: @escaping () -> Void,
        onEscape: @escaping () -> Void,
        onNumberShortcut: ((Int) -> Void)? = nil
    ) {
        self._text = text
        self.placeholder = placeholder
        self.onUpArrow = onUpArrow
        self.onDownArrow = onDownArrow
        self.onEnter = onEnter
        self.onEscape = onEscape
        self.onNumberShortcut = onNumberShortcut
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    public func makeNSView(context: Context) -> CustomSearchTextField {
        let field = CustomSearchTextField()
        field.delegate = context.coordinator
        field.placeholderString = placeholder
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = NSFont.systemFont(ofSize: 14)
        field.textColor = .labelColor
        field.onUpArrow = onUpArrow
        field.onDownArrow = onDownArrow
        field.onEnter = onEnter
        field.onEscape = onEscape
        field.onNumberShortcut = onNumberShortcut

        DispatchQueue.main.async {
            field.window?.makeFirstResponder(field)
        }

        return field
    }

    public func updateNSView(_ nsView: CustomSearchTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        nsView.onUpArrow = onUpArrow
        nsView.onDownArrow = onDownArrow
        nsView.onEnter = onEnter
        nsView.onEscape = onEscape
        nsView.onNumberShortcut = onNumberShortcut
    }

    public final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: SearchFieldView

        init(_ parent: SearchFieldView) {
            self.parent = parent
        }

        public func controlTextDidChange(_ obj: Notification) {
            if let field = obj.object as? NSTextField {
                parent.text = field.stringValue
            }
        }

        public func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.moveUp(_:)) {
                parent.onUpArrow()
                return true
            }
            if commandSelector == #selector(NSResponder.moveDown(_:)) {
                parent.onDownArrow()
                return true
            }
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                parent.onEnter()
                return true
            }
            if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
                parent.onEscape()
                return true
            }
            return false
        }
    }
}

public final class CustomSearchTextField: NSTextField {
    var onUpArrow: (() -> Void)?
    var onDownArrow: (() -> Void)?
    var onEnter: (() -> Void)?
    var onEscape: (() -> Void)?
    var onNumberShortcut: ((Int) -> Void)?

    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let isCommandOnly = flags.contains(.command) && !flags.contains(.shift) && !flags.contains(.control) && !flags.contains(.option)

        // Check for ⌘ + 1..9 sequential paste shortcut
        if isCommandOnly, let num = numberFromEvent(event), (1...9).contains(num) {
            onNumberShortcut?(num)
            return true
        }

        switch event.keyCode {
        case 126: // Up Arrow
            onUpArrow?()
            return true
        case 125: // Down Arrow
            onDownArrow?()
            return true
        case 36: // Enter
            onEnter?()
            return true
        case 53: // Escape
            onEscape?()
            return true
        default:
            return super.performKeyEquivalent(with: event)
        }
    }

    public override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let isCommandOnly = flags.contains(.command) && !flags.contains(.shift) && !flags.contains(.control) && !flags.contains(.option)

        if isCommandOnly, let num = numberFromEvent(event), (1...9).contains(num) {
            onNumberShortcut?(num)
            return
        }
        super.keyDown(with: event)
    }

    private func numberFromEvent(_ event: NSEvent) -> Int? {
        if let chars = event.charactersIgnoringModifiers,
           let first = chars.first,
           let num = Int(String(first)),
           (1...9).contains(num) {
            return num
        }
        if let chars = event.characters,
           let first = chars.first,
           let num = Int(String(first)),
           (1...9).contains(num) {
            return num
        }
        switch event.keyCode {
        case 18, 83: return 1
        case 19, 84: return 2
        case 20, 85: return 3
        case 21, 86: return 4
        case 23, 87: return 5
        case 22, 88: return 6
        case 26, 89: return 7
        case 28, 91: return 8
        case 25, 92: return 9
        default: return nil
        }
    }
}
