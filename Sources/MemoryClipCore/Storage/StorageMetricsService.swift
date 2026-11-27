import Foundation
import SQLite3

public struct StorageMetrics: Sendable {
    public let databaseSizeBytes: Int64
    public let blobSizeBytes: Int64
    public let totalSizeBytes: Int64
    public let itemCount: Int
    public let imageCount: Int

    public var databaseSizeFormatted: String {
        StorageMetricsService.formatBytes(databaseSizeBytes)
    }

    public var blobSizeFormatted: String {
        StorageMetricsService.formatBytes(blobSizeBytes)
    }

    public var totalSizeFormatted: String {
        StorageMetricsService.formatBytes(totalSizeBytes)
    }
}

public final class StorageMetricsService: @unchecked Sendable {
    public static let shared = StorageMetricsService()

    private let fileManager = FileManager.default

    public init() {}

    /// Formats bytes into a readable string (e.g. "1.4 MB", "320 KB")
    public static func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useAll]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    /// Computes live storage metrics for the database and file blobs
    public func getMetrics(database: SQLiteDatabase, customAppSupportDir: URL? = nil) -> StorageMetrics {
        let appSupportDir: URL
        if let custom = customAppSupportDir {
            appSupportDir = custom
        } else {
            appSupportDir = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)
                .first!
                .appendingPathComponent("MemoryClip", isDirectory: true)
        }

        // 1. Calculate SQLite DB size (main, wal, and shm)
        let dbFiles = ["clipboard.db", "clipboard.db-wal", "clipboard.db-shm"]
        var dbSize: Int64 = 0
        for file in dbFiles {
            let path = appSupportDir.appendingPathComponent(file).path
            if let attrs = try? fileManager.attributesOfItem(atPath: path),
               let size = attrs[.size] as? Int64 {
                dbSize += size
            }
        }

        // 2. Calculate blobs size
        let blobsDir = appSupportDir.appendingPathComponent("blobs", isDirectory: true)
        var blobSize: Int64 = 0
        var imageCount: Int = 0

        if let enumerator = fileManager.enumerator(at: blobsDir, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) {
            for case let fileURL as URL in enumerator {
                if let resourceValues = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                   resourceValues.isRegularFile == true,
                   let size = resourceValues.fileSize {
                    blobSize += Int64(size)
                    if fileURL.path.contains("/images/") {
                        imageCount += 1
                    }
                }
            }
        }

        // 3. Query item count from SQLite
        var totalItems = 0
        if let stmt = try? database.prepare(sql: "SELECT count(*) FROM clipboard_items;") {
            if (try? stmt.step()) == true {
                totalItems = stmt.columnInt(at: 0)
            }
        }

        return StorageMetrics(
            databaseSizeBytes: dbSize,
            blobSizeBytes: blobSize,
            totalSizeBytes: dbSize + blobSize,
            itemCount: totalItems,
            imageCount: imageCount
        )
    }

    /// Performs SQLite VACUUM and FTS5 optimization to reclaim unused pages
    public func vacuumAndOptimize(database: SQLiteDatabase) throws {
        try database.execute(sql: "VACUUM;")
        try database.execute(sql: "INSERT INTO clipboard_fts(clipboard_fts) VALUES('optimize');")
    }

    /// Identifies and deletes any image/thumbnail files on disk that are no longer referenced in SQLite
    public func pruneOrphanedBlobs(database: SQLiteDatabase, customAppSupportDir: URL? = nil) throws -> Int {
        let appSupportDir: URL
        if let custom = customAppSupportDir {
            appSupportDir = custom
        } else {
            appSupportDir = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)
                .first!
                .appendingPathComponent("MemoryClip", isDirectory: true)
        }

        let canonicalAppSupport = appSupportDir.resolvingSymlinksInPath()
        let blobsDir = canonicalAppSupport.appendingPathComponent("blobs", isDirectory: true)
        guard fileManager.fileExists(atPath: blobsDir.path) else { return 0 }

        // Fetch active paths in SQLite
        var activeRelativePaths = Set<String>()
        let query = "SELECT binary_path, thumbnail_path FROM clipboard_items WHERE content_type = 'image';"
        let stmt = try database.prepare(sql: query)
        while try stmt.step() {
            if let bin = stmt.columnText(at: 0) {
                activeRelativePaths.insert(bin)
            }
            if let thumb = stmt.columnText(at: 1) {
                activeRelativePaths.insert(thumb)
            }
        }

        var prunedCount = 0
        if let enumerator = fileManager.enumerator(at: blobsDir, includingPropertiesForKeys: [.isRegularFileKey]) {
            for case let fileURL as URL in enumerator {
                if let resourceValues = try? fileURL.resourceValues(forKeys: [.isRegularFileKey]),
                   resourceValues.isRegularFile == true {
                    let canonicalFile = fileURL.resolvingSymlinksInPath()
                    let prefix = canonicalAppSupport.path.hasSuffix("/") ? canonicalAppSupport.path : canonicalAppSupport.path + "/"
                    let relative = canonicalFile.path.replacingOccurrences(of: prefix, with: "")
                    if !activeRelativePaths.contains(relative) {
                        try? fileManager.removeItem(at: fileURL)
                        prunedCount += 1
                    }
                }
            }
        }

        return prunedCount
    }
}
