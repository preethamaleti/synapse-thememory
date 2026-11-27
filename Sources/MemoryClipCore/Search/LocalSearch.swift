import Foundation

public final class LocalSearch: @unchecked Sendable {
    private let repository: ClipboardRepository

    public init(repository: ClipboardRepository) {
        self.repository = repository
    }

    public func search(query: String, filter: ItemFilter = .all, limit: Int = 50) throws -> [ClipboardItem] {
        return try repository.search(query: query, filter: filter, limit: limit)
    }

    public func parseQuery(_ query: String) -> ParsedQuery {
        return SearchQueryParser.parse(query)
    }

    public func fetchRecent(filter: ItemFilter = .all, limit: Int = 50) throws -> [ClipboardItem] {
        return try repository.fetchRecent(filter: filter, limit: limit)
    }
}
