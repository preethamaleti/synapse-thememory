import Foundation
import AppKit
import NaturalLanguage
import MemoryClipCore

@main
struct TestRunner {
    static func main() {
        print("========================================")
        print(" Running MemoryClip Test Suite (Phase 5)")
        print("========================================")

        var passed = 0
        var failed = 0

        func runTest(_ name: String, _ testBlock: () throws -> Void) {
            print("▶ Running \(name)...", terminator: " ")
            let start = DispatchTime.now()
            do {
                try testBlock()
                let end = DispatchTime.now()
                let nano = end.uptimeNanoseconds - start.uptimeNanoseconds
                let ms = Double(nano) / 1_000_000.0
                print("✅ PASSED (\(String(format: "%.2f", ms)) ms)")
                passed += 1
            } catch {
                print("❌ FAILED: \(error)")
                failed += 1
            }
        }

        func assert(_ condition: Bool, _ message: String = "Assertion failed") throws {
            if !condition {
                throw NSError(domain: "TestFailure", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
            }
        }

        func assertEqual<T: Equatable>(_ a: T, _ b: T, _ message: String = "") throws {
            if a != b {
                throw NSError(domain: "TestFailure", code: 1, userInfo: [NSLocalizedDescriptionKey: "\(message) Expected '\(b)', got '\(a)'"])
            }
        }

        // --- Database Tests ---
        runTest("Database: Insert & Fetch") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            let item = processor.processText("Hello, MemoryClip!", applicationName: "Safari")
            let saved = try repo.insertOrUpdate(item: item)

            try assert(saved.id != nil, "Item ID should not be nil")
            try assertEqual(saved.copyCount, 1)

            let recent = try repo.fetchRecent()
            try assertEqual(recent.count, 1)
            try assertEqual(recent.first?.textContent, "Hello, MemoryClip!")
            try assertEqual(recent.first?.applicationName, "Safari")
        }

        runTest("Database: Duplicate Detection & Increment") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            let text = "Repeated Copy"
            let item1 = processor.processText(text, applicationName: "Xcode")
            let saved1 = try repo.insertOrUpdate(item: item1)
            try assertEqual(saved1.copyCount, 1)

            let item2 = processor.processText(text, applicationName: "Terminal")
            let saved2 = try repo.insertOrUpdate(item: item2)

            try assertEqual(saved2.id, saved1.id, "ID should match for duplicates")
            try assertEqual(saved2.copyCount, 2, "Copy count should be incremented")

            let all = try repo.fetchRecent()
            try assertEqual(all.count, 1, "Duplicate should not create duplicate rows")
        }

        runTest("Database: Full Text Search (FTS5)") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            _ = try repo.insertOrUpdate(item: processor.processText("FastAPI JWT authentication handler"))
            _ = try repo.insertOrUpdate(item: processor.processText("React useEffect cleanup hook"))
            _ = try repo.insertOrUpdate(item: processor.processText("SELECT * FROM users WHERE active = 1"))

            let fastApiResults = try repo.search(query: "FastAPI")
            try assertEqual(fastApiResults.count, 1)
            try assertEqual(fastApiResults.first?.textContent, "FastAPI JWT authentication handler")

            let authResults = try repo.search(query: "auth")
            try assertEqual(authResults.count, 1)

            let sqlResults = try repo.search(query: "users")
            try assertEqual(sqlResults.count, 1)
        }

        runTest("Database: Toggle Pin & Favorite") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            let saved = try repo.insertOrUpdate(item: processor.processText("Important note"))
            guard let id = saved.id else { throw NSError(domain: "Test", code: 1) }

            let isPinned = try repo.togglePin(id: id)
            try assert(isPinned, "Item should be pinned")

            let isFav = try repo.toggleFavorite(id: id)
            try assert(isFav, "Item should be favorited")

            let items = try repo.fetchRecent()
            try assertEqual(items.first?.isPinned, true)
            try assertEqual(items.first?.isFavorite, true)
        }

        // --- Phase 2: Category Filter Tests ---
        runTest("Phase 2: Filter Tabs (Links, Code, Pinned)") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            let linkItem = try repo.insertOrUpdate(item: processor.processText("https://swift.org"))
            let codeItem = try repo.insertOrUpdate(item: processor.processText("func hello() -> String { return \"world\" }"))
            _ = try repo.insertOrUpdate(item: processor.processText("Just a regular meeting note"))

            _ = try repo.togglePin(id: codeItem.id!)

            let linksOnly = try repo.fetchRecent(filter: .links)
            try assertEqual(linksOnly.count, 1)
            try assertEqual(linksOnly.first?.id, linkItem.id)

            let codeOnly = try repo.fetchRecent(filter: .code)
            try assertEqual(codeOnly.count, 1)
            try assertEqual(codeOnly.first?.id, codeItem.id)

            let pinnedOnly = try repo.fetchRecent(filter: .pinned)
            try assertEqual(pinnedOnly.count, 1)
            try assertEqual(pinnedOnly.first?.id, codeItem.id)

            // Filtered search
            let searchCode = try repo.search(query: "hello", filter: .code)
            try assertEqual(searchCode.count, 1)

            let searchLinks = try repo.search(query: "hello", filter: .links)
            try assertEqual(searchLinks.count, 0)
        }

        // --- Phase 2: Collections Tests ---
        runTest("Phase 2: Collections CRUD & Assignment") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            let col = try repo.createCollection(name: "Development", icon: "hammer")
            try assert(col.id != nil, "Collection should have an ID")

            let collections = try repo.fetchCollections()
            try assertEqual(collections.count, 1)
            try assertEqual(collections.first?.name, "Development")

            let item = try repo.insertOrUpdate(item: processor.processText("docker-compose up -d"))
            try repo.assignItem(id: item.id!, toCollection: col.id)

            let colItems = try repo.fetchRecent(filter: .collection(col.id!))
            try assertEqual(colItems.count, 1)
            try assertEqual(colItems.first?.id, item.id)

            try repo.deleteCollection(id: col.id!)
            let afterDelete = try repo.fetchCollections()
            try assertEqual(afterDelete.count, 0)

            let unlinked = try repo.fetchRecent()
            try assertEqual(unlinked.first?.collectionId, nil, "Item should be unlinked after collection delete")
        }

        // --- Phase 2: Excluded Applications Tests ---
        runTest("Phase 2: Excluded Applications Filtering") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)

            try repo.addExcludedApp(bundleId: "com.test.secretbank", displayName: "SecretBank")
            try assert(repo.isAppExcluded(bundleId: "com.test.secretbank"), "App should be marked excluded")

            // Default password manager exclusions
            try assert(repo.isAppExcluded(bundleId: "com.1password.1password"), "1Password should be excluded by default")
            try assert(repo.isAppExcluded(bundleId: "com.bitwarden.desktop"), "Bitwarden should be excluded by default")
            try assert(!repo.isAppExcluded(bundleId: "com.apple.Safari"), "Safari should not be excluded")

            try repo.removeExcludedApp(bundleId: "com.test.secretbank")
            try assert(!repo.isAppExcluded(bundleId: "com.test.secretbank"), "App should no longer be excluded")
        }

        // --- Phase 2: Retention Purge & Storage Policy Tests ---
        runTest("Phase 2: Retention Purge Preserving Pinned & Favorites") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            _ = try repo.insertOrUpdate(item: processor.processText("Regular old note"))
            let pinned = try repo.insertOrUpdate(item: processor.processText("Pinned valuable snippet"))
            let favorite = try repo.insertOrUpdate(item: processor.processText("Favorite snippet"))

            _ = try repo.togglePin(id: pinned.id!)
            _ = try repo.toggleFavorite(id: favorite.id!)

            // Artificially age the records in SQLite
            let pastTime = Date().timeIntervalSince1970 - (40 * 86400) // 40 days ago
            try dbManager.db.execute(sql: "UPDATE clipboard_items SET last_copied_at = \(pastTime);")

            // Purge items older than 30 days
            let purgedCount = try repo.purgeExpired(retentionDays: 30)
            try assertEqual(purgedCount, 1, "Only the 1 unpinned, non-favorite item should be purged")

            let remaining = try repo.fetchRecent()
            try assertEqual(remaining.count, 2, "Pinned and favorites must survive retention purge")
            try assert(remaining.contains(where: { $0.id == pinned.id }), "Pinned survived")
            try assert(remaining.contains(where: { $0.id == favorite.id }), "Favorite survived")
        }

        // --- Processor Tests ---
        runTest("Processor: URL Detection") {
            let proc = ClipboardProcessor.shared
            let (t1, host1) = proc.detectContentType(for: "https://github.com/apple/swift")
            try assertEqual(t1, .url)
            try assertEqual(host1, "github.com")

            let (t2, _) = proc.detectContentType(for: "http://localhost:8080/health")
            try assertEqual(t2, .url)
        }

        runTest("Processor: Email & IP Detection") {
            let proc = ClipboardProcessor.shared
            let (tEmail, _) = proc.detectContentType(for: "developer@memoryclip.com")
            try assertEqual(tEmail, .email)

            let (tIP, _) = proc.detectContentType(for: "192.168.1.100")
            try assertEqual(tIP, .ip)
        }

        runTest("Processor: JSON & SQL Detection") {
            let proc = ClipboardProcessor.shared
            let (tJson, _) = proc.detectContentType(for: "{\"key\": \"value\", \"count\": 42}")
            try assertEqual(tJson, .json)

            let (tSql, _) = proc.detectContentType(for: "SELECT id, name FROM users;")
            try assertEqual(tSql, .sql)
        }

        runTest("Processor: Sensitive Data Detection & Masking") {
            let detector = SensitiveDataDetector.shared
            let proc = ClipboardProcessor.shared

            // AWS key
            try assert(detector.isSensitive(text: "AKIAIOSFODNN7EXAMPLE"), "Should detect AWS key")
            let awsItem = proc.processText("AKIAIOSFODNN7EXAMPLE")
            try assert(awsItem.previewText.contains("AKI"), "Should show first 3 chars")
            try assert(awsItem.previewText.contains("MPLE"), "Should show last 4 chars")
            try assert(awsItem.previewText.contains("••••"), "Should mask middle")

            // Private key
            try assert(detector.isSensitive(text: "-----BEGIN PRIVATE KEY-----\nMIIE...\n-----END PRIVATE KEY-----"), "Should detect private key")

            // Password pattern
            try assert(detector.isSensitive(text: "password: MySuperSecretPass123!"), "Should detect password")

            // Normal text
            try assert(!detector.isSensitive(text: "Plain everyday text note"), "Should NOT flag normal text")
        }

        runTest("Processor: Sensitive Items Not Indexed in FTS5") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            let secretItem = processor.processText("AKIAIOSFODNN7EXAMPLE MySecretKey")
            try assert(secretItem.isSensitive, "Item should be marked sensitive")

            _ = try repo.insertOrUpdate(item: secretItem)

            // Should NOT be found via FTS
            let searchResults = try repo.search(query: "AKIAIOSFODNN7EXAMPLE")
            try assertEqual(searchResults.count, 0, "Sensitive items must not be searchable via FTS5")
        }

        // --- Phase 3: Image Storage & On-Demand OCR Tests ---
        runTest("Phase 3: Image Storage & Thumbnail Generation") {
            let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            let storage = ImageStorageManager(baseDirectory: tempDir.appendingPathComponent("blobs", isDirectory: true))

            // Create test bitmap data (300x200)
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: 300,
                pixelsHigh: 200,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 300 * 4,
                bitsPerPixel: 32
            )!
            let pngData = rep.representation(using: .png, properties: [:])!
            let hash = ClipboardProcessor.shared.sha256(data: pngData)

            let (binPath, thumbPath, bytes, dimensions) = try storage.saveImage(imageData: pngData, hash: hash)
            try assertEqual(dimensions, "300×200")
            try assert(bytes > 0, "Saved byte size should be greater than 0")

            // Verify files exist
            let binURL = storage.resolveURL(for: binPath)
            let thumbURL = storage.resolveURL(for: thumbPath)
            try assert(FileManager.default.fileExists(atPath: binURL.path), "Full image file must exist")
            try assert(FileManager.default.fileExists(atPath: thumbURL.path), "Thumbnail file must exist")

            // Verify loading
            let loaded = storage.loadImage(at: binPath)
            try assert(loaded != nil, "Image should load from disk")

            // Cleanup temp dir
            try? FileManager.default.removeItem(at: tempDir)
        }

        runTest("Phase 3: .images Category Filter") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            _ = try repo.insertOrUpdate(item: processor.processText("Text note"))
            _ = try repo.insertOrUpdate(item: processor.processText("https://example.com"))

            let imageItem = ClipboardItem(
                contentHash: "dummy_image_hash",
                contentType: .image,
                contentSubtype: "800×600",
                binaryPath: "blobs/images/dummy.jpg",
                thumbnailPath: "blobs/thumbnails/dummy_thumb.jpg",
                byteSize: 45000
            )
            let savedImage = try repo.insertOrUpdate(item: imageItem)

            let imagesOnly = try repo.fetchRecent(filter: .images)
            try assertEqual(imagesOnly.count, 1)
            try assertEqual(imagesOnly.first?.id, savedImage.id)
            try assertEqual(imagesOnly.first?.previewText, "Image (800×600)")
        }

        runTest("Phase 3: OCR Text Update & FTS5 Search Integration") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)

            let imageItem = ClipboardItem(
                contentHash: "invoice_screenshot_hash",
                contentType: .image,
                contentSubtype: "1280×720",
                binaryPath: "blobs/images/invoice.jpg",
                thumbnailPath: "blobs/thumbnails/invoice_thumb.jpg",
                byteSize: 52000
            )
            let saved = try repo.insertOrUpdate(item: imageItem)
            guard let id = saved.id else { throw NSError(domain: "Test", code: 1) }

            // Initially, search for "Receipt" yields 0
            let beforeSearch = try repo.search(query: "Receipt")
            try assertEqual(beforeSearch.count, 0)

            // Perform OCR update
            let ocrExtracted = "Receipt #49281 Paid in full Total: $120.00"
            try repo.updateOCRText(id: id, text: ocrExtracted)

            // Verify item previewText now reflects OCR text
            let fetched = try repo.fetchRecent()
            try assert(fetched.first?.previewText.contains("Receipt #49281") == true, "previewText should show OCR text")

            // Verify FTS5 now indexes the image item based on recognized text!
            let ftsResults = try repo.search(query: "Receipt")
            try assertEqual(ftsResults.count, 1, "Image with OCR text should be found via FTS5")
            try assertEqual(ftsResults.first?.id, id)
        }

        runTest("Phase 3: Image Blob Disk Cleanup on Delete") {
            let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            let storage = ImageStorageManager(baseDirectory: tempDir.appendingPathComponent("blobs", isDirectory: true))

            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: 100,
                pixelsHigh: 100,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 100 * 4,
                bitsPerPixel: 32
            )!
            let pngData = rep.representation(using: .png, properties: [:])!
            let hash = "cleanup_test_hash"

            let (binPath, thumbPath, _, _) = try storage.saveImage(imageData: pngData, hash: hash)
            let binURL = storage.resolveURL(for: binPath)
            let thumbURL = storage.resolveURL(for: thumbPath)
            try assert(FileManager.default.fileExists(atPath: binURL.path))

            // Delete files using storage manager
            storage.deleteImage(at: binPath)
            storage.deleteImage(at: thumbPath)
            try assert(!FileManager.default.fileExists(atPath: binURL.path), "Full image should be deleted")
            try assert(!FileManager.default.fileExists(atPath: thumbURL.path), "Thumbnail should be deleted")

            try? FileManager.default.removeItem(at: tempDir)
        }

        // --- Phase 4: Advanced Search & Metadata Filters Tests ---
        runTest("Phase 4: SearchQueryParser Tokenization & Operators") {
            let input = "app:Safari type:code is:pinned has:ocr \"exact phrase\" search term"
            let parsed = SearchQueryParser.parse(input)

            try assertEqual(parsed.appName, "Safari")
            try assertEqual(parsed.contentType, .code)
            try assertEqual(parsed.isPinned, true)
            try assertEqual(parsed.hasOCR, true)
            try assertEqual(parsed.exactPhrases, ["exact phrase"])
            try assertEqual(parsed.freeTextTerms, ["search", "term"])
            try assertEqual(parsed.ftsMatchString, "\"exact phrase\" \"search\"* \"term\"*")
        }

        runTest("Phase 4: Search by Application Operator (app:Safari, app:Xcode)") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            _ = try repo.insertOrUpdate(item: processor.processText("Safari Web Research", applicationName: "Safari"))
            _ = try repo.insertOrUpdate(item: processor.processText("func testInXcode() {}", applicationName: "Xcode"))
            _ = try repo.insertOrUpdate(item: processor.processText("brew install sqlite", applicationName: "Terminal"))

            // Operator-only search (app:Safari)
            let safariOnly = try repo.search(query: "app:Safari")
            try assertEqual(safariOnly.count, 1)
            try assertEqual(safariOnly.first?.applicationName, "Safari")

            // Combined text + operator search (app:Xcode func)
            let xcodeFunc = try repo.search(query: "app:Xcode func")
            try assertEqual(xcodeFunc.count, 1)
            try assertEqual(xcodeFunc.first?.applicationName, "Xcode")

            let noMatch = try repo.search(query: "app:Terminal safari")
            try assertEqual(noMatch.count, 0)
        }

        runTest("Phase 4: Search by Content Type Operator (type:image, type:code)") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            _ = try repo.insertOrUpdate(item: processor.processText("const pi = 3.14159;"))
            _ = try repo.insertOrUpdate(item: processor.processText("Just plain meeting notes"))
            let img = ClipboardItem(
                contentHash: "hash_test_image_4",
                contentType: .image,
                contentSubtype: "640×480",
                binaryPath: "blobs/images/test4.jpg",
                thumbnailPath: "blobs/thumbnails/test4_thumb.jpg",
                byteSize: 32000
            )
            _ = try repo.insertOrUpdate(item: img)

            let images = try repo.search(query: "type:image")
            try assertEqual(images.count, 1)
            try assertEqual(images.first?.contentType, .image)

            let codes = try repo.search(query: "type:code")
            try assertEqual(codes.count, 1)
            try assertEqual(codes.first?.contentType, .code)
        }

        runTest("Phase 4: Exact Phrase Search (\"...\")") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            _ = try repo.insertOrUpdate(item: processor.processText("let status = active && verified;"))
            _ = try repo.insertOrUpdate(item: processor.processText("user is active but verified status is missing"))

            // Exact phrase match
            let exact = try repo.search(query: "\"active && verified\"")
            try assertEqual(exact.count, 1)
            try assert(exact.first?.textContent?.contains("active && verified") == true)
        }

        runTest("Phase 4: Flag Operators (is:pinned, is:fav, has:ocr)") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            let note1 = try repo.insertOrUpdate(item: processor.processText("Note one"))
            let note2 = try repo.insertOrUpdate(item: processor.processText("Note two"))
            _ = try repo.togglePin(id: note1.id!)
            _ = try repo.toggleFavorite(id: note2.id!)

            let imgWithOCR = ClipboardItem(
                contentHash: "ocr_receipt_test_hash",
                contentType: .image,
                contentSubtype: "800×600",
                textContent: "Receipt #1029 Paid in full",
                binaryPath: "blobs/images/r.jpg",
                thumbnailPath: "blobs/thumbnails/r_thumb.jpg",
                byteSize: 28000
            )
            _ = try repo.insertOrUpdate(item: imgWithOCR)

            let pinnedResults = try repo.search(query: "is:pinned")
            try assertEqual(pinnedResults.count, 1)
            try assertEqual(pinnedResults.first?.id, note1.id)

            let favResults = try repo.search(query: "is:fav")
            try assertEqual(favResults.count, 1)
            try assertEqual(favResults.first?.id, note2.id)

            let ocrResults = try repo.search(query: "has:ocr Receipt")
            try assertEqual(ocrResults.count, 1)
            try assertEqual(ocrResults.first?.contentType, .image)
        }

        // --- Phase 5: On-Demand AI & Smart Actions Tests ---
        runTest("Phase 5: URL Tracking Parameter Cleaner") {
            let service = SmartTextService.shared
            let dirtyURL = "https://example.com/product?item=42&utm_source=twitter&utm_medium=social&fbclid=IwAR123&ref=home"
            let cleaned = service.cleanURL(dirtyURL)

            try assert(cleaned.contains("item=42"), "Essential parameter must be preserved")
            try assert(!cleaned.contains("utm_source"), "utm_source must be stripped")
            try assert(!cleaned.contains("utm_medium"), "utm_medium must be stripped")
            try assert(!cleaned.contains("fbclid"), "fbclid must be stripped")
            try assert(!cleaned.contains("ref="), "ref must be stripped")
        }

        runTest("Phase 5: JSON & SQL Formatting") {
            let service = SmartTextService.shared

            // JSON Formatting
            let minified = "{\"users\":[{\"id\":1,\"active\":true}],\"status\":\"ok\"}"
            guard let formattedJSON = service.formatJSON(minified) else {
                throw NSError(domain: "Test", code: 1, userInfo: [NSLocalizedDescriptionKey: "JSON formatting failed"])
            }
            try assert(formattedJSON.contains("\n"), "Formatted JSON must contain newlines")
            try assert(formattedJSON.contains("  \"status\" : \"ok\""), "Formatted JSON must be indented")

            // SQL Formatting
            let rawSQL = "select id, name from users where active = 1 order by id desc"
            let formattedSQL = service.formatSQL(rawSQL)
            try assert(formattedSQL.contains("SELECT"), "Keywords must be capitalized")
            try assert(formattedSQL.contains("FROM"), "FROM must be capitalized")
            try assert(formattedSQL.contains("WHERE"), "WHERE must be capitalized")
        }

        runTest("Phase 5: Case Conversions") {
            let service = SmartTextService.shared
            let text = "hello_world_variable"

            try assertEqual(service.convertCase(text, to: .camelCase), "helloWorldVariable")
            try assertEqual(service.convertCase("helloWorldVariable", to: .snakeCase), "hello_world_variable")
            try assertEqual(service.convertCase(text, to: .kebabCase), "hello-world-variable")
            try assertEqual(service.convertCase(text, to: .titleCase), "Hello World Variable")
            try assertEqual(service.convertCase(text, to: .uppercase), "HELLO_WORLD_VARIABLE")
        }

        runTest("Phase 5: Base64 & Timestamp Tools") {
            let service = SmartTextService.shared

            let plain = "MemoryClip Smart Clipboard"
            let encoded = service.base64Encode(plain)
            let decoded = service.base64Decode(encoded)
            try assertEqual(decoded, plain, "Base64 decode must match original plain text")

            let timestamp = "1700000000"
            let dateStr = service.parseUnixTimestamp(timestamp)
            try assert(dateStr != nil, "Unix timestamp must parse successfully")
            try assert(dateStr?.contains("2023") == true, "Date must contain year 2023")
        }

        runTest("Phase 5: Entity Extraction (URLs, Emails, IPs, Colors)") {
            let extractor = EntityExtractionService.shared
            let sample = """
            Contact support at help@memoryclip.com or admin@test.org.
            Visit https://github.com/apple/swift for details.
            Server IP is 192.168.1.100 and theme accent is #3b82f6.
            """
            let entities = extractor.extractAll(from: sample)

            try assert(entities.contains(where: { $0.type == "Email" && $0.value == "help@memoryclip.com" }), "Found email 1")
            try assert(entities.contains(where: { $0.type == "Email" && $0.value == "admin@test.org" }), "Found email 2")
            try assert(entities.contains(where: { $0.type == "URL" && $0.value.contains("github.com") }), "Found URL")
            try assert(entities.contains(where: { $0.type == "IP" && $0.value == "192.168.1.100" }), "Found IP")
            try assert(entities.contains(where: { $0.type == "Color" && $0.value == "#3b82f6" }), "Found Color")
        }

        runTest("Phase 5: Local Extractive Summarizer (Apple NaturalLanguage)") {
            let summarizer = LocalSummarizerService.shared
            let article = """
            MemoryClip is a lightweight clipboard manager for macOS designed to run with minimal resources.
            It uses an event-driven architecture to ensure that background CPU usage remains at zero percent.
            Unlike other heavy clipboard utilities that run continuous background loops, MemoryClip processes data lazily.
            All indexing is performed using SQLite and FTS5 for sub-millisecond search latency.
            On-demand smart actions allow users to format code, clean URLs, and extract text only when requested.
            """
            let keyPoints = summarizer.summarize(text: article, maxSentences: 2)

            try assert(keyPoints.count == 2, "Should extract exactly 2 key points")
            try assert(keyPoints.first?.contains("MemoryClip") == true, "First point should identify MemoryClip")
        }

        // --- Phase 6: Storage Metrics & Maintenance Tests ---
        runTest("Phase 6: Storage Metrics Calculation & Vacuum/Optimize") {
            let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: tempDir) }

            let dbPath = tempDir.appendingPathComponent("clipboard.db").path
            let dbManager = try DatabaseManager(databasePath: dbPath)
            let db = dbManager.db

            let repo = ClipboardRepository(database: db)
            _ = try repo.insertOrUpdate(item: ClipboardItem(
                contentHash: "metric_test_hash",
                contentType: .text,
                textContent: "Test content for storage metrics",
                byteSize: 32
            ))

            let metrics = StorageMetricsService.shared.getMetrics(database: db, customAppSupportDir: tempDir)
            try assert(metrics.databaseSizeBytes > 0, "Database size should be non-zero")
            try assertEqual(metrics.itemCount, 1, "Item count should match inserted records")
            try assert(!metrics.databaseSizeFormatted.isEmpty, "Formatted size should not be empty")

            // Test vacuum & optimize
            try StorageMetricsService.shared.vacuumAndOptimize(database: db)
        }

        runTest("Phase 6: Storage Orphan Blobs Pruning") {
            let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: tempDir) }

            let dbPath = tempDir.appendingPathComponent("clipboard.db").path
            let dbManager = try DatabaseManager(databasePath: dbPath)
            let db = dbManager.db

            let repo = ClipboardRepository(database: db)

            // Setup blobs directory
            let blobsDir = tempDir.appendingPathComponent("blobs/images", isDirectory: true)
            try FileManager.default.createDirectory(at: blobsDir, withIntermediateDirectories: true)

            // 1. Create an active file referenced by DB
            let activeFile = blobsDir.appendingPathComponent("active.jpg")
            try Data("active-image".utf8).write(to: activeFile)
            _ = try repo.insertOrUpdate(item: ClipboardItem(
                contentHash: "active_hash",
                contentType: .image,
                binaryPath: "blobs/images/active.jpg",
                byteSize: 12
            ))

            // 2. Create an orphaned file NOT referenced by DB
            let orphanFile = blobsDir.appendingPathComponent("orphan.jpg")
            try Data("orphan-image".utf8).write(to: orphanFile)
            try assert(FileManager.default.fileExists(atPath: orphanFile.path))

            // 3. Prune
            let pruned = try StorageMetricsService.shared.pruneOrphanedBlobs(database: db, customAppSupportDir: tempDir)
            try assertEqual(pruned, 1, "Should prune exactly 1 orphan file")
            try assert(!FileManager.default.fileExists(atPath: orphanFile.path), "Orphan file must be deleted")
            try assert(FileManager.default.fileExists(atPath: activeFile.path), "Active referenced file must be preserved")
        }

        runTest("Phase 6: Launch at Login Status Query") {
            let status = LaunchAtLoginManager.shared.status
            // Status must be one of the known enum states
            try assert(status == .enabled || status == .notRegistered || status == .requiresApproval || status == .unsupported, "Status should be valid")
        }

        runTest("Bugfix: Image Capture Priority Over Text (No Image Name Copying)") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let monitor = ClipboardMonitor(repository: repo)

            // Create valid 10x10 image data
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: 10,
                pixelsHigh: 10,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 10 * 4,
                bitsPerPixel: 32
            )!
            let pngData = rep.representation(using: .png, properties: [:])!

            // Populate pasteboard with BOTH image data AND a text representation of the filename (like Finder / browsers do)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setData(pngData, forType: .png)
            NSPasteboard.general.setString("Screenshot_2026_test.png", forType: .string)

            monitor.checkPasteboard()

            let recent = try repo.fetchRecent(limit: 5)
            try assert(!recent.isEmpty, "Item should be captured")
            let captured = recent.first!

            try assertEqual(captured.contentType, .image, "Captured item must be an image, NOT text")
            try assert(captured.textContent == nil, "Image textContent must be nil")
            try assert(captured.previewText.contains("Image"), "Preview should show Image, not filename")
        }

        runTest("Bugfix: Copying 4 Different Image Files Creates 4 Distinct Items") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let monitor = ClipboardMonitor(repository: repo)

            let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: tempDir) }

            // Create a fake generic Finder icon data (which Finder shares for all files)
            let fakeFinderIcon = Data("fake_generic_finder_icon_data_1024x1024".utf8)

            // Create 4 distinct image files on disk
            var fileURLs: [URL] = []
            for i in 1...4 {
                let rep = NSBitmapImageRep(
                    bitmapDataPlanes: nil,
                    pixelsWide: 20 + i,
                    pixelsHigh: 20 + i,
                    bitsPerSample: 8,
                    samplesPerPixel: 4,
                    hasAlpha: true,
                    isPlanar: false,
                    colorSpaceName: .deviceRGB,
                    bytesPerRow: (20 + i) * 4,
                    bitsPerPixel: 32
                )!
                let pngData = rep.representation(using: .png, properties: [:])!
                let fileURL = tempDir.appendingPathComponent("image_\(i).png")
                try pngData.write(to: fileURL)
                fileURLs.append(fileURL)
            }

            // Simulate copying each file in Finder
            for url in fileURLs {
                NSPasteboard.general.clearContents()
                // Finder sets the file URL
                NSPasteboard.general.writeObjects([url as NSURL])
                // Finder also sets the generic file icon on the pasteboard
                NSPasteboard.general.setData(fakeFinderIcon, forType: .png)
                // Finder also sets the file name string
                NSPasteboard.general.setString(url.lastPathComponent, forType: .string)

                monitor.checkPasteboard()
            }

            let recent = try repo.fetchRecent(limit: 10)
            try assertEqual(recent.count, 4, "Must capture all 4 distinct image files separately")

            // Verify each item is an image and has copyCount = 1 (no duplicate collapse)
            for item in recent {
                try assertEqual(item.contentType, .image, "Every item must be an image")
                try assertEqual(item.copyCount, 1, "Every item must have copyCount = 1")
            }

            // Verify all 4 hashes are unique
            let uniqueHashes = Set(recent.map { $0.contentHash })
            try assertEqual(uniqueHashes.count, 4, "All 4 images must have unique hashes based on actual file data")
        }

        // --- Pin, Delete, and Language Detection Tests ---
        runTest("Database: Pinning Reorders to Top") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            let itemA = try repo.insertOrUpdate(item: processor.processText("First copied item A"))
            let itemB = try repo.insertOrUpdate(item: processor.processText("Second copied item B"))

            var recent = try repo.fetchRecent()
            try assertEqual(recent[0].id, itemB.id, "Most recent unpinned item should be first")
            try assertEqual(recent[1].id, itemA.id)

            // Pin item A
            let isPinned = try repo.togglePin(id: itemA.id!)
            try assert(isPinned, "Item A should now be pinned")

            recent = try repo.fetchRecent()
            try assertEqual(recent[0].id, itemA.id, "Pinned item A must reorder to the top")
            try assertEqual(recent[0].isPinned, true)

            // Unpin item A
            let isUnpinned = try repo.togglePin(id: itemA.id!)
            try assert(!isUnpinned, "Item A should now be unpinned")

            recent = try repo.fetchRecent()
            try assertEqual(recent[0].id, itemB.id, "After unpinning, most recent item B should be first again")
        }

        runTest("Database: Deletion Removes Row and Updates FTS Cleanly") {
            let dbManager = try DatabaseManager.inMemory()
            let repo = ClipboardRepository(database: dbManager.db)
            let processor = ClipboardProcessor.shared

            let item = try repo.insertOrUpdate(item: processor.processText("Item to be deleted permanently"))
            try assert(item.id != nil)

            let countBefore = try repo.fetchRecent().count
            try assertEqual(countBefore, 1)

            // Delete item
            try repo.delete(id: item.id!)

            let countAfter = try repo.fetchRecent().count
            try assertEqual(countAfter, 0, "Item should be removed from database")

            let searchAfter = try repo.search(query: "permanently")
            try assertEqual(searchAfter.count, 0, "Item should also be deleted from FTS index")
        }

        runTest("Processor: Swift vs Python Code Detection") {
            let processor = ClipboardProcessor.shared

            // Swift code containing print(...) should be Swift, NEVER Python
            let swiftSnippet = """
            func sayHello(name: String) {
                print("Hello, \\(name)!")
            }
            """
            let processedSwift = processor.processText(swiftSnippet)
            try assertEqual(processedSwift.contentType, .code)
            try assertEqual(processedSwift.contentSubtype, "Swift", "Swift func with print() must be classified as Swift")

            // Swift SwiftUI view
            let swiftUISnippet = """
            import SwiftUI

            struct MainView: View {
                @State private var isActive: Bool = false
                var body: some View {
                    Text("Hello")
                }
            }
            """
            let processedSwiftUI = processor.processText(swiftUISnippet)
            try assertEqual(processedSwiftUI.contentType, .code)
            try assertEqual(processedSwiftUI.contentSubtype, "Swift", "SwiftUI struct must be classified as Swift")

            // Python snippet with print()
            let pythonSnippet = """
            def calculate_total(items):
                total = 0
                for item in items:
                    total += item
                print(f"Total: {total}")
                return total
            """
            let processedPython = processor.processText(pythonSnippet)
            try assertEqual(processedPython.contentType, .code)
            try assertEqual(processedPython.contentSubtype, "Python", "Python def with print() must be classified as Python")

            // Python imports
            let pythonLibSnippet = """
            import numpy as np
            import pandas as pd

            arr = np.array([1, 2, 3])
            """
            let processedPyLib = processor.processText(pythonLibSnippet)
            try assertEqual(processedPyLib.contentType, .code)
            try assertEqual(processedPyLib.contentSubtype, "Python", "Python numpy/pandas must be classified as Python")

            // TypeScript
            let tsSnippet = """
            interface UserProfile {
                id: string;
                name: string;
                isActive: boolean;
            }
            const config = { mode: "strict" } as const;
            """
            let processedTS = processor.processText(tsSnippet)
            try assertEqual(processedTS.contentType, .code)
            try assertEqual(processedTS.contentSubtype, "TypeScript", "TypeScript interface and type annotations must be classified as TypeScript")

            // JavaScript
            let jsSnippet = """
            const express = require('express');
            const app = express();
            console.log("Starting server on port 3000");
            """
            let processedJS = processor.processText(jsSnippet)
            try assertEqual(processedJS.contentType, .code)
            try assertEqual(processedJS.contentSubtype, "JavaScript", "JavaScript require and console.log must be classified as JavaScript")

            // Java
            let javaSnippet = """
            package com.example.demo;
            import java.util.List;

            public class Application {
                public static void main(String[] args) {
                    System.out.println("Hello World");
                }
            }
            """
            let processedJava = processor.processText(javaSnippet)
            try assertEqual(processedJava.contentType, .code)
            try assertEqual(processedJava.contentSubtype, "Java", "Java class with System.out.println must be classified as Java")

            // C++
            let cppSnippet = """
            #include <iostream>
            #include <vector>
            using namespace std;

            int main() {
                cout << "Hello C++" << endl;
                return 0;
            }
            """
            let processedCpp = processor.processText(cppSnippet)
            try assertEqual(processedCpp.contentType, .code)
            try assertEqual(processedCpp.contentSubtype, "C++", "C++ with #include <iostream> must be classified as C++")

            // Go
            let goSnippet = """
            package main
            import "fmt"

            func main() {
                fmt.Println("Hello Go")
            }
            """
            let processedGo = processor.processText(goSnippet)
            try assertEqual(processedGo.contentType, .code)
            try assertEqual(processedGo.contentSubtype, "Go", "Go package with fmt.Println must be classified as Go")

            // Rust
            let rustSnippet = """
            use std::collections::HashMap;

            fn main() {
                let mut map = HashMap::new();
                println!("Hello Rust!");
            }
            """
            let processedRust = processor.processText(rustSnippet)
            try assertEqual(processedRust.contentType, .code)
            try assertEqual(processedRust.contentSubtype, "Rust", "Rust fn with println! must be classified as Rust")

            // HTML
            let htmlSnippet = """
            <!DOCTYPE html>
            <html>
                <body>
                    <div class="main"><p>Welcome to Synapse</p></div>
                </body>
            </html>
            """
            let processedHTML = processor.processText(htmlSnippet)
            try assertEqual(processedHTML.contentType, .xml)
            try assertEqual(processedHTML.contentSubtype, "HTML", "HTML document must be classified as HTML")

            // CSS
            let cssSnippet = """
            .hero-container {
                display: flex;
                justify-content: center;
                background-color: #1a1a1a;
                border-radius: 8px;
            }
            """
            let processedCSS = processor.processText(cssSnippet)
            try assertEqual(processedCSS.contentType, .code)
            try assertEqual(processedCSS.contentSubtype, "CSS", "CSS selectors with flex properties must be classified as CSS")

            // SQL
            let sqlSnippet = """
            SELECT u.id, u.email, count(o.id) as orders_count
            FROM users u
            JOIN orders o ON u.id = o.user_id
            WHERE u.status = 'active'
            GROUP BY u.id;
            """
            let processedSQL = processor.processText(sqlSnippet)
            try assertEqual(processedSQL.contentType, .sql)
            try assertEqual(processedSQL.contentSubtype, "SQL", "SQL query must be classified as SQL")

            // Shell
            let shellSnippet = "npm install express && npm run dev"
            let processedShell = processor.processText(shellSnippet)
            try assertEqual(processedShell.contentType, .shell)
            try assertEqual(processedShell.contentSubtype, "Shell", "Shell command must be classified as Shell")

            // JSON
            let jsonSnippet = "{\"status\": \"success\", \"code\": 200, \"items\": [1, 2, 3]}"
            let processedJSON = processor.processText(jsonSnippet)
            try assertEqual(processedJSON.contentType, .json)
            try assertEqual(processedJSON.contentSubtype, "JSON", "JSON string must have contentSubtype JSON")

            // YAML
            let yamlSnippet = """
            version: "3.8"
            services:
              web:
                image: nginx:alpine
                ports:
                  - "80:80"
            """
            let processedYAML = processor.processText(yamlSnippet)
            try assertEqual(processedYAML.contentType, .code)
            try assertEqual(processedYAML.contentSubtype, "YAML", "YAML configuration must be classified as YAML")

            // Natural Language (English)
            let englishProse = "The exploration of space will go ahead whether we join in it or not, and it is one of the great adventures of all time, and no nation which expects to be the leader of other nations can expect to stay behind."
            let processedEnglish = processor.processText(englishProse)
            try assertEqual(processedEnglish.contentType, .text)
            try assertEqual(processedEnglish.contentSubtype, "English", "English prose should be detected as English")
        }

        print("========================================")
        print(" Summary: \(passed) passed, \(failed) failed")
        print("========================================")

        if failed > 0 {
            exit(1)
        }
    }
}
