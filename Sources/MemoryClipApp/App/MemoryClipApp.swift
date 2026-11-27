import AppKit

@main
@MainActor
final class Main {
    static func main() {
        ProcessInfo.processInfo.processName = "Synapse"
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        // Accessory mode: runs silently in menu bar without Dock icon
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
