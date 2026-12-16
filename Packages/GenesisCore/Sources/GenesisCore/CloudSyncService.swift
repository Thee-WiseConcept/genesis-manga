import Foundation
import GRDB

public struct CloudSyncSnapshot: Codable, Sendable {
    public var schemaVersion: Int
    public var deviceId: String
    public var exportedAt: Date
    public var manga: [MangaRecord]
    public var categories: [CategoryRecord]
    public var categoryLinks: [CategoryMangaRecord]
    public var sessions: [ReadingSessionRecord]

    public init(
        schemaVersion: Int = 1,
        deviceId: String,
        exportedAt: Date = Date(),
        manga: [MangaRecord],
        categories: [CategoryRecord],
        categoryLinks: [CategoryMangaRecord],
        sessions: [ReadingSessionRecord]
    ) {
        self.schemaVersion = schemaVersion
        self.deviceId = deviceId
        self.exportedAt = exportedAt
        self.manga = manga
        self.categories = categories
        self.categoryLinks = categoryLinks
        self.sessions = sessions
    }
}

public struct WebDAVSyncConfig: Codable, Sendable {
    public var serverURL: String
    public var username: String
    public var password: String
    public var fileName: String

    public init(
        serverURL: String,
        username: String = "",
        password: String = "",
        fileName: String = "genesis-sync.json"
    ) {
        self.serverURL = serverURL
        self.username = username
        self.password = password
        self.fileName = fileName
    }

    public func resolvedFileURL() -> URL? {
        let trimmed = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let normalized = trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://")
            ? trimmed
            : "https://\(trimmed)"
        guard let base = URL(string: normalized) else { return nil }
        if base.lastPathComponent.lowercased().hasSuffix(".json") {
            return base
        }
        return base.appendingPathComponent(fileName)
    }
}

public struct CloudSyncMergeResult: Sendable {
    public let addedTitles: Int
    public let updatedTitles: Int
    public let mergedSessions: Int
    public let totalLibraryCount: Int
    public let syncedAt: Date

    public init(
        addedTitles: Int,
        updatedTitles: Int,
        mergedSessions: Int,
        totalLibraryCount: Int,
        syncedAt: Date = Date()
    ) {
        self.addedTitles = addedTitles
        self.updatedTitles = updatedTitles
        self.mergedSessions = mergedSessions
        self.totalLibraryCount = totalLibraryCount
        self.syncedAt = syncedAt
    }
}

public struct CloudSyncService: Sendable {
    public init() {}

    public func buildSnapshot(from db: DatabaseManager, deviceId: String) throws -> CloudSyncSnapshot {
        let manga = try db.fetchAllManga()
        let categories = try db.fetchCategories()
        let links = try db.fetchCategoryLinks()
        let sessions = try db.fetchSessions()
        return CloudSyncSnapshot(
            schemaVersion: 1,
            deviceId: deviceId,
            exportedAt: Date(),
            manga: manga,
            categories: categories,
            categoryLinks: links,
            sessions: sessions
        )
    }

    @discardableResult
    public func mergeSnapshot(_ remote: CloudSyncSnapshot, into db: DatabaseManager) throws -> CloudSyncMergeResult {
        var addedTitles = 0
        var updatedTitles = 0
        var mergedSessions = 0

        try db.dbQueue.write { conn in
            for cat in remote.categories {
                if try CategoryRecord.fetchOne(conn, key: cat.id) == nil {
                    try cat.save(conn)
                }
            }

            for r in remote.manga {
                if var local = try MangaRecord.fetchOne(conn, key: r.id) {
                    var changed = false
                    if r.inLibrary && !local.inLibrary {
                        local.inLibrary = true
                        changed = true
                    }
                    if r.currentChapterNumber > local.currentChapterNumber {
                        local.currentChapterNumber = r.currentChapterNumber
                        local.currentPage = r.currentPage
                        changed = true
                    } else if r.currentChapterNumber == local.currentChapterNumber && r.currentPage > local.currentPage {
                        local.currentPage = r.currentPage
                        changed = true
                    }
                    if r.readChapters > local.readChapters {
                        local.readChapters = r.readChapters
                        changed = true
                    }
                    if r.totalChapters > local.totalChapters {
                        local.totalChapters = r.totalChapters
                        changed = true
                    }
                    if r.totalMinutesRead > local.totalMinutesRead {
                        local.totalMinutesRead = r.totalMinutesRead
                        changed = true
                    }
                    if let rLast = r.lastReadAt, (local.lastReadAt == nil || rLast > local.lastReadAt!) {
                        local.lastReadAt = rLast
                        changed = true
                    }
                    if local.customCoverPath == nil, let rCustom = r.customCoverPath, !rCustom.isEmpty {
                        local.customCoverPath = rCustom
                        changed = true
                    }
                    if changed {
                        try local.update(conn)
                        updatedTitles += 1
                    }
                } else {
                    try r.save(conn)
                    if r.inLibrary {
                        addedTitles += 1
                    }
                }
            }

            let validCategories = Set(try String.fetchAll(conn, sql: "SELECT id FROM category"))
            let validManga = Set(try String.fetchAll(conn, sql: "SELECT id FROM manga"))
            for link in remote.categoryLinks where validCategories.contains(link.categoryId) && validManga.contains(link.mangaId) {
                try link.save(conn)
            }

            for sess in remote.sessions where validManga.contains(sess.mangaId) {
                if try ReadingSessionRecord.fetchOne(conn, key: sess.id) == nil {
                    try sess.insert(conn)
                    mergedSessions += 1
                }
            }
        }

        let libraryCount = try db.fetchLibrary().count
        return CloudSyncMergeResult(
            addedTitles: addedTitles,
            updatedTitles: updatedTitles,
            mergedSessions: mergedSessions,
            totalLibraryCount: libraryCount,
            syncedAt: Date()
        )
    }

    public func encodeSnapshot(_ snapshot: CloudSyncSnapshot) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(snapshot)
    }

    public func decodeSnapshot(_ data: Data) throws -> CloudSyncSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(CloudSyncSnapshot.self, from: data)
    }

    public func syncWebDAV(
        config: WebDAVSyncConfig,
        db: DatabaseManager,
        deviceId: String
    ) async throws -> CloudSyncMergeResult {
        guard let fileURL = config.resolvedFileURL() else {
            throw SourceRuntimeError.invalidURL(config.serverURL)
        }

        var authHeader: String?
        if !config.username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            !config.password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let raw = "\(config.username):\(config.password)"
            authHeader = "Basic \(Data(raw.utf8).base64EncodedString())"
        }

        var getReq = URLRequest(url: fileURL, timeoutInterval: 20)
        getReq.httpMethod = "GET"
        if let authHeader { getReq.setValue(authHeader, forHTTPHeaderField: "Authorization") }

        let (getData, getResp) = try await URLSession.shared.data(for: getReq)
        var mergeResult = CloudSyncMergeResult(
            addedTitles: 0,
            updatedTitles: 0,
            mergedSessions: 0,
            totalLibraryCount: (try? db.fetchLibrary().count) ?? 0
        )

        if let http = getResp as? HTTPURLResponse {
            if http.statusCode == 200, !getData.isEmpty {
                let remote = try decodeSnapshot(getData)
                mergeResult = try mergeSnapshot(remote, into: db)
            } else if http.statusCode == 401 || http.statusCode == 403 {
                throw SourceRuntimeError.networkFailure("WebDAV authentication failed (HTTP \(http.statusCode))")
            } else if http.statusCode != 404 && !(200...299).contains(http.statusCode) {
                throw SourceRuntimeError.networkFailure("WebDAV GET failed (HTTP \(http.statusCode))")
            }
        }

        let updatedSnapshot = try buildSnapshot(from: db, deviceId: deviceId)
        let encoded = try encodeSnapshot(updatedSnapshot)

        var putReq = URLRequest(url: fileURL, timeoutInterval: 25)
        putReq.httpMethod = "PUT"
        putReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let authHeader { putReq.setValue(authHeader, forHTTPHeaderField: "Authorization") }
        putReq.httpBody = encoded

        let (_, putResp) = try await URLSession.shared.data(for: putReq)
        if let http = putResp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw SourceRuntimeError.networkFailure("WebDAV upload failed (HTTP \(http.statusCode))")
        }

        return mergeResult
    }

    public func syncWithFileURL(
        _ fileURL: URL,
        db: DatabaseManager,
        deviceId: String
    ) throws -> CloudSyncMergeResult {
        var mergeResult = CloudSyncMergeResult(
            addedTitles: 0,
            updatedTitles: 0,
            mergedSessions: 0,
            totalLibraryCount: (try? db.fetchLibrary().count) ?? 0
        )

        if FileManager.default.fileExists(atPath: fileURL.path) {
            let remoteData = try Data(contentsOf: fileURL)
            if !remoteData.isEmpty {
                let remote = try decodeSnapshot(remoteData)
                mergeResult = try mergeSnapshot(remote, into: db)
            }
        }

        let snapshot = try buildSnapshot(from: db, deviceId: deviceId)
        let data = try encodeSnapshot(snapshot)
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: fileURL, options: .atomic)
        return mergeResult
    }
}
