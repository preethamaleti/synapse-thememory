import Foundation

public struct ExcludedApp: Identifiable, Codable, Hashable, Sendable {
    public var id: Int64?
    public var bundleId: String
    public var displayName: String

    public init(id: Int64? = nil, bundleId: String, displayName: String) {
        self.id = id
        self.bundleId = bundleId
        self.displayName = displayName
    }

    /// Well-known password managers and sensitive apps to exclude by default
    public static let defaultExclusions: [ExcludedApp] = [
        ExcludedApp(bundleId: "com.1password.1password", displayName: "1Password"),
        ExcludedApp(bundleId: "com.1password.1password7", displayName: "1Password 7"),
        ExcludedApp(bundleId: "com.bitwarden.desktop", displayName: "Bitwarden"),
        ExcludedApp(bundleId: "org.keepassxc.keepassxc", displayName: "KeePassXC"),
        ExcludedApp(bundleId: "com.apple.keychainaccess", displayName: "Keychain Access"),
        ExcludedApp(bundleId: "com.lastpass.LastPass", displayName: "LastPass"),
        ExcludedApp(bundleId: "com.dashlane.dashlane", displayName: "Dashlane")
    ]
}
