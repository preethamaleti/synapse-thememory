import Foundation
import SQLite3

public enum SQLiteError: Error, LocalizedError {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)
    case bindFailed(String)
    case executionFailed(String)
    case busy

    public var errorDescription: String? {
        switch self {
        case .openFailed(let msg): return "SQLite open failed: \(msg)"
        case .prepareFailed(let msg): return "SQLite prepare failed: \(msg)"
        case .stepFailed(let msg): return "SQLite step failed: \(msg)"
        case .bindFailed(let msg): return "SQLite bind failed: \(msg)"
        case .executionFailed(let msg): return "SQLite execution failed: \(msg)"
        case .busy: return "SQLite database busy"
        }
    }
}

public final class SQLiteDatabase: @unchecked Sendable {
    private var db: OpaquePointer?
    private let lock = NSLock()

    public init(path: String) throws {
        var dbPointer: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        if sqlite3_open_v2(path, &dbPointer, flags, nil) != SQLITE_OK {
            let errorMsg = dbPointer != nil ? String(cString: sqlite3_errmsg(dbPointer)) : "Unknown error"
            sqlite3_close(dbPointer)
            throw SQLiteError.openFailed(errorMsg)
        }
        self.db = dbPointer

        // Performance & durability pragmas
        try execute(sql: "PRAGMA journal_mode = WAL;")
        try execute(sql: "PRAGMA synchronous = NORMAL;")
        try execute(sql: "PRAGMA foreign_keys = ON;")
        try execute(sql: "PRAGMA cache_size = -2000;") // 2MB cache
        try execute(sql: "PRAGMA temp_store = MEMORY;")
        try execute(sql: "PRAGMA trusted_schema = 1;")
    }

    deinit {
        lock.lock()
        if let db = db {
            sqlite3_close_v2(db)
        }
        lock.unlock()
    }

    public func execute(sql: String) throws {
        lock.lock()
        defer { lock.unlock() }

        var errmsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errmsg) != SQLITE_OK {
            let message = errmsg != nil ? String(cString: errmsg!) : "Unknown error"
            sqlite3_free(errmsg)
            throw SQLiteError.executionFailed(message)
        }
    }

    public func prepare(sql: String) throws -> SQLiteStatement {
        lock.lock()
        defer { lock.unlock() }

        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK {
            let errorMsg = String(cString: sqlite3_errmsg(db))
            throw SQLiteError.prepareFailed(errorMsg)
        }
        guard let validStmt = stmt else {
            throw SQLiteError.prepareFailed("Null statement pointer")
        }
        return SQLiteStatement(statement: validStmt, database: self)
    }

    public var lastInsertedRowId: Int64 {
        lock.lock()
        defer { lock.unlock() }
        return sqlite3_last_insert_rowid(db)
    }

    public var changes: Int {
        lock.lock()
        defer { lock.unlock() }
        return Int(sqlite3_changes(db))
    }

    internal func withLock<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }
}

public final class SQLiteStatement {
    private let statement: OpaquePointer
    private unowned let database: SQLiteDatabase

    init(statement: OpaquePointer, database: SQLiteDatabase) {
        self.statement = statement
        self.database = database
    }

    deinit {
        sqlite3_finalize(statement)
    }

    public func reset() {
        sqlite3_reset(statement)
        sqlite3_clear_bindings(statement)
    }

    public func bindNull(at index: Int32) throws {
        if sqlite3_bind_null(statement, index) != SQLITE_OK {
            throw SQLiteError.bindFailed("Failed to bind null at \(index)")
        }
    }

    public func bind(text: String?, at index: Int32) throws {
        guard let text = text else {
            try bindNull(at: index)
            return
        }
        let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        if sqlite3_bind_text(statement, index, text, -1, SQLITE_TRANSIENT) != SQLITE_OK {
            throw SQLiteError.bindFailed("Failed to bind text at \(index)")
        }
    }

    public func bind(int64: Int64?, at index: Int32) throws {
        guard let int64 = int64 else {
            try bindNull(at: index)
            return
        }
        if sqlite3_bind_int64(statement, index, int64) != SQLITE_OK {
            throw SQLiteError.bindFailed("Failed to bind int64 at \(index)")
        }
    }

    public func bind(int: Int?, at index: Int32) throws {
        if let int = int {
            try bind(int64: Int64(int), at: index)
        } else {
            try bindNull(at: index)
        }
    }

    public func bind(bool: Bool, at index: Int32) throws {
        try bind(int64: bool ? 1 : 0, at: index)
    }

    public func bind(double: Double?, at index: Int32) throws {
        guard let double = double else {
            try bindNull(at: index)
            return
        }
        if sqlite3_bind_double(statement, index, double) != SQLITE_OK {
            throw SQLiteError.bindFailed("Failed to bind double at \(index)")
        }
    }

    public func step() throws -> Bool {
        let code = sqlite3_step(statement)
        if code == SQLITE_ROW {
            return true
        } else if code == SQLITE_DONE {
            return false
        } else {
            throw SQLiteError.stepFailed("Step error code: \(code)")
        }
    }

    public func columnInt64(at index: Int32) -> Int64 {
        return sqlite3_column_int64(statement, index)
    }

    public func columnInt(at index: Int32) -> Int {
        return Int(columnInt64(at: index))
    }

    public func columnBool(at index: Int32) -> Bool {
        return columnInt64(at: index) != 0
    }

    public func columnDouble(at index: Int32) -> Double {
        return sqlite3_column_double(statement, index)
    }

    public func columnText(at index: Int32) -> String? {
        guard let cString = sqlite3_column_text(statement, index) else {
            return nil
        }
        return String(cString: cString)
    }

    public func columnIsNull(at index: Int32) -> Bool {
        return sqlite3_column_type(statement, index) == SQLITE_NULL
    }
}
