import AppKit
import CoreGraphics

public final class LongPressHotKeyManager {
    public static let sharedUserData: Int64 = 0x53594E // "SYN"

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var globalMonitor: Any?

    private var pressTimer: DispatchWorkItem?
    private var isKeyDown: Bool = false
    private var isLongPressTriggered: Bool = false
    private var isSynthesizingPaste: Bool = false

    public var longPressDuration: TimeInterval = 0.35 // 350ms
    public var onLongPress: (() -> Void)?
    public var onBeforeShowPanel: (() -> Void)?

    public init(onLongPress: @escaping () -> Void) {
        self.onLongPress = onLongPress
        setupEventTap()
    }

    deinit {
        stop()
    }

    public func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            eventTap = nil
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = nil
        }
        if let monitor = globalMonitor {
            NSEvent.removeMonitor(monitor)
            globalMonitor = nil
        }
        pressTimer?.cancel()
        pressTimer = nil
    }

    public func start() {
        if eventTap == nil {
            setupEventTap()
        }
    }

    private func setupEventTap() {
        let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue) |
                                (1 << CGEventType.keyUp.rawValue) |
                                (1 << CGEventType.flagsChanged.rawValue)

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { (proxy, type, event, refcon) -> Unmanaged<CGEvent>? in
                guard let refcon = refcon else {
                    return Unmanaged.passUnretained(event)
                }
                let manager = Unmanaged<LongPressHotKeyManager>.fromOpaque(refcon).takeUnretainedValue()
                return manager.handleEvent(proxy: proxy, type: type, event: event)
            },
            userInfo: selfPtr
        )

        if let tap = tap {
            self.eventTap = tap
            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
            self.runLoopSource = source
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            #if DEBUG
            print("[LongPressHotKeyManager] Active CGEventTap registered successfully.")
            #endif
        } else {
            #if DEBUG
            print("[LongPressHotKeyManager] CGEventTap creation failed. Using NSEvent fallback.")
            #endif
            setupFallbackMonitor()
        }
    }

    private func handleEvent(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // Automatically recover from system tap timeouts
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return nil
        }

        // Avoid intercepting our own synthetic pastes
        if isSynthesizingPaste || event.getIntegerValueField(.eventSourceUserData) == LongPressHotKeyManager.sharedUserData {
            return Unmanaged.passUnretained(event)
        }

        // Allow paste inside Synapse app itself (e.g. into search field)
        if let front = NSWorkspace.shared.frontmostApplication,
           front.bundleIdentifier == Bundle.main.bundleIdentifier {
            return Unmanaged.passUnretained(event)
        }

        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags

        let hasCmd = flags.contains(.maskCommand)
        let hasShift = flags.contains(.maskShift)
        let hasOpt = flags.contains(.maskAlternate)
        let hasCtrl = flags.contains(.maskControl)

        // Only handle pure ⌘ + V (not ⌘ + Shift + V, ⌘ + Option + V, etc.)
        guard keyCode == 9 else {
            if type == .flagsChanged && isKeyDown && !hasCmd {
                // Command released while V was held
                isKeyDown = false
                pressTimer?.cancel()
                pressTimer = nil
                if isLongPressTriggered {
                    isLongPressTriggered = false
                } else {
                    postPassThroughPaste()
                }
            }
            return Unmanaged.passUnretained(event)
        }

        guard hasCmd && !hasShift && !hasOpt && !hasCtrl else {
            return Unmanaged.passUnretained(event)
        }

        switch type {
        case .keyDown:
            let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            if isRepeat {
                // Suppress key repeat while holding ⌘+V
                return nil
            }

            isKeyDown = true
            isLongPressTriggered = false

            onBeforeShowPanel?()

            pressTimer?.cancel()
            let timer = DispatchWorkItem { [weak self] in
                guard let self = self, self.isKeyDown else { return }
                self.isLongPressTriggered = true
                DispatchQueue.main.async {
                    self.onLongPress?()
                }
            }
            pressTimer = timer
            DispatchQueue.main.asyncAfter(deadline: .now() + longPressDuration, execute: timer)

            // Suppress initial keyDown to prevent premature pasting in background document
            return nil

        case .keyUp:
            if isKeyDown {
                isKeyDown = false
                pressTimer?.cancel()
                pressTimer = nil

                if isLongPressTriggered {
                    isLongPressTriggered = false
                    return nil
                } else {
                    // Released before long-press threshold: user wants normal paste!
                    postPassThroughPaste()
                    return nil
                }
            }
            return Unmanaged.passUnretained(event)

        default:
            return Unmanaged.passUnretained(event)
        }
    }

    private func setupFallbackMonitor() {
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
            guard let self = self else { return }
            if self.isSynthesizingPaste { return }

            let hasCmd = event.modifierFlags.contains(.command)
            let hasShift = event.modifierFlags.contains(.shift)
            let hasOpt = event.modifierFlags.contains(.option)
            let hasCtrl = event.modifierFlags.contains(.control)

            if event.keyCode == 9 && hasCmd && !hasShift && !hasOpt && !hasCtrl {
                if event.type == .keyDown {
                    if !self.isKeyDown {
                        self.isKeyDown = true
                        self.isLongPressTriggered = false
                        self.onBeforeShowPanel?()
                        self.pressTimer?.cancel()
                        let timer = DispatchWorkItem { [weak self] in
                            guard let self = self, self.isKeyDown else { return }
                            self.isLongPressTriggered = true
                            DispatchQueue.main.async {
                                self.onLongPress?()
                            }
                        }
                        self.pressTimer = timer
                        DispatchQueue.main.asyncAfter(deadline: .now() + self.longPressDuration, execute: timer)
                    }
                } else if event.type == .keyUp {
                    self.isKeyDown = false
                    self.pressTimer?.cancel()
                    self.pressTimer = nil
                }
            } else if event.type == .flagsChanged && self.isKeyDown && !hasCmd {
                self.isKeyDown = false
                self.pressTimer?.cancel()
                self.pressTimer = nil
            }
        }
    }

    public func postPassThroughPaste() {
        isSynthesizingPaste = true

        let source = CGEventSource(stateID: .combinedSessionState)
        source?.userData = LongPressHotKeyManager.sharedUserData

        let cmdKeyCode: CGKeyCode = 55 // Left Command
        let vKeyCode: CGKeyCode = 9    // 'V'

        guard let cmdDown = CGEvent(keyboardEventSource: source, virtualKey: cmdKeyCode, keyDown: true),
              let vDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true),
              let vUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false),
              let cmdUp = CGEvent(keyboardEventSource: source, virtualKey: cmdKeyCode, keyDown: false) else {
            isSynthesizingPaste = false
            return
        }

        cmdDown.flags = .maskCommand
        vDown.flags = .maskCommand
        vUp.flags = .maskCommand
        cmdUp.flags = []

        cmdDown.post(tap: .cghidEventTap)
        vDown.post(tap: .cghidEventTap)
        vUp.post(tap: .cghidEventTap)
        cmdUp.post(tap: .cghidEventTap)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.isSynthesizingPaste = false
        }
    }
}
