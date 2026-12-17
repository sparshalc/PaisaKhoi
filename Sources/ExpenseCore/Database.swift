import Foundation
import SQLite3

public enum DatabaseError: LocalizedError {
    case sqlite(String)
    case unreadableRow(String)
    case newerVersion
    case missing
    case moved
    case foreignFile
    case incompleteCopy

    public var errorDescription: String? {
        switch self {
        case .sqlite(let message): "The expense database reported an error: \(message)"
        case .unreadableRow(let table): "The expense database has an unreadable entry in \(table)."
        case .newerVersion: "The expense database was created by a newer version of PaisaKhoi."
        case .missing: "The expenses file isn’t there. It may have been moved or deleted, or be on a disk that isn’t connected."
        case .moved: "The expenses file was moved or deleted while in use. Choose its location again in Settings."
        case .foreignFile: "That file belongs to another app, so PaisaKhoi left it alone."
        case .incompleteCopy: "The expenses couldn’t be copied in full, so the current file is still in use."
        }
    }
}

/// Minimal wrapper over the SQLite that ships with macOS.
final class Database {
    enum Value {
        case text(String)
        case integer(Int)
        case real(Double)
    }

    struct Row {
        fileprivate let statement: OpaquePointer

        func text(_ column: Int32) -> String {
            sqlite3_column_text(statement, column).map { String(cString: $0) } ?? ""
        }

        func integer(_ column: Int32) -> Int {
            Int(sqlite3_column_int64(statement, column))
        }

        func real(_ column: Int32) -> Double {
            sqlite3_column_double(statement, column)
        }
    }

    private var handle: OpaquePointer?

    /// Opens (or creates) the database at `url`.
    init(url: URL) throws {
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) == SQLITE_OK else {
            let error = lastError
            sqlite3_close_v2(handle)
            throw error
        }
        sqlite3_busy_timeout(handle, 2_000)
        try execute("PRAGMA foreign_keys = ON")
    }

    deinit {
        sqlite3_close_v2(handle)
    }

    func execute(_ sql: String, _ values: [Value] = []) throws {
        _ = try query(sql, values) { _ in }
    }

    func query<T>(_ sql: String, _ values: [Value] = [], map: (Row) throws -> T) throws -> [T] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw lastError
        }
        defer { sqlite3_finalize(statement) }

        for (index, value) in values.enumerated() {
            let position = Int32(index + 1)
            let status = switch value {
            case .text(let text): sqlite3_bind_text(statement, position, text, -1, Self.transient)
            case .integer(let integer): sqlite3_bind_int64(statement, position, Int64(integer))
            case .real(let real): sqlite3_bind_double(statement, position, real)
            }
            guard status == SQLITE_OK else { throw lastError }
        }

        var rows: [T] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: rows.append(try map(Row(statement: statement)))
            case SQLITE_DONE: return rows
            default: throw lastError
            }
        }
    }

    func transaction(_ body: () throws -> Void) throws {
        try execute("BEGIN IMMEDIATE")
        do {
            try body()
            try execute("COMMIT")
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    private var lastError: DatabaseError {
        if handle != nil, Self.movedCodes.contains(sqlite3_extended_errcode(handle)) { return .moved }
        return .sqlite(handle.map { String(cString: sqlite3_errmsg($0)) } ?? "out of memory")
    }

    /// `SQLITE_READONLY_DBMOVED` and `SQLITE_IOERR_VNODE`, macros that Swift
    /// can't import. Which one is reported depends on whether macOS has told
    /// SQLite about the move yet.
    private static let movedCodes = [SQLITE_READONLY | (4 << 8), SQLITE_IOERR | (27 << 8)]

    /// Tells SQLite to copy bound strings, which only live for the call.
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
}
