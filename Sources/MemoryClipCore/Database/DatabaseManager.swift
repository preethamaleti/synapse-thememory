import Foundation

public final class DatabaseManager: @unchecked Sendable {
    public let db: SQLiteDatabase

    public init(databasePath: String? = nil) throws {
        let path: String
        if let customPath = databasePath {
            path = customPath
        } else {
            let appSupport = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first!.appendingPathComponent("MemoryClip", isDirectory: true)

            try FileManager.default.createDirectory(
                at: appSupport,
                withIntermediateDirectories: true,
                attributes: nil
            )
            path = appSupport.appendingPathComponent("clipboard.db").path
        }

        self.db = try SQLiteDatabase(path: path)
        try createSchema()
    }

    public static func inMemory() throws -> DatabaseManager {
        return try DatabaseManager(databasePath: ":memory:")
    }

    private func createSchema() throws {
        // Core table
        try db.execute(sql: """
        CREATE TABLE IF NOT EXISTS clipboard_items (
            id                    INTEGER PRIMARY KEY AUTOINCREMENT,
            content_hash          TEXT NOT NULL UNIQUE,
            content_type          TEXT NOT NULL,
            content_subtype       TEXT,
            text_content          TEXT,
            binary_path           TEXT,
            thumbnail_path        TEXT,
            application_name      TEXT,
            application_bundle_id TEXT,
            source_url            TEXT,
            created_at            INTEGER NOT NULL,
            last_copied_at        INTEGER NOT NULL,
            copy_count            INTEGER NOT NULL DEFAULT 1,
            is_favorite           INTEGER NOT NULL DEFAULT 0,
            is_pinned             INTEGER NOT NULL DEFAULT 0,
            is_sensitive          INTEGER NOT NULL DEFAULT 0,
            collection_id         INTEGER,
            expires_at            INTEGER,
            byte_size             INTEGER NOT NULL DEFAULT 0
        );
        """)

        // Collections table
        try db.execute(sql: """
        CREATE TABLE IF NOT EXISTS collections (
            id          INTEGER PRIMARY KEY AUTOINCREMENT,
            name        TEXT NOT NULL UNIQUE,
            icon        TEXT,
            color       TEXT,
            created_at  INTEGER NOT NULL
        );
        """)

        // Excluded applications table
        try db.execute(sql: """
        CREATE TABLE IF NOT EXISTS excluded_apps (
            id            INTEGER PRIMARY KEY AUTOINCREMENT,
            bundle_id     TEXT NOT NULL UNIQUE,
            display_name  TEXT NOT NULL
        );
        """)

        // Indexes
        try db.execute(sql: """
        CREATE INDEX IF NOT EXISTS idx_items_last_copied ON clipboard_items(last_copied_at DESC);
        CREATE INDEX IF NOT EXISTS idx_items_type ON clipboard_items(content_type);
        CREATE INDEX IF NOT EXISTS idx_items_hash ON clipboard_items(content_hash);
        CREATE INDEX IF NOT EXISTS idx_items_fav ON clipboard_items(is_favorite) WHERE is_favorite = 1;
        CREATE INDEX IF NOT EXISTS idx_items_pin ON clipboard_items(is_pinned) WHERE is_pinned = 1;
        """)

        // Full Text Search (FTS5)
        try db.execute(sql: """
        CREATE VIRTUAL TABLE IF NOT EXISTS clipboard_fts USING fts5(
            text_content,
            application_name,
            content_type,
            content='clipboard_items',
            content_rowid='id'
        );
        """)

        // Triggers to keep FTS in sync with clipboard_items
        // Note: Sensitive items are excluded from FTS5 index for privacy
        try db.execute(sql: """
        CREATE TRIGGER IF NOT EXISTS clipboard_fts_insert AFTER INSERT ON clipboard_items
        WHEN new.is_sensitive = 0 AND new.text_content IS NOT NULL
        BEGIN
            INSERT INTO clipboard_fts(rowid, text_content, application_name, content_type)
            VALUES (new.id, new.text_content, new.application_name, new.content_type);
        END;
        """)

        try db.execute(sql: """
        CREATE TRIGGER IF NOT EXISTS clipboard_fts_delete AFTER DELETE ON clipboard_items
        WHEN old.is_sensitive = 0 AND old.text_content IS NOT NULL
        BEGIN
            INSERT INTO clipboard_fts(clipboard_fts, rowid, text_content, application_name, content_type)
            VALUES('delete', old.id, old.text_content, old.application_name, old.content_type);
        END;
        """)

        try? db.execute(sql: "DROP TRIGGER IF EXISTS clipboard_fts_update_delete;")
        try? db.execute(sql: "DROP TRIGGER IF EXISTS clipboard_fts_update_insert;")
        try? db.execute(sql: "DROP TRIGGER IF EXISTS clipboard_fts_update;")

        try db.execute(sql: """
        CREATE TRIGGER IF NOT EXISTS clipboard_fts_update AFTER UPDATE OF text_content, application_name, content_type ON clipboard_items
        BEGIN
            INSERT INTO clipboard_fts(clipboard_fts, rowid, text_content, application_name, content_type)
            SELECT 'delete', old.id, old.text_content, old.application_name, old.content_type
            WHERE old.is_sensitive = 0 AND old.text_content IS NOT NULL;

            INSERT INTO clipboard_fts(rowid, text_content, application_name, content_type)
            SELECT new.id, new.text_content, new.application_name, new.content_type
            WHERE new.is_sensitive = 0 AND new.text_content IS NOT NULL;
        END;
        """)

        // Reconcile and optimize FTS index consistency
        try? db.execute(sql: "INSERT INTO clipboard_fts(clipboard_fts) VALUES('rebuild');")
    }
}
