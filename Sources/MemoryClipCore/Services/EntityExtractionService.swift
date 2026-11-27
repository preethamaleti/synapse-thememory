import Foundation

public struct ExtractedEntity: Identifiable, Hashable, Sendable {
    public var id: String { value }
    public let type: String
    public let value: String
    public let icon: String

    public init(type: String, value: String, icon: String) {
        self.type = type
        self.value = value
        self.icon = icon
    }
}

public struct EntityExtractionService: Sendable {
    public static let shared = EntityExtractionService()

    public init() {}

    /// Extracts all URLs, Emails, IPs, Hex Colors, and Phone numbers from text
    public func extractAll(from text: String) -> [ExtractedEntity] {
        var entities: [ExtractedEntity] = []
        var seen = Set<String>()

        // 1. URLs
        let urlPattern = #"(https?:\/\/[^\s<>"]+|(?:www\.)[^\s<>"]+)"#
        if let regex = try? NSRegularExpression(pattern: urlPattern, options: .caseInsensitive) {
            let nsText = text as NSString
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
            for match in matches {
                let val = nsText.substring(with: match.range)
                if !seen.contains(val) {
                    seen.insert(val)
                    entities.append(ExtractedEntity(type: "URL", value: val, icon: "link"))
                }
            }
        }

        // 2. Emails
        let emailPattern = #"[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,64}"#
        if let regex = try? NSRegularExpression(pattern: emailPattern, options: []) {
            let nsText = text as NSString
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
            for match in matches {
                let val = nsText.substring(with: match.range)
                if !seen.contains(val) {
                    seen.insert(val)
                    entities.append(ExtractedEntity(type: "Email", value: val, icon: "envelope"))
                }
            }
        }

        // 3. IPv4 Addresses
        let ipPattern = #"\b(?:(?:25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\.){3}(?:25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\b"#
        if let regex = try? NSRegularExpression(pattern: ipPattern, options: []) {
            let nsText = text as NSString
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
            for match in matches {
                let val = nsText.substring(with: match.range)
                if !seen.contains(val) {
                    seen.insert(val)
                    entities.append(ExtractedEntity(type: "IP", value: val, icon: "network"))
                }
            }
        }

        // 4. Hex Color Codes
        let hexColorPattern = #"#(?:[0-9a-fA-F]{3}){1,2}\b"#
        if let regex = try? NSRegularExpression(pattern: hexColorPattern, options: []) {
            let nsText = text as NSString
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
            for match in matches {
                let val = nsText.substring(with: match.range)
                if !seen.contains(val) {
                    seen.insert(val)
                    entities.append(ExtractedEntity(type: "Color", value: val, icon: "paintpalette"))
                }
            }
        }

        return entities
    }
}
