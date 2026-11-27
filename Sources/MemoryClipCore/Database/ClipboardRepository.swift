import Foundation

public final class ClipboardRepository: @unchecked Sendable {
    public let database: SQLiteDatabase
    private var excludedAppCache: Set<String> = []
    private let cacheLock = NSLock()

    private var db: SQLiteDatabase { database }

    public init(database: SQLiteDatabase) {
        self.database = database
        try? seedDefaultExcludedApps()
        loadExcludedAppCache()
    }

    // MARK: - Clipboard Item CRUD & Deduplication

    public func insertOrUpdate(item: ClipboardItem) throws -> ClipboardItem {
        // 1. Check if hash exists
        let checkStmt = try db.prepare(sql: """
        SELECT id, copy_count, is_favorite, is_pinned, is_sensitive, created_at, collection_id
        FROM clipboard_items
        WHERE content_hash = ?;
        """)
        try checkStmt.bind(text: item.contentHash, at: 1)

        if try checkStmt.step() {
            let existingId = checkStmt.columnInt64(at: 0)
            let existingCount = checkStmt.columnInt(at: 1)
            let existingFav = checkStmt.columnBool(at: 2)
            let existingPin = checkStmt.columnBool(at: 3)
            let existingSens = checkStmt.columnBool(at: 4)
            let existingCreated = Date(timeIntervalSince1970: checkStmt.columnDouble(at: 5))
            let existingCollId: Int64? = checkStmt.columnIsNull(at: 6) ? nil : checkStmt.columnInt64(at: 6)

            // Update existing record: bump count & last_copied_at
            let updateStmt = try db.prepare(sql: """
            UPDATE clipboard_items
            SET copy_count = copy_count + 1,
                last_copied_at = ?,
                application_name = COALESCE(?, application_name),
                application_bundle_id = COALESCE(?, application_bundle_id)
            WHERE id = ?;
            """)
            try updateStmt.bind(double: Date().timeIntervalSince1970, at: 1)
            try updateStmt.bind(text: item.applicationName, at: 2)
            try updateStmt.bind(text: item.applicationBundleId, at: 3)
            try updateStmt.bind(int64: existingId, at: 4)
            _ = try updateStmt.step()

            var updated = item
            updated.id = existingId
            updated.copyCount = existingCount + 1
            updated.isFavorite = existingFav
            updated.isPinned = existingPin
            updated.isSensitive = existingSens
            updated.createdAt = existingCreated
            updated.lastCopiedAt = Date()
            updated.collectionId = existingCollId
            return updated
        }

        // 2. Insert fresh item
        let insertStmt = try db.prepare(sql: """
        INSERT INTO clipboard_items (
            content_hash, content_type, content_subtype, text_content,
            binary_path, thumbnail_path, application_name, application_bundle_id,
            source_url, created_at, last_copied_at, copy_count,
            is_favorite, is_pinned, is_sensitive, collection_id, expires_at, byte_size
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        """)

        try insertStmt.bind(text: item.contentHash, at: 1)
        try insertStmt.bind(text: item.contentType.rawValue, at: 2)
        try insertStmt.bind(text: item.contentSubtype, at: 3)
        try insertStmt.bind(text: item.textContent, at: 4)
        try insertStmt.bind(text: item.binaryPath, at: 5)
        try insertStmt.bind(text: item.thumbnailPath, at: 6)
        try insertStmt.bind(text: item.applicationName, at: 7)
        try insertStmt.bind(text: item.applicationBundleId, at: 8)
        try insertStmt.bind(text: item.sourceUrl, at: 9)
        try insertStmt.bind(double: item.createdAt.timeIntervalSince1970, at: 10)
        try insertStmt.bind(double: item.lastCopiedAt.timeIntervalSince1970, at: 11)
        try insertStmt.bind(int: item.copyCount, at: 12)
        try insertStmt.bind(bool: item.isFavorite, at: 13)
        try insertStmt.bind(bool: item.isPinned, at: 14)
        try insertStmt.bind(bool: item.isSensitive, at: 15)
        try insertStmt.bind(int64: item.collectionId, at: 16)
        try insertStmt.bind(double: item.expiresAt?.timeIntervalSince1970, at: 17)
        try insertStmt.bind(int: item.byteSize, at: 18)

        _ = try insertStmt.step()

        var newItem = item
        newItem.id = db.lastInsertedRowId
        return newItem
    }

    // MARK: - Querying & Filtered Search

    public func fetchRecent(filter: ItemFilter = .all, limit: Int = 50, offset: Int = 0) throws -> [ClipboardItem] {
        let (clause, collId) = filterSQL(for: filter)
        var sql = """
        SELECT id, content_hash, content_type, content_subtype, text_content,
               binary_path, thumbnail_path, application_name, application_bundle_id,
               source_url, created_at, last_copied_at, copy_count,
               is_favorite, is_pinned, is_sensitive, collection_id, expires_at, byte_size
        FROM clipboard_items
        """
        if !clause.isEmpty {
            sql += " WHERE \(clause)"
        }
        sql += " ORDER BY is_pinned DESC, last_copied_at DESC LIMIT ? OFFSET ?;"

        let stmt = try db.prepare(sql: sql)
        var bindIdx: Int32 = 1
        if let cid = collId {
            try stmt.bind(int64: cid, at: bindIdx)
            bindIdx += 1
        }
        try stmt.bind(int: limit, at: bindIdx)
        bindIdx += 1
        try stmt.bind(int: offset, at: bindIdx)

        var results: [ClipboardItem] = []
        while try stmt.step() {
            results.append(mapRow(stmt))
        }
        return results
    }

    public func search(query: String, filter: ItemFilter = .all, limit: Int = 50) throws -> [ClipboardItem] {
        let parsed = SearchQueryParser.parse(query)
        guard !parsed.isEmpty else {
            return try fetchRecent(filter: filter, limit: limit)
        }

        let alias = "i"
        var clauses: [String] = []
        var boundTexts: [(Int32, String)] = []
        var boundDoubles: [(Int32, Double)] = []
        var boundInt64s: [(Int32, Int64)] = []
        var bindIdx: Int32 = 1

        let ftsMatch = parsed.ftsMatchString
        if ftsMatch != nil {
            bindIdx += 1
        }

        if let app = parsed.appName {
            clauses.append("\(alias).application_name LIKE ?")
            boundTexts.append((bindIdx, "%\(app)%"))
            bindIdx += 1
        }

        if let type = parsed.contentType {
            clauses.append("\(alias).content_type = ?")
            boundTexts.append((bindIdx, type.rawValue))
            bindIdx += 1
        }

        if let isPinned = parsed.isPinned {
            clauses.append("\(alias).is_pinned = \(isPinned ? 1 : 0)")
        }

        if let isFav = parsed.isFavorite {
            clauses.append("\(alias).is_favorite = \(isFav ? 1 : 0)")
        }

        if let hasOCR = parsed.hasOCR, hasOCR {
            clauses.append("\(alias).content_type = 'image' AND \(alias).text_content IS NOT NULL AND length(\(alias).text_content) > 0")
        }

        if let after = parsed.afterDate {
            clauses.append("\(alias).last_copied_at >= ?")
            boundDoubles.append((bindIdx, after.timeIntervalSince1970))
            bindIdx += 1
        }

        if let before = parsed.beforeDate {
            clauses.append("\(alias).last_copied_at < ?")
            boundDoubles.append((bindIdx, before.timeIntervalSince1970))
            bindIdx += 1
        }

        let (tabClause, collId) = filterSQL(for: filter, tableAlias: alias)
        if !tabClause.isEmpty {
            clauses.append(tabClause)
            if let cid = collId {
                boundInt64s.append((bindIdx, cid))
                bindIdx += 1
            }
        }

        if let match = ftsMatch {
            do {
                var ftsSql = """
                SELECT i.id, i.content_hash, i.content_type, i.content_subtype, i.text_content,
                       i.binary_path, i.thumbnail_path, i.application_name, i.application_bundle_id,
                       i.source_url, i.created_at, i.last_copied_at, i.copy_count,
                       i.is_favorite, i.is_pinned, i.is_sensitive, i.collection_id, i.expires_at, i.byte_size
                FROM clipboard_items i
                JOIN clipboard_fts f ON i.id = f.rowid
                WHERE clipboard_fts MATCH ?
                """
                if !clauses.isEmpty {
                    ftsSql += " AND " + clauses.joined(separator: " AND ")
                }
                ftsSql += " ORDER BY i.is_pinned DESC, f.rank LIMIT ?;"

                let ftsStmt = try db.prepare(sql: ftsSql)
                try ftsStmt.bind(text: match, at: 1)
                for (idx, txt) in boundTexts { try ftsStmt.bind(text: txt, at: idx) }
                for (idx, dbl) in boundDoubles { try ftsStmt.bind(double: dbl, at: idx) }
                for (idx, i64) in boundInt64s { try ftsStmt.bind(int64: i64, at: idx) }
                try ftsStmt.bind(int: limit, at: bindIdx)

                var results: [ClipboardItem] = []
                while try ftsStmt.step() {
                    results.append(mapRow(ftsStmt))
                }
                return results
            } catch {
                return try searchLikeFallback(
                    parsed: parsed,
                    clauses: clauses,
                    boundTexts: boundTexts,
                    boundDoubles: boundDoubles,
                    boundInt64s: boundInt64s,
                    limit: limit
                )
            }
        } else {
            var sql = """
            SELECT i.id, i.content_hash, i.content_type, i.content_subtype, i.text_content,
                   i.binary_path, i.thumbnail_path, i.application_name, i.application_bundle_id,
                   i.source_url, i.created_at, i.last_copied_at, i.copy_count,
                   i.is_favorite, i.is_pinned, i.is_sensitive, i.collection_id, i.expires_at, i.byte_size
            FROM clipboard_items i
            """
            if !clauses.isEmpty {
                sql += " WHERE " + clauses.joined(separator: " AND ")
            }
            sql += " ORDER BY i.is_pinned DESC, i.last_copied_at DESC LIMIT ?;"

            let stmt = try db.prepare(sql: sql)
            for (idx, txt) in boundTexts { try stmt.bind(text: txt, at: idx) }
            for (idx, dbl) in boundDoubles { try stmt.bind(double: dbl, at: idx) }
            for (idx, i64) in boundInt64s { try stmt.bind(int64: i64, at: idx) }
            try stmt.bind(int: limit, at: bindIdx)

            var results: [ClipboardItem] = []
            while try stmt.step() {
                results.append(mapRow(stmt))
            }
            return results
        }
    }

    private func searchLikeFallback(
        parsed: ParsedQuery,
        clauses: [String],
        boundTexts: [(Int32, String)],
        boundDoubles: [(Int32, Double)],
        boundInt64s: [(Int32, Int64)],
        limit: Int
    ) throws -> [ClipboardItem] {
        var fallbackClauses = clauses
        let textTerm = parsed.freeTextTerms.joined(separator: " ")
        let pattern = "%\(textTerm)%"
        fallbackClauses.append("(i.text_content LIKE ? OR i.application_name LIKE ?)")

        let sql = """
        SELECT i.id, i.content_hash, i.content_type, i.content_subtype, i.text_content,
               i.binary_path, i.thumbnail_path, i.application_name, i.application_bundle_id,
               i.source_url, i.created_at, i.last_copied_at, i.copy_count,
               i.is_favorite, i.is_pinned, i.is_sensitive, i.collection_id, i.expires_at, i.byte_size
        FROM clipboard_items i
        WHERE \(fallbackClauses.joined(separator: " AND "))
        ORDER BY i.is_pinned DESC, i.last_copied_at DESC LIMIT ?;
        """

        let stmt = try db.prepare(sql: sql)
        try stmt.bind(text: pattern, at: 1)
        try stmt.bind(text: pattern, at: 2)

        for (idx, txt) in boundTexts { try stmt.bind(text: txt, at: idx + 1) }
        for (idx, dbl) in boundDoubles { try stmt.bind(double: dbl, at: idx + 1) }
        for (idx, i64) in boundInt64s { try stmt.bind(int64: i64, at: idx + 1) }
        let finalLimitIdx = Int32(2 + boundTexts.count + boundDoubles.count + boundInt64s.count + 1)
        try stmt.bind(int: limit, at: finalLimitIdx)

        var results: [ClipboardItem] = []
        while try stmt.step() {
            results.append(mapRow(stmt))
        }
        return results
    }

    private func filterSQL(for filter: ItemFilter, tableAlias: String? = nil) -> (String, Int64?) {
        let p = tableAlias != nil ? "\(tableAlias!)." : ""
        switch filter {
        case .all:
            return ("", nil)
        case .links:
            return ("\(p)content_type = 'url'", nil)
        case .code:
            return ("\(p)content_type IN ('code', 'json', 'sql', 'shell', 'xml')", nil)
        case .text:
            return ("\(p)content_type IN ('text', 'markdown', 'email', 'phone', 'ip')", nil)
        case .images:
            return ("\(p)content_type = 'image'", nil)
        case .pinned:
            return ("\(p)is_pinned = 1", nil)
        case .favorites:
            return ("\(p)is_favorite = 1", nil)
        case .collection(let id):
            return ("\(p)collection_id = ?", id)
        }
    }

    public func updateOCRText(id: Int64, text: String) throws {
        let stmt = try db.prepare(sql: "UPDATE clipboard_items SET text_content = ? WHERE id = ?;")
        try stmt.bind(text: text, at: 1)
        try stmt.bind(int64: id, at: 2)
        _ = try stmt.step()
    }

    // MARK: - Flags & Deletion

    public func toggleFavorite(id: Int64) throws -> Bool {
        let stmt = try db.prepare(sql: """
        UPDATE clipboard_items
        SET is_favorite = CASE WHEN is_favorite = 1 THEN 0 ELSE 1 END
        WHERE id = ?;
        """)
        try stmt.bind(int64: id, at: 1)
        _ = try stmt.step()

        let check = try db.prepare(sql: "SELECT is_favorite FROM clipboard_items WHERE id = ?;")
        try check.bind(int64: id, at: 1)
        if try check.step() {
            return check.columnBool(at: 0)
        }
        return false
    }

    public func togglePin(id: Int64) throws -> Bool {
        let stmt = try db.prepare(sql: """
        UPDATE clipboard_items
        SET is_pinned = CASE WHEN is_pinned = 1 THEN 0 ELSE 1 END
        WHERE id = ?;
        """)
        try stmt.bind(int64: id, at: 1)
        _ = try stmt.step()

        let check = try db.prepare(sql: "SELECT is_pinned FROM clipboard_items WHERE id = ?;")
        try check.bind(int64: id, at: 1)
        if try check.step() {
            return check.columnBool(at: 0)
        }
        return false
    }

    public func delete(id: Int64) throws {
        let check = try db.prepare(sql: "SELECT binary_path, thumbnail_path FROM clipboard_items WHERE id = ?;")
        try check.bind(int64: id, at: 1)
        if try check.step() {
            if let bin = check.columnText(at: 0) {
                ImageStorageManager.shared.deleteImage(at: bin)
            }
            if let thumb = check.columnText(at: 1) {
                ImageStorageManager.shared.deleteImage(at: thumb)
            }
        }
        let stmt = try db.prepare(sql: "DELETE FROM clipboard_items WHERE id = ?;")
        try stmt.bind(int64: id, at: 1)
        _ = try stmt.step()
    }

    public func clearHistory(keepPinnedAndFavorites: Bool = true) throws {
        let sqlSelect = keepPinnedAndFavorites ?
            "SELECT binary_path, thumbnail_path FROM clipboard_items WHERE is_pinned = 0;" :
            "SELECT binary_path, thumbnail_path FROM clipboard_items;"
        let stmt = try db.prepare(sql: sqlSelect)
        while try stmt.step() {
            if let bin = stmt.columnText(at: 0) {
                ImageStorageManager.shared.deleteImage(at: bin)
            }
            if let thumb = stmt.columnText(at: 1) {
                ImageStorageManager.shared.deleteImage(at: thumb)
            }
        }

        let sqlDelete = keepPinnedAndFavorites ?
            "DELETE FROM clipboard_items WHERE is_pinned = 0;" :
            "DELETE FROM clipboard_items;"
        try db.execute(sql: sqlDelete)
    }

    public func count() throws -> Int {
        let stmt = try db.prepare(sql: "SELECT COUNT(*) FROM clipboard_items;")
        if try stmt.step() {
            return stmt.columnInt(at: 0)
        }
        return 0
    }

    // MARK: - Collections Management

    public func createCollection(name: String, icon: String? = "folder", color: String? = nil) throws -> ClipCollection {
        let stmt = try db.prepare(sql: """
        INSERT INTO collections (name, icon, color, created_at)
        VALUES (?, ?, ?, ?);
        """)
        try stmt.bind(text: name, at: 1)
        try stmt.bind(text: icon, at: 2)
        try stmt.bind(text: color, at: 3)
        try stmt.bind(double: Date().timeIntervalSince1970, at: 4)
        _ = try stmt.step()

        return ClipCollection(
            id: db.lastInsertedRowId,
            name: name,
            icon: icon,
            color: color,
            createdAt: Date()
        )
    }

    public func fetchCollections() throws -> [ClipCollection] {
        let stmt = try db.prepare(sql: "SELECT id, name, icon, color, created_at FROM collections ORDER BY name ASC;")
        var collections: [ClipCollection] = []
        while try stmt.step() {
            let id = stmt.columnInt64(at: 0)
            let name = stmt.columnText(at: 1) ?? ""
            let icon = stmt.columnText(at: 2)
            let color = stmt.columnText(at: 3)
            let createdAt = Date(timeIntervalSince1970: stmt.columnDouble(at: 4))
            collections.append(ClipCollection(id: id, name: name, icon: icon, color: color, createdAt: createdAt))
        }
        return collections
    }

    public func deleteCollection(id: Int64) throws {
        // Unlink items first
        let unlink = try db.prepare(sql: "UPDATE clipboard_items SET collection_id = NULL WHERE collection_id = ?;")
        try unlink.bind(int64: id, at: 1)
        _ = try unlink.step()

        let del = try db.prepare(sql: "DELETE FROM collections WHERE id = ?;")
        try del.bind(int64: id, at: 1)
        _ = try del.step()
    }

    public func assignItem(id: Int64, toCollection collectionId: Int64?) throws {
        let stmt = try db.prepare(sql: "UPDATE clipboard_items SET collection_id = ? WHERE id = ?;")
        try stmt.bind(int64: collectionId, at: 1)
        try stmt.bind(int64: id, at: 2)
        _ = try stmt.step()
    }

    // MARK: - Excluded Applications

    public func seedDefaultExcludedApps() throws {
        let existing = try fetchExcludedApps()
        if existing.isEmpty {
            for app in ExcludedApp.defaultExclusions {
                try? addExcludedApp(bundleId: app.bundleId, displayName: app.displayName)
            }
        }
    }

    public func addExcludedApp(bundleId: String, displayName: String) throws {
        let stmt = try db.prepare(sql: """
        INSERT OR IGNORE INTO excluded_apps (bundle_id, display_name)
        VALUES (?, ?);
        """)
        try stmt.bind(text: bundleId, at: 1)
        try stmt.bind(text: displayName, at: 2)
        _ = try stmt.step()

        cacheLock.lock()
        excludedAppCache.insert(bundleId)
        cacheLock.unlock()
    }

    public func removeExcludedApp(bundleId: String) throws {
        let stmt = try db.prepare(sql: "DELETE FROM excluded_apps WHERE bundle_id = ?;")
        try stmt.bind(text: bundleId, at: 1)
        _ = try stmt.step()

        cacheLock.lock()
        excludedAppCache.remove(bundleId)
        cacheLock.unlock()
    }

    public func fetchExcludedApps() throws -> [ExcludedApp] {
        let stmt = try db.prepare(sql: "SELECT id, bundle_id, display_name FROM excluded_apps ORDER BY display_name ASC;")
        var list: [ExcludedApp] = []
        while try stmt.step() {
            let id = stmt.columnInt64(at: 0)
            let bundleId = stmt.columnText(at: 1) ?? ""
            let name = stmt.columnText(at: 2) ?? ""
            list.append(ExcludedApp(id: id, bundleId: bundleId, displayName: name))
        }
        return list
    }

    public func isAppExcluded(bundleId: String) -> Bool {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        return excludedAppCache.contains(bundleId)
    }

    private func loadExcludedAppCache() {
        if let apps = try? fetchExcludedApps() {
            cacheLock.lock()
            excludedAppCache = Set(apps.map { $0.bundleId })
            cacheLock.unlock()
        }
    }

    // MARK: - Storage & Retention Management

    /// Purges unpinned, non-favorite records older than N days
    public func purgeExpired(retentionDays: Int) throws -> Int {
        guard retentionDays > 0 else { return 0 }
        let cutoff = Date().timeIntervalSince1970 - Double(retentionDays * 86400)
        let stmt = try db.prepare(sql: """
        DELETE FROM clipboard_items
        WHERE is_pinned = 0 AND is_favorite = 0 AND last_copied_at < ?;
        """)
        try stmt.bind(double: cutoff, at: 1)
        _ = try stmt.step()
        return db.changes
    }

    /// Enforces max item storage limit, preserving pinned & favorites
    public func enforceStorageLimit(maxItems: Int) throws -> Int {
        let currentCount = try count()
        guard currentCount > maxItems else { return 0 }

        let excess = currentCount - maxItems
        let stmt = try db.prepare(sql: """
        DELETE FROM clipboard_items
        WHERE id IN (
            SELECT id FROM clipboard_items
            WHERE is_pinned = 0 AND is_favorite = 0
            ORDER BY last_copied_at ASC
            LIMIT ?
        );
        """)
        try stmt.bind(int: excess, at: 1)
        _ = try stmt.step()
        return db.changes
    }

    public func totalByteSize() throws -> Int64 {
        let stmt = try db.prepare(sql: "SELECT COALESCE(SUM(byte_size), 0) FROM clipboard_items;")
        if try stmt.step() {
            return stmt.columnInt64(at: 0)
        }
        return 0
    }

    // MARK: - Row Mapper

    private func mapRow(_ stmt: SQLiteStatement) -> ClipboardItem {
        let rawType = stmt.columnText(at: 2) ?? "text"
        let type = ContentType(rawValue: rawType) ?? .text

        let createdAt = Date(timeIntervalSince1970: stmt.columnDouble(at: 10))
        let lastCopiedAt = Date(timeIntervalSince1970: stmt.columnDouble(at: 11))

        let expiresAt: Date? = stmt.columnIsNull(at: 17) ? nil : Date(timeIntervalSince1970: stmt.columnDouble(at: 17))
        let collectionId: Int64? = stmt.columnIsNull(at: 16) ? nil : stmt.columnInt64(at: 16)

        return ClipboardItem(
            id: stmt.columnInt64(at: 0),
            contentHash: stmt.columnText(at: 1) ?? "",
            contentType: type,
            contentSubtype: stmt.columnText(at: 3),
            textContent: stmt.columnText(at: 4),
            binaryPath: stmt.columnText(at: 5),
            thumbnailPath: stmt.columnText(at: 6),
            applicationName: stmt.columnText(at: 7),
            applicationBundleId: stmt.columnText(at: 8),
            sourceUrl: stmt.columnText(at: 9),
            createdAt: createdAt,
            lastCopiedAt: lastCopiedAt,
            copyCount: stmt.columnInt(at: 12),
            isFavorite: stmt.columnBool(at: 13),
            isPinned: stmt.columnBool(at: 14),
            isSensitive: stmt.columnBool(at: 15),
            collectionId: collectionId,
            expiresAt: expiresAt,
            byteSize: stmt.columnInt(at: 18)
        )
    }
}
