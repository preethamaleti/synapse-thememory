import Foundation
import ServiceManagement

public enum LaunchAtLoginStatus: String, Sendable {
    case enabled = "Enabled"
    case notRegistered = "Disabled"
    case requiresApproval = "Requires Approval"
    case unsupported = "Unsupported"
}

public final class LaunchAtLoginManager: @unchecked Sendable {
    public static let shared = LaunchAtLoginManager()

    public init() {}

    /// Current status of launch at login via SMAppService (macOS 13+)
    public var status: LaunchAtLoginStatus {
        if #available(macOS 13.0, *) {
            switch SMAppService.mainApp.status {
            case .enabled:
                return .enabled
            case .notRegistered:
                return .notRegistered
            case .requiresApproval:
                return .requiresApproval
            case .notFound:
                return .notRegistered
            @unknown default:
                return .unsupported
            }
        } else {
            return .unsupported
        }
    }

    public var isEnabled: Bool {
        return status == .enabled
    }

    /// Registers or unregisters the app from Launch at Login
    @discardableResult
    public func setEnabled(_ enabled: Bool) -> Result<Void, Error> {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    if SMAppService.mainApp.status != .enabled {
                        try SMAppService.mainApp.register()
                    }
                } else {
                    if SMAppService.mainApp.status == .enabled {
                        try SMAppService.mainApp.unregister()
                    }
                }
                return .success(())
            } catch {
                return .failure(error)
            }
        } else {
            return .failure(NSError(domain: "LaunchAtLoginManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "Requires macOS 13.0+"]))
        }
    }
}
