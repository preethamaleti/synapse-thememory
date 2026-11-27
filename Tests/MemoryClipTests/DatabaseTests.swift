import XCTest
@testable import MemoryClipCore

final class DatabaseTests: XCTestCase {
    var dbManager: DatabaseManager!
    var repository: ClipboardRepository!

    override func setUpWithError() throws {
        dbManager = try DatabaseManager.inMemory()
        repository = ClipboardRepository(database: dbManager.db)
    }

    override func tearDownWithError() throws {
        dbManager = nil
        repository = nil
    }

    func testInsertAndFetch() throws {
        let processor = ClipboardProcessor.shared
        let item = processor.processText("Hello, MemoryClip!", applicationName: "Safari")

        let saved = try repository.insertOrUpdate(item: item)
        XCTAssertNotNil(saved.id)
        XCTAssertEqual(saved.copyCount, 1)

        let items = try repository.fetchRecent()
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.textContent, "Hello, MemoryClip!")
        XCTAssertEqual(items.first?.applicationName, "Safari")
    }

    func testDuplicateDetectionBumpsCopyCount() throws {
        let processor = ClipboardProcessor.shared
        let text = "Repeated Clipboard Item"
        let item1 = processor.processText(text, applicationName: "Xcode")
        let saved1 = try repository.insertOrUpdate(item: item1)
        XCTAssertEqual(saved1.copyCount, 1)

        let item2 = processor.processText(text, applicationName: "Terminal")
        let saved2 = try repository.insertOrUpdate(item: item2)

        XCTAssertEqual(saved2.id, saved1.id)
        XCTAssertEqual(saved2.copyCount, 2)

        let all = try repository.fetchRecent()
        XCTAssertEqual(all.count, 1, "Duplicate items should not create multiple rows")
        XCTAssertEqual(all.first?.copyCount, 2)
    }

    func testFTS5Search() throws {
        let processor = ClipboardProcessor.shared
        _ = try repository.insertOrUpdate(item: processor.processText("FastAPI JWT authentication handler"))
        _ = try repository.insertOrUpdate(item: processor.processText("React useEffect cleanup hook"))
        _ = try repository.insertOrUpdate(item: processor.processText("SELECT * FROM users WHERE active = 1"))

        let fastApiResults = try repository.search(query: "FastAPI")
        XCTAssertEqual(fastApiResults.count, 1)
        XCTAssertEqual(fastApiResults.first?.textContent, "FastAPI JWT authentication handler")

        let authResults = try repository.search(query: "auth")
        XCTAssertEqual(authResults.count, 1)

        let sqlResults = try repository.search(query: "users")
        XCTAssertEqual(sqlResults.count, 1)
    }

    func testPinAndFavoriteToggles() throws {
        let processor = ClipboardProcessor.shared
        let saved = try repository.insertOrUpdate(item: processor.processText("Pinned item"))
        guard let id = saved.id else {
            XCTFail("Missing ID")
            return
        }

        let isPinned = try repository.togglePin(id: id)
        XCTAssertTrue(isPinned)

        let isFav = try repository.toggleFavorite(id: id)
        XCTAssertTrue(isFav)

        let recent = try repository.fetchRecent()
        XCTAssertTrue(recent.first?.isPinned == true)
        XCTAssertTrue(recent.first?.isFavorite == true)
    }

    func testDeleteAndClearHistory() throws {
        let processor = ClipboardProcessor.shared
        let item1 = try repository.insertOrUpdate(item: processor.processText("Item 1"))
        _ = try repository.insertOrUpdate(item: processor.processText("Item 2"))

        try repository.delete(id: item1.id!)
        let itemsAfterDelete = try repository.fetchRecent()
        XCTAssertEqual(itemsAfterDelete.count, 1)
        XCTAssertEqual(itemsAfterDelete.first?.textContent, "Item 2")

        try repository.clearHistory(keepPinnedAndFavorites: false)
        let emptyItems = try repository.fetchRecent()
        XCTAssertEqual(emptyItems.count, 0)
    }
}
