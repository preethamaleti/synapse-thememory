import Foundation

public struct ClipCollection: Identifiable, Codable, Hashable, Sendable {
    public var id: Int64?
    public var name: String
    public var icon: String?
    public var color: String?
    public var createdAt: Date

    public init(
        id: Int64? = nil,
        name: String,
        icon: String? = "folder",
        color: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.color = color
        self.createdAt = createdAt
    }
}
