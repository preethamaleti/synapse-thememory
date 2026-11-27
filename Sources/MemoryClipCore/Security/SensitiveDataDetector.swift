import Foundation

public struct SensitiveDataDetector: Sendable {
    public static let shared = SensitiveDataDetector()

    private let regexes: [NSRegularExpression]

    public init() {
        let patterns = [
            // AWS Access Key ID
            #"AKIA[0-9A-Z]{16}"#,
            // Private Keys
            #"-----BEGIN (?:RSA |EC |OPENSSH |DSA |PGP )?PRIVATE KEY-----"#,
            // JWT (three base64 segments separated by dots)
            #"^[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{15,}$"#,
            // GitHub personal access token
            #"(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{36}"#,
            #"github_pat_[A-Za-z0-9_]{50,}"#,
            // Stripe API key
            #"(?:sk|rk)_live_[0-9a-zA-Z]{24,}"#,
            // Generic token assignment: api_key=xyz, secret_key: xyz
            #"(?i)(?:api[_-]?key|secret[_-]?key|auth[_-]?token|access[_-]?token|client[_-]?secret)\s*[:=]\s*['"]?[A-Za-z0-9_\-]{16,}"#,
            // Password fields
            #"(?i)(?:password|passwd|pwd)\s*[:=]\s*\S{6,}"#,
            // Bearer Token
            #"(?i)bearer\s+[a-zA-Z0-9_\-\.]{25,}"#
        ]

        self.regexes = patterns.compactMap {
            try? NSRegularExpression(pattern: $0, options: [])
        }
    }

    public func isSensitive(text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        let range = NSRange(location: 0, length: (trimmed as NSString).length)
        for regex in regexes {
            if regex.firstMatch(in: trimmed, options: [], range: range) != nil {
                return true
            }
        }

        // Luhn check for potential credit cards (13 to 19 digits)
        let digitsOnly = trimmed.filter { $0.isNumber }
        if (13...19).contains(digitsOnly.count) && digitsOnly == trimmed.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "-", with: "") {
            if passesLuhnCheck(digitsOnly) {
                return true
            }
        }

        return false
    }

    private func passesLuhnCheck(_ number: String) -> Bool {
        var sum = 0
        let reversedCharacters = number.reversed()
        for (index, char) in reversedCharacters.enumerated() {
            guard let digit = Int(String(char)) else { return false }
            if index % 2 == 1 {
                let doubled = digit * 2
                sum += doubled > 9 ? (doubled - 9) : doubled
            } else {
                sum += digit
            }
        }
        return sum % 10 == 0
    }
}
