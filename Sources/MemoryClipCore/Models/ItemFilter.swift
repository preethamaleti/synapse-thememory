import Foundation

public enum ItemFilter: Hashable, Sendable {
    case all
    case links
    case code
    case text
    case images
    case pinned
    case favorites
    case collection(Int64)

    public var title: String {
        switch self {
        case .all: return "All"
        case .links: return "Links"
        case .code: return "Code"
        case .text: return "Text"
        case .images: return "Images"
        case .pinned: return "Pinned"
        case .favorites: return "Favorites"
        case .collection: return "Collection"
        }
    }

    public var icon: String {
        switch self {
        case .all: return "tray.full"
        case .links: return "link"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .text: return "doc.text"
        case .images: return "photo"
        case .pinned: return "pin.fill"
        case .favorites: return "star.fill"
        case .collection: return "folder"
        }
    }
}
