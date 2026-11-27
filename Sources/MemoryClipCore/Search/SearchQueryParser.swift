import Foundation

public struct ParsedQuery: Equatable, Sendable {
    public var rawText: String
    public var freeTextTerms: [String] = []
    public var exactPhrases: [String] = []
    public var appName: String? = nil
    public var contentType: ContentType? = nil
    public var isPinned: Bool? = nil
    public var isFavorite: Bool? = nil
    public var hasOCR: Bool? = nil
    public var afterDate: Date? = nil
    public var beforeDate: Date? = nil

    public init(rawText: String) {
        self.rawText = rawText
    }

    public var isEmpty: Bool {
        freeTextTerms.isEmpty &&
        exactPhrases.isEmpty &&
        appName == nil &&
        contentType == nil &&
        isPinned == nil &&
        isFavorite == nil &&
        hasOCR == nil &&
        afterDate == nil &&
        beforeDate == nil
    }

    public var hasTextQuery: Bool {
        !freeTextTerms.isEmpty || !exactPhrases.isEmpty
    }

    /// Constructs a safe, sanitized FTS5 MATCH query string
    public var ftsMatchString: String? {
        var parts: [String] = []
        for phrase in exactPhrases {
            let escaped = phrase.replacingOccurrences(of: "\"", with: "\"\"")
            parts.append("\"\(escaped)\"")
        }
        for term in freeTextTerms {
            let escaped = term.replacingOccurrences(of: "\"", with: "\"\"")
            parts.append("\"\(escaped)\"*")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }
}

public struct SearchQueryParser: Sendable {
    public static func parse(_ query: String) -> ParsedQuery {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var parsed = ParsedQuery(rawText: trimmed)
        guard !trimmed.isEmpty else { return parsed }

        // Tokenize handling quoted strings and key:value operators
        let tokens = tokenize(trimmed)

        for token in tokens {
            if token.hasPrefix("\"") && token.hasSuffix("\"") && token.count >= 2 {
                let inner = String(token.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
                if !inner.isEmpty {
                    parsed.exactPhrases.append(inner)
                }
            } else if let colonIndex = token.firstIndex(of: ":") {
                let key = String(token[..<colonIndex]).lowercased()
                let value = String(token[token.index(after: colonIndex)...]).trimmingCharacters(in: CharacterSet(charactersIn: "\""))

                switch key {
                case "app":
                    if !value.isEmpty {
                        parsed.appName = value
                    }

                case "type":
                    parsed.contentType = parseContentType(value)

                case "is":
                    switch value.lowercased() {
                    case "pinned", "pin":
                        parsed.isPinned = true
                    case "unpinned":
                        parsed.isPinned = false
                    case "fav", "favorite", "starred":
                        parsed.isFavorite = true
                    case "unfavorite":
                        parsed.isFavorite = false
                    default:
                        break
                    }

                case "has":
                    switch value.lowercased() {
                    case "ocr", "text":
                        parsed.hasOCR = true
                    case "link", "url":
                        parsed.contentType = .url
                    case "code":
                        parsed.contentType = .code
                    case "image", "photo":
                        parsed.contentType = .image
                    default:
                        break
                    }

                case "after":
                    parsed.afterDate = parseRelativeDate(value)

                case "before":
                    parsed.beforeDate = parseRelativeDate(value)

                default:
                    // Unknown operator, treat as regular text term
                    parsed.freeTextTerms.append(token)
                }
            } else {
                parsed.freeTextTerms.append(token)
            }
        }

        return parsed
    }

    private static func tokenize(_ input: String) -> [String] {
        var tokens: [String] = []
        var currentToken = ""
        var insideQuotes = false

        for char in input {
            if char == "\"" {
                insideQuotes.toggle()
                currentToken.append(char)
            } else if (char == " " || char == "\t") && !insideQuotes {
                if !currentToken.isEmpty {
                    tokens.append(currentToken)
                    currentToken = ""
                }
            } else {
                currentToken.append(char)
            }
        }

        if !currentToken.isEmpty {
            tokens.append(currentToken)
        }

        return tokens
    }

    private static func parseContentType(_ value: String) -> ContentType? {
        switch value.lowercased() {
        case "text", "txt": return .text
        case "url", "link", "links": return .url
        case "code": return .code
        case "email": return .email
        case "phone": return .phone
        case "ip": return .ip
        case "json": return .json
        case "xml", "html": return .xml
        case "sql": return .sql
        case "markdown", "md": return .markdown
        case "shell", "sh", "bash", "terminal": return .shell
        case "image", "img", "photo", "screenshot": return .image
        case "file": return .file
        default: return ContentType(rawValue: value.lowercased())
        }
    }

    private static func parseRelativeDate(_ value: String) -> Date? {
        let calendar = Calendar.current
        let now = Date()

        switch value.lowercased() {
        case "today":
            return calendar.startOfDay(for: now)
        case "yesterday":
            if let yesterday = calendar.date(byAdding: .day, value: -1, to: now) {
                return calendar.startOfDay(for: yesterday)
            }
            return nil
        case "week", "7d", "7days":
            return calendar.date(byAdding: .day, value: -7, to: now)
        case "month", "30d", "30days":
            return calendar.date(byAdding: .day, value: -30, to: now)
        default:
            if value.hasSuffix("d"), let days = Int(value.dropLast()) {
                return calendar.date(byAdding: .day, value: -days, to: now)
            }
            if value.hasSuffix("h"), let hours = Int(value.dropLast()) {
                return calendar.date(byAdding: .hour, value: -hours, to: now)
            }
            return nil
        }
    }
}
