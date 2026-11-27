import AppKit
import SwiftUI
import ApplicationServices
import MemoryClipCore

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate, ClipboardMonitorDelegate {
    public var statusItem: NSStatusItem!
    public var dbManager: DatabaseManager!
    public var repository: ClipboardRepository!
    public var monitor: ClipboardMonitor!
    public var viewModel: ClipboardViewModel!
    public var panel: ClipboardPanel!

    private var globalHotKey: GlobalHotKey?
    private var longPressManager: LongPressHotKeyManager?
    private var outsideClickMonitor: Any?
    private var previousApp: NSRunningApplication?
    private var isMonitoringPaused: Bool = false

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // 1. Initialize SQLite Database
        do {
            dbManager = try DatabaseManager()
            repository = ClipboardRepository(database: dbManager.db)
        } catch {
            fatalError("Failed to initialize database: \(error)")
        }

        // 2. Initialize ViewModel and Floating Panel
        viewModel = ClipboardViewModel(repository: repository)
        let panelRect = NSRect(x: 0, y: 0, width: 560, height: 480)
        panel = ClipboardPanel(contentRect: panelRect, viewModel: viewModel)

        viewModel.onPasteRequested = { [weak self] item in
            self?.performPaste(item: item)
        }

        viewModel.onCloseRequested = { [weak self] in
            self?.hidePanel()
        }

        viewModel.onRequestAccessibility = { [weak self] in
            self?.requestAccessibility()
        }

        // Listen for app activation to immediately refresh accessibility state
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.viewModel?.checkAccessibility()
            }
        }

        // Detect if user launched directly from a disk image volume
        if Bundle.main.bundlePath.hasPrefix("/Volumes/") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                let alert = NSAlert()
                alert.messageText = "Move Synapse to Applications"
                alert.informativeText = "Synapse is currently running from a temporary disk image. For macOS permissions (like Auto-Paste) to work permanently, please drag Synapse into your Applications folder and launch it from there."
                alert.alertStyle = .informational
                alert.addButton(withTitle: "Open Applications Folder")
                alert.addButton(withTitle: "Continue")
                if alert.runModal() == .alertFirstButtonReturn {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications"))
                }
            }
        }

        // 3. Setup Menu Bar Status Item & Main Application Menu
        setupStatusBar()
        setupMainMenu()

        // 4. Start Clipboard Monitoring (0.4s interval for fast sub-second capture)
        monitor = ClipboardMonitor(repository: repository)
        monitor.delegate = self
        monitor.startMonitoring(interval: 0.4)

        // 5. Setup Global Hotkey (⌘ + Shift + V via Carbon)
        setupHotkeys()

        #if DEBUG
        print("[Synapse] Application started successfully. Ready in menu bar.")
        #endif
    }

    public func applicationWillTerminate(_ notification: Notification) {
        monitor?.stopMonitoring()
        globalHotKey = nil
        longPressManager?.stop()
        longPressManager = nil
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
    }

    // MARK: - Panel Presentation & Dismissal

    public func togglePanel() {
        if panel.isVisible {
            hidePanel()
        } else {
            showPanel()
        }
    }

    public func showPanel() {
        viewModel?.checkAccessibility()
        // Check clipboard immediately before opening so newly copied content is visible
        monitor.checkPasteboard()

        // Track the frontmost application before Synapse takes focus
        if let front = NSWorkspace.shared.frontmostApplication,
           front.bundleIdentifier != Bundle.main.bundleIdentifier,
           front.activationPolicy == .regular {
            previousApp = front
        }

        panel.showCentered()

        // Monitor clicks outside panel to dismiss automatically
        if outsideClickMonitor == nil {
            outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                guard let self = self, let p = self.panel, p.isVisible else { return }
                let mouseLoc = NSEvent.mouseLocation
                if !p.frame.contains(mouseLoc) {
                    DispatchQueue.main.async {
                        self.hidePanel()
                    }
                }
            }
        }
    }

    public func hidePanel() {
        panel.dismissPanel()
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
    }

    // MARK: - Status Bar Setup

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
            let image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Synapse")?
                .withSymbolConfiguration(config)
            image?.isTemplate = true
            button.image = image
            button.action = #selector(statusBarButtonClicked(_:))
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)

        let appMenu = NSMenu(title: "Synapse")
        appMenuItem.submenu = appMenu

        appMenu.addItem(withTitle: "About Synapse", action: #selector(showSettingsAction), keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())

        let prefItem = NSMenuItem(title: "Preferences...", action: #selector(showSettingsAction), keyEquivalent: ",")
        prefItem.keyEquivalentModifierMask = [.command]
        appMenu.addItem(prefItem)

        appMenu.addItem(NSMenuItem.separator())

        let hideItem = NSMenuItem(title: "Hide Synapse", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        hideItem.keyEquivalentModifierMask = [.command]
        appMenu.addItem(hideItem)

        let hideOthersItem = NSMenuItem(title: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthersItem)

        let showAllItem = NSMenuItem(title: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(showAllItem)

        appMenu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quit Synapse", action: #selector(quitAction), keyEquivalent: "q")
        quitItem.keyEquivalentModifierMask = [.command]
        appMenu.addItem(quitItem)

        NSApp.mainMenu = mainMenu
    }

    @objc private func statusBarButtonClicked(_ sender: NSStatusBarButton) {
        guard let currentEvent = NSApp.currentEvent else { return }
        if currentEvent.type == .rightMouseUp || (currentEvent.modifierFlags.contains(.control)) {
            showContextMenu()
        } else {
            togglePanel()
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()

        let openItem = NSMenuItem(title: "Open Synapse (Hold ⌘V)", action: #selector(togglePanelAction), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        menu.addItem(NSMenuItem.separator())

        let accessTitle = AXIsProcessTrusted() ? "✓ Auto-Paste Enabled" : "Enable Auto-Paste..."
        let accessItem = NSMenuItem(title: accessTitle, action: #selector(enableAutoPasteAction), keyEquivalent: "")
        accessItem.target = self
        menu.addItem(accessItem)

        let pauseTitle = isMonitoringPaused ? "Resume Monitoring" : "Pause Monitoring"
        let pauseItem = NSMenuItem(title: pauseTitle, action: #selector(toggleMonitoringAction), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)

        let clearItem = NSMenuItem(title: "Clear Non-Pinned History", action: #selector(clearHistoryAction), keyEquivalent: "")
        clearItem.target = self
        menu.addItem(clearItem)

        menu.addItem(NSMenuItem.separator())

        let prefItem = NSMenuItem(title: "Preferences...", action: #selector(showSettingsAction), keyEquivalent: ",")
        prefItem.keyEquivalentModifierMask = [.command]
        prefItem.target = self
        menu.addItem(prefItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quit Synapse", action: #selector(quitAction), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func togglePanelAction() {
        togglePanel()
    }

    @objc private func enableAutoPasteAction() {
        requestAccessibility()
    }

    @objc private func toggleMonitoringAction() {
        isMonitoringPaused.toggle()
        if isMonitoringPaused {
            monitor.stopMonitoring()
        } else {
            monitor.startMonitoring(interval: 0.4)
        }
    }

    private var settingsWindow: NSWindow?

    @objc private func clearHistoryAction() {
        viewModel.clearHistory()
    }

    @objc private func showSettingsAction() {
        if let window = settingsWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let settingsView = SettingsView(viewModel: viewModel) { [weak self] in
            self?.settingsWindow?.close()
        }

        let hosting = NSHostingView(rootView: settingsView)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 440),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Synapse Preferences"
        window.contentView = hosting
        window.center()
        window.isReleasedWhenClosed = false
        self.settingsWindow = window

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quitAction() {
        NSApp.terminate(nil)
    }

    // MARK: - Hotkey Handling

    private func setupHotkeys() {
        // Exclusive Shortcut: Long-Press ⌘+V (holding >= 350ms opens Synapse, quick tap pastes normally)
        longPressManager = LongPressHotKeyManager { [weak self] in
            self?.showPanel()
        }
        longPressManager?.onBeforeShowPanel = { [weak self] in
            if let front = NSWorkspace.shared.frontmostApplication,
               front.bundleIdentifier != Bundle.main.bundleIdentifier,
               front.activationPolicy == .regular {
                self?.previousApp = front
            }
        }
    }

    // MARK: - Paste Operation

    public func performPaste(item: ClipboardItem) {
        // 1. Write content to system general pasteboard
        NSPasteboard.general.clearContents()

        if item.contentType == .image, let binPath = item.binaryPath,
           let image = ImageStorageManager.shared.loadImage(at: binPath) {
            // Write NSImage object (vital for modern macOS Cocoa apps)
            NSPasteboard.general.writeObjects([image])

            if let tiffData = image.tiffRepresentation {
                NSPasteboard.general.setData(tiffData, forType: .tiff)
                if let bitmap = NSBitmapImageRep(data: tiffData),
                   let pngData = bitmap.representation(using: .png, properties: [:]) {
                    NSPasteboard.general.setData(pngData, forType: .png)
                }
            }
        } else if let text = item.textContent {
            NSPasteboard.general.setString(text, forType: .string)
        } else {
            return
        }

        monitor.recordPaste() // Prevent re-capturing our own paste action

        // 2. Hide panel and deactivate Synapse to yield key window focus
        hidePanel()
        NSApp.deactivate()

        // 3. Reactivate previously active application so it receives keystroke
        let targetApp: NSRunningApplication? = {
            if let prev = previousApp, !prev.isTerminated, prev.bundleIdentifier != Bundle.main.bundleIdentifier {
                return prev
            }
            return NSWorkspace.shared.runningApplications.first {
                $0.activationPolicy == .regular &&
                !$0.isTerminated &&
                $0.bundleIdentifier != Bundle.main.bundleIdentifier &&
                $0.bundleIdentifier != "com.apple.finder"
            }
        }()

        if let target = targetApp {
            target.activate(options: [.activateIgnoringOtherApps])
        }

        let isTrusted = AXIsProcessTrusted()

        // 4. Synthesize Command + V after target app has regained focus
        // 160ms gives window server and electron apps sufficient time to transfer key focus
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            Self.simulatePasteKeystroke()
        }

        if !isTrusted {
            // Accessibility is not yet granted. Item is copied to pasteboard; prompt user to grant permission
            requestAccessibility()
        }
    }

    public static func simulatePasteKeystroke() {
        let source = CGEventSource(stateID: .combinedSessionState)
        source?.userData = LongPressHotKeyManager.sharedUserData
        source?.setLocalEventsFilterDuringSuppressionState(
            [.permitLocalMouseEvents, .permitSystemDefinedEvents],
            state: .eventSuppressionStateSuppressionInterval
        )

        let cmdKeyCode: CGKeyCode = 55 // Left Command
        let vKeyCode: CGKeyCode = 9    // 'V'

        guard let cmdDown = CGEvent(keyboardEventSource: source, virtualKey: cmdKeyCode, keyDown: true),
              let vDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true),
              let vUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false),
              let cmdUp = CGEvent(keyboardEventSource: source, virtualKey: cmdKeyCode, keyDown: false) else {
            // Fallback via AppleScript if CGEvent creation fails
            let script = "tell application \"System Events\" to keystroke \"v\" using command down"
            NSAppleScript(source: script)?.executeAndReturnError(nil)
            return
        }

        cmdDown.flags = .maskCommand
        vDown.flags = .maskCommand
        vUp.flags = .maskCommand
        cmdUp.flags = []

        // Post natural keystroke sequence directly to the HID event stream
        cmdDown.post(tap: .cghidEventTap)
        vDown.post(tap: .cghidEventTap)
        vUp.post(tap: .cghidEventTap)
        cmdUp.post(tap: .cghidEventTap)
    }

    private var accessibilityTimer: Timer?

    public func requestAccessibility() {
        // 1. Prompt system accessibility dialog
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)

        // 2. Hide panel so System Settings is fully unobstructed
        hidePanel()

        // 3. Open Privacy & Security -> Accessibility in System Settings
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }

        // 4. Activate System Settings application directly
        let runningSettings = NSWorkspace.shared.runningApplications.first {
            $0.bundleIdentifier == "com.apple.systempreferences" || $0.bundleIdentifier == "com.apple.SystemSettings"
        }
        runningSettings?.activate(options: [.activateIgnoringOtherApps])

        // 5. Poll for approval so the UI updates as soon as the user grants it
        startAccessibilityPolling()
    }

    private func startAccessibilityPolling() {
        accessibilityTimer?.invalidate()
        var attempts = 0
        accessibilityTimer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { [weak self] timer in
            Task { @MainActor [weak self] in
                guard let self = self else {
                    timer.invalidate()
                    return
                }
                attempts += 1
                if AXIsProcessTrusted() {
                    timer.invalidate()
                    self.accessibilityTimer = nil
                    self.viewModel?.checkAccessibility()
                    self.viewModel?.showToast("✓ Auto-Paste Enabled!")
                } else if attempts > 75 { // stop after ~60 seconds
                    timer.invalidate()
                    self.accessibilityTimer = nil
                }
            }
        }
    }

    public static func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - ClipboardMonitorDelegate

    nonisolated public func clipboardMonitorDidCapture(item: ClipboardItem) {
        DispatchQueue.main.async { [weak self] in
            self?.viewModel.refresh()
        }
    }
}
