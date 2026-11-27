import Foundation

public enum CaseType: String, CaseIterable, Sendable {
    case camelCase = "camelCase"
    case snakeCase = "snake_case"
    case kebabCase = "kebab-case"
    case uppercase = "UPPERCASE"
    case lowercase = "lowercase"
    case titleCase = "Title Case"
}

public struct SmartTextService: Sendable {
    public static let shared = SmartTextService()

    public init() {}

    // MARK: - URL Tracking Cleaner

    private static let trackingParameters: Set<String> = [
        "utm_source", "utm_medium", "utm_campaign", "utm_term", "utm_content",
        "fbclid", "gclid", "ref", "si", "igshid", "mc_eid", "yclid",
        "dclid", "_ga", "_gl", "source", "feature"
    ]

    /// Strips marketing & analytics tracking parameters from a URL
    public func cleanURL(_ urlString: String) -> String {
        guard let url = URL(string: urlString),
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return urlString
        }

        if let queryItems = components.queryItems {
            let filtered = queryItems.filter { item in
                !Self.trackingParameters.contains(item.name.lowercased())
            }
            components.queryItems = filtered.isEmpty ? nil : filtered
        }

        return components.url?.absoluteString ?? urlString
    }

    // MARK: - JSON Formatting

    /// Pretty-prints and validates JSON
    public func formatJSON(_ jsonString: String) -> String? {
        guard let data = jsonString.data(using: .utf8),
              let jsonObject = try? JSONSerialization.jsonObject(with: data, options: []),
              let formattedData = try? JSONSerialization.data(withJSONObject: jsonObject, options: [.prettyPrinted, .sortedKeys]),
              let formatted = String(data: formattedData, encoding: .utf8) else {
            return nil
        }
        return formatted
    }

    // MARK: - SQL Formatting

    private static let sqlKeywords: [String] = [
        "SELECT", "FROM", "WHERE", "JOIN", "LEFT JOIN", "RIGHT JOIN", "INNER JOIN",
        "OUTER JOIN", "CROSS JOIN", "ON", "AND", "OR", "GROUP BY", "ORDER BY",
        "HAVING", "LIMIT", "OFFSET", "INSERT INTO", "VALUES", "UPDATE", "SET",
        "DELETE FROM", "CREATE TABLE", "ALTER TABLE", "DROP TABLE", "AS",
        "UNION", "UNION ALL", "CASE", "WHEN", "THEN", "ELSE", "END", "IN", "IS NULL", "IS NOT NULL"
    ]

    /// Cleanly capitalizes SQL keywords and breaks primary clauses to new lines
    public func formatSQL(_ sql: String) -> String {
        let formatted = sql.trimmingCharacters(in: .whitespacesAndNewlines)

        // Normalize spaces
        let words = formatted.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        var resultWords: [String] = []

        for word in words {
            let upper = word.uppercased()
            if Self.sqlKeywords.contains(upper) {
                // Check if major clause keyword that deserves newline
                if ["SELECT", "FROM", "WHERE", "GROUP BY", "ORDER BY", "HAVING", "LIMIT", "INSERT INTO", "UPDATE", "DELETE FROM"].contains(upper) {
                    resultWords.append("\n" + upper)
                } else {
                    resultWords.append(upper)
                }
            } else {
                resultWords.append(word)
            }
        }

        return resultWords.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Case Conversion

    public func convertCase(_ text: String, to caseType: CaseType) -> String {
        // Split into words by spaces, underscores, hyphens, and camelCase transitions
        let words = splitIntoWords(text)
        guard !words.isEmpty else { return text }

        switch caseType {
        case .camelCase:
            let first = words[0].lowercased()
            let rest = words.dropFirst().map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }
            return first + rest.joined()

        case .snakeCase:
            return words.map { $0.lowercased() }.joined(separator: "_")

        case .kebabCase:
            return words.map { $0.lowercased() }.joined(separator: "-")

        case .uppercase:
            return text.uppercased()

        case .lowercase:
            return text.lowercased()

        case .titleCase:
            return words.map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }.joined(separator: " ")
        }
    }

    private func splitIntoWords(_ text: String) -> [String] {
        var words: [String] = []
        var currentWord = ""

        for char in text {
            if char == "_" || char == "-" || char == " " {
                if !currentWord.isEmpty {
                    words.append(currentWord)
                    currentWord = ""
                }
            } else if char.isUppercase && !currentWord.isEmpty && currentWord.last?.isUppercase == false {
                words.append(currentWord)
                currentWord = String(char)
            } else {
                currentWord.append(char)
            }
        }

        if !currentWord.isEmpty {
            words.append(currentWord)
        }

        return words
    }

    // MARK: - Base64 Encoding & Decoding

    public func base64Encode(_ text: String) -> String {
        return Data(text.utf8).base64EncodedString()
    }

    public func base64Decode(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = Data(base64Encoded: trimmed),
              let str = String(data: data, encoding: .utf8) else {
            return nil
        }
        return str
    }

    // MARK: - Unix Timestamp Parsing

    public func parseUnixTimestamp(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let seconds = Double(trimmed), seconds > 100000000 && seconds < 5000000000 else {
            return nil
        }

        let date = Date(timeIntervalSince1970: seconds)
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .long
        formatter.timeZone = .current
        return formatter.string(from: date)
    }
}
