import Foundation

public enum ContentType: String, Codable, CaseIterable, Sendable {
    case text
    case url
    case code
    case email
    case phone
    case ip
    case json
    case xml
    case sql
    case markdown
    case shell
    case image
    case file
    case other

    public var displayName: String {
        switch self {
        case .text: return "Text"
        case .url: return "URL"
        case .code: return "Code"
        case .email: return "Email"
        case .phone: return "Phone"
        case .ip: return "IP Address"
        case .json: return "JSON"
        case .xml: return "XML"
        case .sql: return "SQL"
        case .markdown: return "Markdown"
        case .shell: return "Terminal"
        case .image: return "Image"
        case .file: return "File"
        case .other: return "Other"
        }
    }

    public var systemImage: String {
        switch self {
        case .text: return "doc.text"
        case .url: return "link"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .email: return "envelope"
        case .phone: return "phone"
        case .ip: return "network"
        case .json: return "curlybraces"
        case .xml: return "chevron.left.slash.chevron.right"
        case .sql: return "cylinder"
        case .markdown: return "text.badge.checkmark"
        case .shell: return "terminal"
        case .image: return "photo"
        case .file: return "folder"
        case .other: return "doc"
        }
    }
}

public struct ClipboardItem: Identifiable, Codable, Hashable, Sendable {
    public var id: Int64?
    public var contentHash: String
    public var contentType: ContentType
    public var contentSubtype: String?
    public var textContent: String?
    public var binaryPath: String?
    public var thumbnailPath: String?
    public var applicationName: String?
    public var applicationBundleId: String?
    public var sourceUrl: String?
    public var createdAt: Date
    public var lastCopiedAt: Date
    public var copyCount: Int
    public var isFavorite: Bool
    public var isPinned: Bool
    public var isSensitive: Bool
    public var collectionId: Int64?
    public var expiresAt: Date?
    public var byteSize: Int

    public init(
        id: Int64? = nil,
        contentHash: String,
        contentType: ContentType,
        contentSubtype: String? = nil,
        textContent: String? = nil,
        binaryPath: String? = nil,
        thumbnailPath: String? = nil,
        applicationName: String? = nil,
        applicationBundleId: String? = nil,
        sourceUrl: String? = nil,
        createdAt: Date = Date(),
        lastCopiedAt: Date = Date(),
        copyCount: Int = 1,
        isFavorite: Bool = false,
        isPinned: Bool = false,
        isSensitive: Bool = false,
        collectionId: Int64? = nil,
        expiresAt: Date? = nil,
        byteSize: Int = 0
    ) {
        self.id = id
        self.contentHash = contentHash
        self.contentType = contentType
        self.contentSubtype = contentSubtype
        self.textContent = textContent
        self.binaryPath = binaryPath
        self.thumbnailPath = thumbnailPath
        self.applicationName = applicationName
        self.applicationBundleId = applicationBundleId
        self.sourceUrl = sourceUrl
        self.createdAt = createdAt
        self.lastCopiedAt = lastCopiedAt
        self.copyCount = copyCount
        self.isFavorite = isFavorite
        self.isPinned = isPinned
        self.isSensitive = isSensitive
        self.collectionId = collectionId
        self.expiresAt = expiresAt
        self.byteSize = byteSize
    }

    /// User-facing preview text
    public var previewText: String {
        if contentType == .image {
            if let text = textContent, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    .replacingOccurrences(of: "\n", with: " ")
                    .replacingOccurrences(of: "\r", with: " ")
                return "🖼️ \(clean)"
            }
            if let dim = contentSubtype, !dim.isEmpty {
                return "Image (\(dim))"
            }
            return "Image"
        }

        guard let text = textContent, !text.isEmpty else {
            return contentType.displayName
        }
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")

        if isSensitive {
            if clean.count <= 4 {
                return "•••• 🔒"
            } else if clean.count <= 8 {
                let start = clean.prefix(2)
                let end = clean.suffix(2)
                return "\(start)•••\(end) 🔒"
            } else {
                let start = clean.prefix(3)
                let end = clean.suffix(4)
                return "\(start)••••••••\(end) 🔒"
            }
        }
        return clean
    }
}
