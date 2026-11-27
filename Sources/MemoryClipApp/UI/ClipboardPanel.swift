import AppKit
import SwiftUI

public final class ClipboardPanel: NSPanel {
    public var viewModel: ClipboardViewModel?

    public init(contentRect: NSRect, viewModel: ClipboardViewModel) {
        self.viewModel = viewModel
        super.init(
            contentRect: contentRect,
            styleMask: [.titled, .fullSizeContentView, .utilityWindow],
            backing: .buffered,
            defer: false
        )

        self.level = .floating
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        self.titleVisibility = .hidden
        self.titlebarAppearsTransparent = true
        self.isMovableByWindowBackground = true
        self.isReleasedWhenClosed = false
        self.backgroundColor = .clear
        self.hasShadow = true
        self.becomesKeyOnlyIfNeeded = false

        let rootView = ClipboardWindowView(viewModel: viewModel)
        self.contentView = NSHostingView(rootView: rootView)
    }

    public override var canBecomeKey: Bool {
        return true
    }

    public override var canBecomeMain: Bool {
        return true
    }

    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let isCommandOnly = flags.contains(.command) && !flags.contains(.shift) && !flags.contains(.control) && !flags.contains(.option)

        if isCommandOnly, let num = numberFromEvent(event), (1...9).contains(num) {
            viewModel?.pasteItemAtQuickIndex(number: num)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    public override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown {
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let isCommandOnly = flags.contains(.command) && !flags.contains(.shift) && !flags.contains(.control) && !flags.contains(.option)

            if isCommandOnly, let num = numberFromEvent(event), (1...9).contains(num) {
                viewModel?.pasteItemAtQuickIndex(number: num)
                return
            }

            switch event.keyCode {
            case 126: // Up Arrow
                viewModel?.moveSelectionUp()
                return
            case 125: // Down Arrow
                viewModel?.moveSelectionDown()
                return
            case 36: // Enter / Return
                viewModel?.pasteSelected()
                return
            case 53: // Escape
                dismissPanel()
                return
            default:
                break
            }
        }
        super.sendEvent(event)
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

    public func toggleVisibility() {
        if isVisible {
            dismissPanel()
        } else {
            showCentered()
        }
    }

    public func dismissPanel() {
        orderOut(nil)
    }

    public func showCentered() {
        viewModel?.refresh()
        if let screen = NSScreen.main {
            let screenRect = screen.visibleFrame
            let x = screenRect.midX - frame.width / 2
            let y = screenRect.midY - frame.height / 2 + 100
            setFrameOrigin(NSPoint(x: x, y: y))
        }

        orderFrontRegardless()
        makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
