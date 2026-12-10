import Foundation
import GRDB
import ZIPFoundation

public enum BackupImportError: Error, LocalizedError {
    case unsupportedFormat
    case missingArchiveEntry(String)
    case unreadableDatabase

    public var errorDescription: String? {
        switch self {
        case .unsupportedFormat: "Unrecognized backup format. Expected Tachimanga (.tmb) or Eclipse (.eclipsebk)."
        case .missingArchiveEntry(let name): "Backup archive is missing required entry: \(name)."
        case .unreadableDatabase: "Unable to read SQLite database inside backup."
        }
    }
}

public struct ImportedMangaEntry: Sendable, Hashable {
    public var manga: MangaRecord
    public var chapters: [ChapterRecord]
    public var categoryNames: [String]

    public init(manga: MangaRecord, chapters: [ChapterRecord], categoryNames: [String]) {
        self.manga = manga
        self.chapters = chapters
        self.categoryNames = categoryNames
    }
}

public struct ImportBundle: Sendable {
    public var format: BackupFormat
    public var fileName: String
    public var categories: [String]
    public var entries: [ImportedMangaEntry]
    public var sessions: [ReadingSessionRecord]
    public var sources: [SourceConfigRecord]

    public init(
        format: BackupFormat,
        fileName: String,
        categories: [String],
        entries: [ImportedMangaEntry],
        sessions: [ReadingSessionRecord],
        sources: [SourceConfigRecord]
    ) {
        self.format = format
        self.fileName = fileName
        self.categories = categories
        self.entries = entries
        self.sessions = sessions
        self.sources = sources
    }
}

public enum ConflictChoice: String, Sendable, CaseIterable {
    case keepLocal
    case useBackup
}

public struct ImportConflict: Identifiable, Sendable, Hashable {
    public var id: String
    public var mangaTitle: String
    public var localChapter: Int
    public var localPage: Int
    public var backupChapter: Int
    public var backupPage: Int
    public var resolution: ConflictChoice

    public init(
        id: String,
        mangaTitle: String,
        localChapter: Int,
        localPage: Int,
        backupChapter: Int,
        backupPage: Int,
        resolution: ConflictChoice = .keepLocal
    ) {
        self.id = id
        self.mangaTitle = mangaTitle
        self.localChapter = localChapter
        self.localPage = localPage
        self.backupChapter = backupChapter
        self.backupPage = backupPage
        self.resolution = resolution
    }
}

public struct ImportPreview: Sendable {
    public var format: BackupFormat
    public var fileName: String
    public var newTitleCount: Int
    public var mergedTitleCount: Int
    public var sessionCount: Int
    public var conflicts: [ImportConflict]

    public init(
        format: BackupFormat,
        fileName: String,
        newTitleCount: Int,
        mergedTitleCount: Int,
        sessionCount: Int,
        conflicts: [ImportConflict]
    ) {
        self.format = format
        self.fileName = fileName
        self.newTitleCount = newTitleCount
        self.mergedTitleCount = mergedTitleCount
        self.sessionCount = sessionCount
        self.conflicts = conflicts
    }
}

public struct ImportReport: Sendable {
    public var titlesAdded: Int
    public var titlesUpdated: Int
    public var chaptersImported: Int
    public var sessionsImported: Int

    public init(titlesAdded: Int, titlesUpdated: Int, chaptersImported: Int, sessionsImported: Int) {
        self.titlesAdded = titlesAdded
        self.titlesUpdated = titlesUpdated
        self.chaptersImported = chaptersImported
        self.sessionsImported = sessionsImported
    }
}

public struct BackupImportService: Sendable {
    public init() {}

    public func detectFormat(url: URL) -> BackupFormat {
        let ext = url.pathExtension.lowercased()
        if ext == "tmb" { return .tachimanga }
        if ext == "eclipsebk" { return .eclipse }
        let fileURL = url.isFileURL ? url : URL(fileURLWithPath: url.path)
        guard let archive = try? Archive(url: fileURL, accessMode: .read) else { return .unknown }
        if archive.contains(where: { $0.path.lowercased().hasSuffix("contents.zip") }) {
            return .tachimanga
        }
        if archive.contains(where: { $0.path.lowercased().hasSuffix("snapshot.json") }) {
            return .eclipse
        }
        return .unknown
    }

    public func parse(url: URL) throws -> ImportBundle {
        let fileURL = url.isFileURL ? url : URL(fileURLWithPath: url.path)
        switch detectFormat(url: fileURL) {
        case .tachimanga:
            return try parseTachimanga(url: fileURL)
        case .eclipse:
            return try parseEclipse(url: fileURL)
        case .unknown:
            throw BackupImportError.unsupportedFormat
        }
    }

    // MARK: - Tachimanga (.tmb) Importer

    public func parseTachimanga(url: URL) throws -> ImportBundle {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("genesis-tmb-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let outer = try Archive(url: url, accessMode: .read)
        guard let contentsEntry = outer.first(where: { $0.path.lowercased().hasSuffix("contents.zip") }) else {
            throw BackupImportError.missingArchiveEntry("contents.zip")
        }
        let contentsZipURL = tempRoot.appendingPathComponent("contents.zip")
        _ = try outer.extract(contentsEntry, to: contentsZipURL)

        let inner = try Archive(url: contentsZipURL, accessMode: .read)
        guard let dbEntry = inner.first(where: { $0.path.lowercased().hasSuffix("tachimanga.db") || $0.path.lowercased().hasSuffix(".db") }) else {
            throw BackupImportError.missingArchiveEntry("tachimanga.db")
        }
        let dbURL = tempRoot.appendingPathComponent("tachimanga.db")
        _ = try inner.extract(dbEntry, to: dbURL)

        var cfg = Configuration()
        cfg.readonly = true
        let extDB = try DatabaseQueue(path: dbURL.path, configuration: cfg)

        return try extDB.read { db in
            let tableNames = Set(try String.fetchAll(db, sql: "SELECT name FROM sqlite_master WHERE type = 'table'"))
            guard tableNames.contains("Manga") else {
                throw BackupImportError.unreadableDatabase
            }

            var sourceNames: [Int64: String] = [:]
            var sourceLangs: [Int64: String] = [:]
            var importedSources: [SourceConfigRecord] = []
            if tableNames.contains("Source") {
                let rows = try Row.fetchAll(db, sql: "SELECT id, name, lang, is_nsfw FROM Source")
                for row in rows {
                    let sId: Int64 = row["id"]
                    let name: String = row["name"] ?? "Source \(sId)"
                    let lang: String = row["lang"] ?? "EN"
                    let nsfw: Bool = row["is_nsfw"] ?? false
                    sourceNames[sId] = name
                    sourceLangs[sId] = lang
                    importedSources.append(
                        SourceConfigRecord(
                            id: "tmb-\(sId)",
                            name: name,
                            repoName: "Tachimanga Import",
                            language: lang.uppercased(),
                            version: "Imported",
                            runtime: "TACHIYOMI",
                            baseUrl: "",
                            isNSFW: nsfw,
                            isMain: false,
                            isInstalled: true,
                            accentHex: "#D93648"
                        )
                    )
                }
            }

            var catMap: [Int64: String] = [:]
            var catNames: [String] = []
            if tableNames.contains("Category") {
                let rows = try Row.fetchAll(db, sql: "SELECT id, name FROM Category ORDER BY \"order\" ASC")
                for row in rows {
                    let cId: Int64 = row["id"]
                    let name: String = row["name"] ?? "Library"
                    catMap[cId] = name
                    if !catNames.contains(name) { catNames.append(name) }
                }
            }

            var mangaCats: [Int64: [String]] = [:]
            if tableNames.contains("CategoryManga") {
                let rows = try Row.fetchAll(db, sql: "SELECT category, manga FROM CategoryManga")
                for row in rows {
                    let cId: Int64 = row["category"]
                    let mId: Int64 = row["manga"]
                    if let cName = catMap[cId] {
                        mangaCats[mId, default: []].append(cName)
                    }
                }
            }

            var historyDurationByManga: [Int64: Int] = [:]
            if tableNames.contains("History") {
                let rows = try Row.fetchAll(db, sql: "SELECT manga_id, read_duration FROM History WHERE is_delete = 0")
                for row in rows {
                    let mId: Int64 = row["manga_id"]
                    let rawDur: Int = row["read_duration"] ?? 0
                    historyDurationByManga[mId, default: 0] += Self.normalizeDurationSeconds(rawDur)
                }
            }

            let mangaRows = try Row.fetchAll(db, sql: """
                SELECT id, url, title, author, artist, description, genre, status, thumbnail_url,
                       in_library, in_library_at, source, real_url
                FROM Manga
                WHERE in_library = 1
                """)

            var tmbIdToGenesisId: [Int64: String] = [:]
            var entries: [ImportedMangaEntry] = []

            for row in mangaRows {
                let oldId: Int64 = row["id"]
                let url: String = row["url"] ?? ""
                let title: String = row["title"] ?? "Untitled"
                let author: String = row["author"] ?? row["artist"] ?? "Unknown"
                let synopsis: String = row["description"] ?? ""
                let genre: String = row["genre"] ?? ""
                let statusInt: Int = row["status"] ?? 0
                let coverUrl: String = row["thumbnail_url"] ?? ""
                let sourceInt: Int64 = row["source"] ?? 0
                let realUrl: String = row["real_url"] ?? ""
                let inLibAt: Int64 = row["in_library_at"] ?? 0

                let sourceIdStr = String(sourceInt)
                let sourceTitle = sourceNames[sourceInt] ?? "Source \(sourceInt)"
                let genesisId = "tmb-\(sourceIdStr)-\(oldId)"
                tmbIdToGenesisId[oldId] = genesisId

                var chapters: [ChapterRecord] = []
                if tableNames.contains("Chapter") {
                    let chRows = try Row.fetchAll(db, sql: """
                        SELECT url, name, date_upload, chapter_number, scanlator, read, bookmark,
                               last_page_read, last_read_at, source_order, page_count
                        FROM Chapter
                        WHERE manga = ?
                        ORDER BY chapter_number DESC
                        """, arguments: [oldId])
                    for cRow in chRows {
                        let chNum: Double = cRow["chapter_number"] ?? 0
                        let isRead: Bool = cRow["read"] ?? false
                        let isBm: Bool = cRow["bookmark"] ?? false
                        let lastPage: Int = max(1, (cRow["last_page_read"] ?? 0) + 1)
                        let rawLastRead: Int64 = cRow["last_read_at"] ?? 0
                        let rawUpload: Int64 = cRow["date_upload"] ?? 0
                        chapters.append(
                            ChapterRecord(
                                id: "\(genesisId)-ch-\(chapters.count)",
                                mangaId: genesisId,
                                url: cRow["url"] ?? "",
                                name: cRow["name"] ?? "Chapter \(chNum)",
                                chapterNumber: chNum,
                                scanlator: cRow["scanlator"] ?? "Unknown",
                                uploadedAt: Self.dateFromEpoch(rawUpload) ?? Date(),
                                sourceOrder: cRow["source_order"] ?? chapters.count,
                                isRead: isRead,
                                isBookmarked: isBm,
                                lastPageRead: lastPage,
                                lastReadAt: rawLastRead > 0 ? Self.dateFromEpoch(rawLastRead) : nil,
                                pageCount: max(1, cRow["page_count"] ?? 24)
                            )
                        )
                    }
                }

                let readChapters = chapters.filter(\.isRead)
                let latestRead = chapters.max { ($0.lastReadAt ?? .distantPast) < ($1.lastReadAt ?? .distantPast) }
                let curCh = latestRead?.chapterNumber ?? (readChapters.map(\.chapterNumber).max() ?? 1)
                let curPage = latestRead?.lastPageRead ?? 1
                let mins = Double(historyDurationByManga[oldId] ?? 0) / 60.0

                let isNSFW = genre.lowercased().contains("hentai") || genre.lowercased().contains("adult") || genre.lowercased().contains("ecchi")
                let statusText = statusInt == 2 ? "Completed" : (statusInt == 4 ? "Hiatus" : "Ongoing")

                let record = MangaRecord(
                    id: genesisId,
                    sourceId: sourceIdStr,
                    sourceName: sourceTitle,
                    url: url,
                    siteUrl: realUrl,
                    title: title,
                    author: author,
                    synopsis: synopsis,
                    genresCSV: genre,
                    themesCSV: "",
                    status: statusText,
                    coverUrl: coverUrl,
                    coverAssetKey: "imported",
                    isNSFW: isNSFW,
                    inLibrary: true,
                    dateAdded: Self.dateFromEpoch(inLibAt) ?? Date(),
                    lastReadAt: latestRead?.lastReadAt,
                    preferredScanlator: "Auto",
                    totalChapters: chapters.count,
                    readChapters: readChapters.count,
                    currentChapterNumber: curCh,
                    currentPage: curPage,
                    totalPages: latestRead?.pageCount ?? 24,
                    totalMinutesRead: mins
                )
                entries.append(ImportedMangaEntry(manga: record, chapters: chapters, categoryNames: mangaCats[oldId] ?? []))
            }

            var sessions: [ReadingSessionRecord] = []
            if tableNames.contains("Stats") {
                let statRows = try Row.fetchAll(db, sql: "SELECT day, manga_id, read_duration FROM Stats WHERE is_delete = 0")
                for sRow in statRows {
                    let oldMangaId: Int64 = sRow["manga_id"]
                    guard let genesisId = tmbIdToGenesisId[oldMangaId] else { continue }
                    let rawDay: Int64 = sRow["day"] ?? 0
                    let rawDur: Int = sRow["read_duration"] ?? 0
                    let sec = Self.normalizeDurationSeconds(rawDur)
                    if sec <= 0 { continue }
                    sessions.append(
                        ReadingSessionRecord(
                            mangaId: genesisId,
                            localDay: Self.dayString(fromStatDay: rawDay),
                            activeSeconds: sec,
                            pagesRead: max(1, sec / 25),
                            chaptersCompleted: 0,
                            origin: "tachimanga"
                        )
                    )
                }
            }

            return ImportBundle(
                format: .tachimanga,
                fileName: url.lastPathComponent,
                categories: catNames,
                entries: entries,
                sessions: sessions,
                sources: importedSources
            )
        }
    }

    // MARK: - Eclipse (.eclipsebk) Importer

    private struct EclipseSnapshot: Decodable {
        struct TitleItem: Decodable {
            var id: String
            var title: String
            var author: String?
            var sourceId: String?
            var remoteUrl: String?
            var coverUrl: String?
            var summary: String?
            var genres: [String]?
            var totalChapters: Int?
            var totalPages: Int?
            var mature: Bool?
            var publishStatus: String?
        }
        struct ChapterItem: Decodable {
            var id: String
            var titleId: String
            var remoteId: String?
            var number: Double?
            var title: String?
            var pageCount: Int?
            var publishedAt: String?
            var sourceOrder: Int?
        }
        struct CategoryItem: Decodable {
            var id: String
            var name: String
        }
        struct LibraryEntry: Decodable {
            var titleId: String
            var categoryIds: [String]?
            var addedAt: String?
        }
        struct ChapterProgressItem: Decodable {
            var currentPage: Int?
            var furthestPageSeen: Int?
            var pageCount: Int?
            var completed: Bool?
            var lastReadAt: String?
        }
        struct ProgressItem: Decodable {
            var titleId: String
            var currentPage: Int?
            var pageCount: Int?
            var currentChapter: Double?
            var completedChapters: Int?
            var lastReadAt: String?
            var totalReadingMinutes: Double?
            var chapterProgress: [String: ChapterProgressItem]?
        }
        struct ConnectorItem: Decodable {
            var sourceId: String?
            var name: String?
            var language: String?
            var enabled: Bool?
            var mature: Bool?
            var baseUrl: String?
        }

        var titles: [TitleItem]
        var chapters: [ChapterItem]?
        var categories: [CategoryItem]?
        var libraryEntries: [LibraryEntry]?
        var progress: [ProgressItem]?
        var sourceConnectors: [ConnectorItem]?
        var readerModes: [String: String]?
    }

    private struct EclipseActivityArchiveItem: Decodable {
        var titleId: String
        var date: String
        var pagesRead: Int?
        var chaptersCompleted: Int?
        var minutesRead: Double?
    }

    public func parseEclipse(url: URL) throws -> ImportBundle {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("genesis-ec-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let archive = try Archive(url: url, accessMode: .read)
        guard let snapEntry = archive.first(where: { $0.path.lowercased().hasSuffix("snapshot.json") }) else {
            throw BackupImportError.missingArchiveEntry("snapshot.json")
        }
        let snapURL = tempRoot.appendingPathComponent("snapshot.json")
        _ = try archive.extract(snapEntry, to: snapURL)
        let snapData = try Data(contentsOf: snapURL)
        let snapshot = try JSONDecoder().decode(EclipseSnapshot.self, from: snapData)

        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let fallbackISO = ISO8601DateFormatter()

        func parseISODate(_ str: String?) -> Date? {
            guard let str, !str.isEmpty else { return nil }
            return isoFormatter.date(from: str) ?? fallbackISO.date(from: str)
        }

        let catLookup = Dictionary(uniqueKeysWithValues: (snapshot.categories ?? []).map { ($0.id, $0.name) })
        let catNames = (snapshot.categories ?? []).map(\.name)
        let libLookup = Dictionary((snapshot.libraryEntries ?? []).map { ($0.titleId, $0) }, uniquingKeysWith: { a, _ in a })
        let progressLookup = Dictionary((snapshot.progress ?? []).map { ($0.titleId, $0) }, uniquingKeysWith: { a, _ in a })
        let chaptersByTitle = Dictionary(grouping: snapshot.chapters ?? [], by: \.titleId)
        let sourceNameById = Dictionary((snapshot.sourceConnectors ?? []).compactMap { c -> (String, String)? in
            guard let sId = c.sourceId, let nm = c.name else { return nil }
            return (sId, nm)
        }, uniquingKeysWith: { a, _ in a })

        var entries: [ImportedMangaEntry] = []
        var titleIdToGenesisId: [String: String] = [:]

        for item in snapshot.titles {
            let libEntry = libLookup[item.id]
            let inLib = libEntry != nil
            guard inLib || progressLookup[item.id] != nil else { continue }

            let prog = progressLookup[item.id]
            let srcId = item.sourceId ?? "eclipse"
            let srcName = sourceNameById[srcId] ?? "Eclipse Source"
            let genesisId = "ec-\(item.id)"
            titleIdToGenesisId[item.id] = genesisId

            let chProgress = prog?.chapterProgress ?? [:]
            let rawChapters = chaptersByTitle[item.id] ?? []
            let chapters: [ChapterRecord] = rawChapters.enumerated().map { idx, ch in
                let cProg = chProgress[ch.id]
                let page = max(1, cProg?.furthestPageSeen ?? cProg?.currentPage ?? 1)
                return ChapterRecord(
                    id: "\(genesisId)-ch-\(idx)",
                    mangaId: genesisId,
                    url: ch.remoteId ?? ch.id,
                    name: ch.title ?? "Chapter \(ch.number ?? Double(idx + 1))",
                    chapterNumber: ch.number ?? Double(idx + 1),
                    scanlator: "Official",
                    uploadedAt: parseISODate(ch.publishedAt) ?? Date(),
                    sourceOrder: ch.sourceOrder ?? idx,
                    isRead: cProg?.completed ?? false,
                    isBookmarked: false,
                    lastPageRead: page,
                    lastReadAt: parseISODate(cProg?.lastReadAt),
                    pageCount: max(1, ch.pageCount ?? cProg?.pageCount ?? 24)
                )
            }

            let mappedCats = (libEntry?.categoryIds ?? []).compactMap { catLookup[$0] }
            let record = MangaRecord(
                id: genesisId,
                sourceId: srcId,
                sourceName: srcName,
                url: item.remoteUrl ?? item.id,
                siteUrl: item.remoteUrl ?? "",
                title: item.title,
                author: item.author ?? "Unknown",
                synopsis: item.summary ?? "",
                genresCSV: (item.genres ?? []).joined(separator: ", "),
                themesCSV: "",
                status: item.publishStatus ?? "Ongoing",
                coverUrl: item.coverUrl ?? "",
                coverAssetKey: "imported",
                isNSFW: item.mature ?? false,
                inLibrary: inLib,
                dateAdded: parseISODate(libEntry?.addedAt) ?? Date(),
                lastReadAt: parseISODate(prog?.lastReadAt),
                preferredScanlator: "Auto",
                readingModeOverride: snapshot.readerModes?[item.id],
                totalChapters: max(item.totalChapters ?? 0, chapters.count),
                readChapters: prog?.completedChapters ?? chapters.filter(\.isRead).count,
                currentChapterNumber: prog?.currentChapter ?? 1,
                currentPage: max(1, prog?.currentPage ?? 1),
                totalPages: max(1, prog?.pageCount ?? item.totalPages ?? 24),
                totalMinutesRead: prog?.totalReadingMinutes ?? 0
            )
            entries.append(ImportedMangaEntry(manga: record, chapters: chapters, categoryNames: mappedCats))
        }

        var sessions: [ReadingSessionRecord] = []
        if let actEntry = archive.first(where: { $0.path.lowercased().hasSuffix("activity-archive.json") }) {
            let actURL = tempRoot.appendingPathComponent("activity-archive.json")
            _ = try archive.extract(actEntry, to: actURL)
            let actData = try Data(contentsOf: actURL)
            let items = try JSONDecoder().decode([EclipseActivityArchiveItem].self, from: actData)
            for act in items {
                let dayStr = String(act.date.prefix(10))
                let targetId = titleIdToGenesisId[act.titleId] ?? "ec-\(act.titleId)"
                let seconds = Int((act.minutesRead ?? 0) * 60.0)
                if seconds <= 0 && (act.pagesRead ?? 0) <= 0 { continue }
                sessions.append(
                    ReadingSessionRecord(
                        mangaId: targetId,
                        localDay: dayStr,
                        activeSeconds: max(60, seconds),
                        pagesRead: act.pagesRead ?? 0,
                        chaptersCompleted: act.chaptersCompleted ?? 0,
                        origin: "eclipse"
                    )
                )
            }
        }

        return ImportBundle(
            format: .eclipse,
            fileName: url.lastPathComponent,
            categories: catNames,
            entries: entries,
            sessions: sessions,
            sources: []
        )
    }

    // MARK: - Dry-Run Preview & Transactional Merge

    public func previewImport(bundle: ImportBundle, against database: DatabaseManager) throws -> ImportPreview {
        let localManga = try database.fetchAllManga()
        var newCount = 0
        var mergeCount = 0
        var conflicts: [ImportConflict] = []

        for entry in bundle.entries {
            if let existing = Self.findMatchingLocal(for: entry.manga, in: localManga) {
                mergeCount += 1
                let localCh = max(existing.readChapters, Int(existing.currentChapterNumber))
                let backupCh = max(entry.manga.readChapters, Int(entry.manga.currentChapterNumber))
                if localCh > backupCh || (localCh == backupCh && existing.currentPage > entry.manga.currentPage) {
                    conflicts.append(
                        ImportConflict(
                            id: existing.id,
                            mangaTitle: existing.title,
                            localChapter: localCh,
                            localPage: existing.currentPage,
                            backupChapter: backupCh,
                            backupPage: entry.manga.currentPage,
                            resolution: .keepLocal
                        )
                    )
                }
            } else {
                newCount += 1
            }
        }

        return ImportPreview(
            format: bundle.format,
            fileName: bundle.fileName,
            newTitleCount: newCount,
            mergedTitleCount: mergeCount,
            sessionCount: bundle.sessions.count,
            conflicts: conflicts
        )
    }

    @discardableResult
    public func applyImport(
        bundle: ImportBundle,
        strategy: MergeStrategy = .smartMerge,
        resolutions: [String: ConflictChoice] = [:],
        to database: DatabaseManager
    ) throws -> ImportReport {
        try database.dbQueue.write { db in
            let existingCategories = try CategoryRecord.fetchAll(db)
            var categoryIdByLowerName = Dictionary(
                existingCategories.map { ($0.name.lowercased(), $0.id) },
                uniquingKeysWith: { a, _ in a }
            )
            var nextCatOrder = (existingCategories.map(\.sortOrder).max() ?? -1) + 1
            for catName in bundle.categories {
                let key = catName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !key.isEmpty, categoryIdByLowerName[key] == nil else { continue }
                let newCat = CategoryRecord(name: catName, sortOrder: nextCatOrder)
                nextCatOrder += 1
                try newCat.insert(db)
                categoryIdByLowerName[key] = newCat.id
            }

            var existingManga = try MangaRecord.fetchAll(db)
            var importedToLocalMangaId: [String: String] = [:]
            var added = 0
            var updated = 0
            var chaptersCount = 0

            for entry in bundle.entries {
                if var local = Self.findMatchingLocal(for: entry.manga, in: existingManga) {
                    updated += 1
                    importedToLocalMangaId[entry.manga.id] = local.id

                    let choice = resolutions[local.id]
                    let preferBackupForThis: Bool = {
                        switch strategy {
                        case .preferBackup: return true
                        case .keepMine: return false
                        case .smartMerge:
                            if let choice { return choice == .useBackup }
                            return entry.manga.readChapters > local.readChapters ||
                                (entry.manga.readChapters == local.readChapters && entry.manga.currentChapterNumber > local.currentChapterNumber)
                        }
                    }()

                    if strategy != .keepMine {
                        local.inLibrary = local.inLibrary || entry.manga.inLibrary
                        local.totalChapters = max(local.totalChapters, entry.manga.totalChapters)
                        local.totalMinutesRead = max(local.totalMinutesRead, entry.manga.totalMinutesRead)
                        if local.synopsis.isEmpty { local.synopsis = entry.manga.synopsis }
                        if local.coverUrl.isEmpty { local.coverUrl = entry.manga.coverUrl }

                        if preferBackupForThis {
                            local.readChapters = entry.manga.readChapters
                            local.currentChapterNumber = entry.manga.currentChapterNumber
                            local.currentPage = entry.manga.currentPage
                            local.lastReadAt = entry.manga.lastReadAt ?? local.lastReadAt
                        } else {
                            local.readChapters = max(local.readChapters, entry.manga.readChapters)
                        }
                        try local.update(db)
                    }

                    for catName in entry.categoryNames {
                        if let catId = categoryIdByLowerName[catName.lowercased()] {
                            try CategoryMangaRecord(categoryId: catId, mangaId: local.id).save(db)
                        }
                    }

                    // Merge missing chapters without duplicating existing chapter numbers
                    let existingChNums = Set(
                        try Double.fetchAll(db, sql: "SELECT chapterNumber FROM chapter WHERE mangaId = ?", arguments: [local.id])
                    )
                    for var ch in entry.chapters where !existingChNums.contains(ch.chapterNumber) {
                        ch.mangaId = local.id
                        ch.id = "\(local.id)-imp-\(UUID().uuidString.prefix(8))"
                        try ch.insert(db)
                        chaptersCount += 1
                    }
                } else {
                    added += 1
                    let inserted = entry.manga
                    try inserted.insert(db)
                    existingManga.append(inserted)
                    importedToLocalMangaId[entry.manga.id] = inserted.id

                    for ch in entry.chapters {
                        try ch.insert(db)
                        chaptersCount += 1
                    }
                    for catName in entry.categoryNames {
                        if let catId = categoryIdByLowerName[catName.lowercased()] {
                            try CategoryMangaRecord(categoryId: catId, mangaId: inserted.id).save(db)
                        }
                    }
                }
            }

            var sessionsImported = 0
            for var sess in bundle.sessions {
                guard let resolvedMangaId = importedToLocalMangaId[sess.mangaId] else { continue }
                sess.mangaId = resolvedMangaId
                let dupCount = try Int.fetchOne(
                    db,
                    sql: "SELECT COUNT(*) FROM reading_session WHERE mangaId = ? AND localDay = ? AND origin = ?",
                    arguments: [sess.mangaId, sess.localDay, sess.origin]
                ) ?? 0
                if dupCount == 0 {
                    try sess.insert(db)
                    sessionsImported += 1
                }
            }

            for src in bundle.sources {
                let exists = try SourceConfigRecord.fetchOne(db, key: src.id) != nil
                if !exists {
                    try src.insert(db)
                }
            }

            return ImportReport(
                titlesAdded: added,
                titlesUpdated: updated,
                chaptersImported: chaptersCount,
                sessionsImported: sessionsImported
            )
        }
    }

    // MARK: - Helpers

    private static func findMatchingLocal(for incoming: MangaRecord, in locals: [MangaRecord]) -> MangaRecord? {
        if let exact = locals.first(where: { $0.sourceId == incoming.sourceId && $0.url == incoming.url && !incoming.url.isEmpty }) {
            return exact
        }
        let normIncoming = normalizeTitle(incoming.title)
        return locals.first { normalizeTitle($0.title) == normIncoming && !normIncoming.isEmpty }
    }

    private static func normalizeTitle(_ title: String) -> String {
        title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func normalizeDurationSeconds(_ raw: Int) -> Int {
        guard raw > 0 else { return 0 }
        return raw > 86_400 ? raw / 1000 : raw
    }

    private static func dateFromEpoch(_ raw: Int64) -> Date? {
        guard raw > 0 else { return nil }
        let seconds = raw > 10_000_000_000 ? TimeInterval(raw) / 1000.0 : TimeInterval(raw)
        return Date(timeIntervalSince1970: seconds)
    }

    private static func dayString(fromStatDay raw: Int64) -> String {
        if raw >= 19_000_000 && raw <= 21_000_000 {
            let str = String(raw)
            if str.count == 8 {
                let y = str.prefix(4)
                let m = str.dropFirst(4).prefix(2)
                let d = str.suffix(2)
                return "\(y)-\(m)-\(d)"
            }
        }
        let date = dateFromEpoch(raw) ?? Date()
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        return fmt.string(from: date)
    }
}
