import Foundation
import GRDB

public final class DatabaseManager: Sendable {
    public let dbQueue: DatabaseQueue

    public init(path: String) throws {
        var config = Configuration()
        config.foreignKeysEnabled = true
        self.dbQueue = try DatabaseQueue(path: path, configuration: config)
        try migrate()
    }

    public static func inMemory() throws -> DatabaseManager {
        try DatabaseManager(path: ":memory:")
    }

    private func migrate() throws {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1_initial") { db in
            try db.create(table: "manga") { t in
                t.primaryKey("id", .text)
                t.column("sourceId", .text).notNull()
                t.column("sourceName", .text).notNull()
                t.column("url", .text).notNull()
                t.column("siteUrl", .text).notNull().defaults(to: "")
                t.column("title", .text).notNull()
                t.column("author", .text).notNull().defaults(to: "Unknown")
                t.column("synopsis", .text).notNull().defaults(to: "")
                t.column("genresCSV", .text).notNull().defaults(to: "")
                t.column("themesCSV", .text).notNull().defaults(to: "")
                t.column("status", .text).notNull().defaults(to: "Ongoing")
                t.column("coverUrl", .text).notNull().defaults(to: "")
                t.column("coverAssetKey", .text).notNull().defaults(to: "")
                t.column("isNSFW", .boolean).notNull().defaults(to: false)
                t.column("inLibrary", .boolean).notNull().defaults(to: true)
                t.column("dateAdded", .datetime).notNull()
                t.column("lastReadAt", .datetime)
                t.column("preferredScanlator", .text).notNull().defaults(to: "Auto")
                t.column("readingModeOverride", .text)
                t.column("totalChapters", .integer).notNull().defaults(to: 0)
                t.column("readChapters", .integer).notNull().defaults(to: 0)
                t.column("currentChapterNumber", .double).notNull().defaults(to: 1)
                t.column("currentPage", .integer).notNull().defaults(to: 1)
                t.column("totalPages", .integer).notNull().defaults(to: 24)
                t.column("totalMinutesRead", .double).notNull().defaults(to: 0)
                t.column("localArchivePath", .text)
            }
            try db.create(index: "idx_manga_source_url", on: "manga", columns: ["sourceId", "url"])

            try db.create(table: "chapter") { t in
                t.primaryKey("id", .text)
                t.column("mangaId", .text).notNull().references("manga", onDelete: .cascade)
                t.column("url", .text).notNull()
                t.column("name", .text).notNull()
                t.column("chapterNumber", .double).notNull()
                t.column("scanlator", .text).notNull().defaults(to: "Official")
                t.column("uploadedAt", .datetime).notNull()
                t.column("sourceOrder", .integer).notNull().defaults(to: 0)
                t.column("isRead", .boolean).notNull().defaults(to: false)
                t.column("isBookmarked", .boolean).notNull().defaults(to: false)
                t.column("lastPageRead", .integer).notNull().defaults(to: 1)
                t.column("lastReadAt", .datetime)
                t.column("pageCount", .integer).notNull().defaults(to: 24)
            }
            try db.create(index: "idx_chapter_manga", on: "chapter", columns: ["mangaId", "chapterNumber"])

            try db.create(table: "category") { t in
                t.primaryKey("id", .text)
                t.column("name", .text).notNull()
                t.column("sortOrder", .integer).notNull().defaults(to: 0)
                t.column("isDefault", .boolean).notNull().defaults(to: false)
            }

            try db.create(table: "category_manga") { t in
                t.column("categoryId", .text).notNull().references("category", onDelete: .cascade)
                t.column("mangaId", .text).notNull().references("manga", onDelete: .cascade)
                t.primaryKey(["categoryId", "mangaId"])
            }

            try db.create(table: "reading_session") { t in
                t.primaryKey("id", .text)
                t.column("mangaId", .text).notNull().references("manga", onDelete: .cascade)
                t.column("localDay", .text).notNull()
                t.column("activeSeconds", .integer).notNull().defaults(to: 0)
                t.column("pagesRead", .integer).notNull().defaults(to: 0)
                t.column("chaptersCompleted", .integer).notNull().defaults(to: 0)
                t.column("origin", .text).notNull().defaults(to: "live")
            }
            try db.create(index: "idx_session_day", on: "reading_session", columns: ["localDay"])

            try db.create(table: "source_config") { t in
                t.primaryKey("id", .text)
                t.column("name", .text).notNull()
                t.column("repoName", .text).notNull()
                t.column("language", .text).notNull()
                t.column("version", .text).notNull()
                t.column("runtime", .text).notNull()
                t.column("baseUrl", .text).notNull()
                t.column("isNSFW", .boolean).notNull().defaults(to: false)
                t.column("isMain", .boolean).notNull().defaults(to: false)
                t.column("isInstalled", .boolean).notNull().defaults(to: true)
                t.column("accentHex", .text).notNull().defaults(to: "#D93648")
            }
        }

        migrator.registerMigration("v2_source_scripts") { db in
            try db.alter(table: "source_config") { t in
                t.add(column: "scriptUrl", .text).notNull().defaults(to: "")
                t.add(column: "scriptBody", .text).notNull().defaults(to: "")
            }
            try db.execute(sql: "UPDATE source_config SET runtime = 'MANGADEX' WHERE id = 'src-mangadex'")
        }

        migrator.registerMigration("v3_popular_sources") { db in
            try db.alter(table: "source_config") { t in
                t.add(column: "repoUrl", .text).notNull().defaults(to: "")
            }
            try db.execute(
                sql: "DELETE FROM source_config WHERE baseUrl LIKE '%.example%' OR baseUrl LIKE '%.local%'"
            )
            let hasMain = try Bool.fetchOne(
                db,
                sql: "SELECT EXISTS(SELECT 1 FROM source_config WHERE isInstalled = 1 AND isMain = 1)"
            ) ?? false

            for var src in BuiltInSources.all {
                if hasMain && src.id == "src-mangadex" {
                    src.isMain = false
                }
                if let row = try Row.fetchOne(
                    db,
                    sql: "SELECT isMain, isInstalled FROM source_config WHERE id = ?",
                    arguments: [src.id]
                ) {
                    src.isMain = row["isMain"]
                    src.isInstalled = row["isInstalled"]
                }
                try db.execute(
                    sql: """
                    INSERT INTO source_config (
                        id, name, repoName, language, version, runtime, baseUrl,
                        isNSFW, isMain, isInstalled, accentHex, scriptUrl, scriptBody, repoUrl
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    ON CONFLICT(id) DO UPDATE SET
                        name = excluded.name,
                        repoName = excluded.repoName,
                        language = excluded.language,
                        version = excluded.version,
                        runtime = excluded.runtime,
                        baseUrl = excluded.baseUrl,
                        isNSFW = excluded.isNSFW,
                        isMain = excluded.isMain,
                        isInstalled = excluded.isInstalled,
                        accentHex = excluded.accentHex,
                        scriptUrl = excluded.scriptUrl,
                        scriptBody = excluded.scriptBody,
                        repoUrl = excluded.repoUrl
                    """,
                    arguments: [
                        src.id, src.name, src.repoName, src.language, src.version,
                        src.runtime, src.baseUrl, src.isNSFW, src.isMain, src.isInstalled,
                        src.accentHex, src.scriptUrl, src.scriptBody, src.repoUrl
                    ]
                )
            }
        }

        migrator.registerMigration("v4_downloads_and_sources_v21") { db in
            try db.alter(table: "manga") { t in
                t.add(column: "lastChapterNumber", .double)
            }
            try db.alter(table: "chapter") { t in
                t.add(column: "isDownloaded", .boolean).notNull().defaults(to: false)
                t.add(column: "localFolderPath", .text)
            }
            for var src in BuiltInSources.all {
                if let row = try Row.fetchOne(
                    db,
                    sql: "SELECT isMain, isInstalled, repoUrl FROM source_config WHERE id = ?",
                    arguments: [src.id]
                ) {
                    src.isMain = row["isMain"]
                    src.isInstalled = row["isInstalled"]
                    let existingRepoUrl: String = row["repoUrl"]
                    if !existingRepoUrl.isEmpty {
                        src.repoUrl = existingRepoUrl
                    }
                    try db.execute(
                        sql: """
                        UPDATE source_config SET
                            name = ?, repoName = ?, language = ?, version = ?, runtime = ?, baseUrl = ?,
                            isNSFW = ?, isMain = ?, isInstalled = ?, accentHex = ?, scriptUrl = ?, scriptBody = ?, repoUrl = ?
                        WHERE id = ?
                        """,
                        arguments: [
                            src.name, src.repoName, src.language, src.version, src.runtime, src.baseUrl,
                            src.isNSFW, src.isMain, src.isInstalled, src.accentHex, src.scriptUrl, src.scriptBody, src.repoUrl,
                            src.id
                        ]
                    )
                }
            }
        }

        migrator.registerMigration("v5_trackers_and_migration") { db in
            try db.create(table: "tracker_link") { t in
                t.primaryKey("id", .text)
                t.column("mangaId", .text).notNull().references("manga", onDelete: .cascade)
                t.column("service", .text).notNull()
                t.column("remoteMediaId", .integer).notNull()
                t.column("remoteTitle", .text).notNull()
                t.column("lastSyncedChapter", .double).notNull().defaults(to: 0)
                t.column("updatedAt", .datetime).notNull()
            }
            try db.create(index: "idx_tracker_manga_service", on: "tracker_link", columns: ["mangaId", "service"], unique: true)
        }

        migrator.registerMigration("v6_covers_and_server_auth") { db in
            try db.alter(table: "manga") { t in
                t.add(column: "customCoverPath", .text)
            }
            try db.alter(table: "source_config") { t in
                t.add(column: "authUsername", .text).notNull().defaults(to: "")
                t.add(column: "authSecret", .text).notNull().defaults(to: "")
            }
        }

        migrator.registerMigration("v7_japanese_raw_source") { db in
            for src in BuiltInSources.all {
                let exists = try Row.fetchOne(db, sql: "SELECT id FROM source_config WHERE id = ?", arguments: [src.id]) != nil
                if exists {
                    try db.execute(
                        sql: """
                        UPDATE source_config SET
                            name = ?, repoName = ?, language = ?, version = ?, runtime = ?,
                            baseUrl = ?, accentHex = ?, scriptBody = ?
                        WHERE id = ?
                        """,
                        arguments: [
                            src.name, src.repoName, src.language, src.version, src.runtime,
                            src.baseUrl, src.accentHex, src.scriptBody, src.id
                        ]
                    )
                } else {
                    try src.save(db)
                }
            }
        }
        try migrator.migrate(dbQueue)
    }

    public func clearAllData() throws {
        try dbQueue.write { db in
            try TrackerLinkRecord.deleteAll(db)
            try ReadingSessionRecord.deleteAll(db)
            try CategoryMangaRecord.deleteAll(db)
            try ChapterRecord.deleteAll(db)
            try MangaRecord.deleteAll(db)
            try CategoryRecord.deleteAll(db)
            try SourceConfigRecord.deleteAll(db)
        }
    }

    public func clearLibraryData() throws {
        try dbQueue.write { db in
            try TrackerLinkRecord.deleteAll(db)
            try ReadingSessionRecord.deleteAll(db)
            try CategoryMangaRecord.deleteAll(db)
            try ChapterRecord.deleteAll(db)
            try MangaRecord.deleteAll(db)
            try CategoryRecord.deleteAll(db)
        }
    }

    public func clearReadingHistory() throws {
        try dbQueue.write { db in
            try ReadingSessionRecord.deleteAll(db)
            try db.execute(sql: "UPDATE manga SET totalMinutesRead = 0")
        }
    }

    public func seedDemoDataIfEmpty() throws {
        try dbQueue.write { db in
            let existingCount = try MangaRecord.fetchCount(db)
            if existingCount > 0 { return }

            let now = Date()
            let cal = Calendar.current

            let categories: [CategoryRecord] = [
                CategoryRecord(id: "cat-reading", name: "Reading", sortOrder: 0, isDefault: true),
                CategoryRecord(id: "cat-completed", name: "Completed", sortOrder: 1),
                CategoryRecord(id: "cat-webtoons", name: "Webtoons", sortOrder: 2),
                CategoryRecord(id: "cat-cozy", name: "Cozy", sortOrder: 3),
                CategoryRecord(id: "cat-ongoing", name: "Ongoing", sortOrder: 4)
            ]
            for cat in categories { try cat.save(db) }

            for src in BuiltInSources.all { try src.save(db) }

            let manga: [MangaRecord] = [
                MangaRecord(
                    id: "ashen-crown",
                    sourceId: "src-mangadex",
                    sourceName: "MangaDex",
                    url: "/title/ashen-crown",
                    siteUrl: "https://mangadex.org/title/ashen-crown",
                    title: "Ashen Crown",
                    author: "K. Morikawa",
                    synopsis: "An exiled royal guard carries the shattered silver crown across ash-choked provinces to bind the last cinder shrines before winter falls over the capital.",
                    genresCSV: "Dark Fantasy, Action",
                    themesCSV: "Post-Apocalyptic, Knights",
                    status: "Ongoing",
                    coverAssetKey: "ashen-crown",
                    isNSFW: false,
                    inLibrary: true,
                    dateAdded: cal.date(byAdding: .day, value: -14, to: now) ?? now,
                    lastReadAt: cal.date(byAdding: .hour, value: -2, to: now),
                    preferredScanlator: "Auto",
                    totalChapters: 54,
                    readChapters: 47,
                    currentChapterNumber: 48,
                    currentPage: 16,
                    totalPages: 24,
                    totalMinutesRead: 1884
                ),
                MangaRecord(
                    id: "tidebound",
                    sourceId: "src-harbor",
                    sourceName: "HarborScans",
                    url: "/series/tidebound",
                    siteUrl: "https://harborscans.example/series/tidebound",
                    title: "Tidebound",
                    author: "Seo Ha-rin",
                    synopsis: "Every storm tide brings wreckage from vessels that have not yet sailed. A lighthouse keeper's daughter maps warnings hidden in the fog.",
                    genresCSV: "Mystery, Drama",
                    themesCSV: "Maritime",
                    status: "Ongoing",
                    coverAssetKey: "tidebound",
                    isNSFW: false,
                    inLibrary: true,
                    dateAdded: cal.date(byAdding: .day, value: -10, to: now) ?? now,
                    lastReadAt: cal.date(byAdding: .day, value: -1, to: now),
                    preferredScanlator: "Auto",
                    readingModeOverride: ReadingMode.webtoon.rawValue,
                    totalChapters: 85,
                    readChapters: 81,
                    currentChapterNumber: 82,
                    currentPage: 19,
                    totalPages: 34,
                    totalMinutesRead: 1608
                ),
                MangaRecord(
                    id: "neon-ronin",
                    sourceId: "src-mangadex",
                    sourceName: "MangaDex",
                    url: "/title/neon-ronin",
                    siteUrl: "https://mangadex.org/title/neon-ronin",
                    title: "Neon Ronin",
                    author: "R. Takahashi",
                    synopsis: "In rain-flooded Ward 9, a courier with an illegal high-frequency blade hunts the syndicate that erased his clan's neural ledger.",
                    genresCSV: "Cyberpunk, Action",
                    themesCSV: "Noir",
                    status: "Ongoing",
                    coverAssetKey: "neon-ronin",
                    isNSFW: true,
                    inLibrary: true,
                    dateAdded: cal.date(byAdding: .day, value: -9, to: now) ?? now,
                    lastReadAt: cal.date(byAdding: .day, value: -2, to: now),
                    preferredScanlator: "Auto",
                    totalChapters: 36,
                    readChapters: 30,
                    currentChapterNumber: 31,
                    currentPage: 8,
                    totalPages: 24,
                    totalMinutesRead: 852
                ),
                MangaRecord(
                    id: "moonlit-cafe",
                    sourceId: "src-komga",
                    sourceName: "Komga Home NAS",
                    url: "/series/moonlit-cafe",
                    siteUrl: "https://komga.local/series/moonlit-cafe",
                    title: "Moonlit Café",
                    author: "N. Hoshino",
                    synopsis: "A quiet midnight bakery tucked beside a rural train crossing serves warm toast to late-shift commuters and lingering ghosts.",
                    genresCSV: "Slice of Life",
                    themesCSV: "Cozy",
                    status: "Ongoing",
                    coverAssetKey: "moonlit-cafe",
                    isNSFW: false,
                    inLibrary: true,
                    dateAdded: cal.date(byAdding: .day, value: -20, to: now) ?? now,
                    lastReadAt: cal.date(byAdding: .day, value: -3, to: now),
                    preferredScanlator: "Official",
                    totalChapters: 29,
                    readChapters: 29,
                    currentChapterNumber: 29,
                    currentPage: 20,
                    totalPages: 20,
                    totalMinutesRead: 690
                ),
                MangaRecord(
                    id: "spring-letter",
                    sourceId: "src-bloom",
                    sourceName: "BloomPress",
                    url: "/series/spring-letter",
                    siteUrl: "https://bloompress.example/series/spring-letter",
                    title: "Spring Letter",
                    author: "Aoiazawa",
                    synopsis: "Two quiet classmates trade unsigned margin sketches inside a borrowed library anthology across their final spring term.",
                    genresCSV: "Slice of Life, Romance",
                    themesCSV: "Cozy",
                    status: "Completed",
                    coverAssetKey: "spring-letter",
                    isNSFW: false,
                    inLibrary: true,
                    dateAdded: cal.date(byAdding: .day, value: -40, to: now) ?? now,
                    lastReadAt: cal.date(byAdding: .day, value: -34, to: now),
                    preferredScanlator: "BloomPress",
                    totalChapters: 64,
                    readChapters: 64,
                    currentChapterNumber: 64,
                    currentPage: 26,
                    totalPages: 26,
                    totalMinutesRead: 1170
                ),
                MangaRecord(
                    id: "skyforge",
                    sourceId: "src-mangadex",
                    sourceName: "MangaDex",
                    url: "/title/skyforge",
                    siteUrl: "https://mangadex.org/title/skyforge",
                    title: "Skyforge",
                    author: "M. Vance",
                    synopsis: "Airship smiths race across floating archipelagos to rekindle sunken sky-forges before the cloud sea freezes.",
                    genresCSV: "Adventure, Action",
                    themesCSV: "Knights",
                    status: "Ongoing",
                    coverAssetKey: "skyforge",
                    isNSFW: false,
                    inLibrary: false,
                    dateAdded: cal.date(byAdding: .day, value: -1, to: now) ?? now,
                    lastReadAt: nil,
                    preferredScanlator: "Auto",
                    totalChapters: 118,
                    readChapters: 0,
                    currentChapterNumber: 1,
                    currentPage: 1,
                    totalPages: 22,
                    totalMinutesRead: 0
                )
            ]

            for item in manga {
                try item.insert(db)
                for offset in 0..<min(12, item.totalChapters) {
                    let chNum = Double(item.totalChapters - offset)
                    let scanlators = ["CinderScans", "AshTranslators", "ShadowMTL"]
                    let scan = offset % 3 == 0 ? scanlators[0] : (offset % 2 == 0 ? scanlators[1] : scanlators[0])
                    let ch = ChapterRecord(
                        id: "\(item.id)-ch-\(Int(chNum))",
                        mangaId: item.id,
                        url: "\(item.url)/chapter-\(Int(chNum))",
                        name: "Chapter \(Int(chNum))",
                        chapterNumber: chNum,
                        scanlator: scan,
                        uploadedAt: cal.date(byAdding: .day, value: -(offset * 3), to: now) ?? now,
                        sourceOrder: offset,
                        isRead: Int(chNum) <= item.readChapters,
                        isBookmarked: item.id == "ashen-crown" && Int(chNum) == 48,
                        lastPageRead: Int(chNum) == Int(item.currentChapterNumber) ? item.currentPage : 1,
                        lastReadAt: Int(chNum) == Int(item.currentChapterNumber) ? item.lastReadAt : nil,
                        pageCount: item.totalPages
                    )
                    try ch.insert(db)
                }
            }

            let links: [(String, String)] = [
                ("cat-reading", "ashen-crown"),
                ("cat-ongoing", "ashen-crown"),
                ("cat-reading", "tidebound"),
                ("cat-webtoons", "tidebound"),
                ("cat-reading", "neon-ronin"),
                ("cat-ongoing", "neon-ronin"),
                ("cat-reading", "moonlit-cafe"),
                ("cat-cozy", "moonlit-cafe"),
                ("cat-completed", "spring-letter"),
                ("cat-cozy", "spring-letter")
            ]
            for (cId, mId) in links {
                try CategoryMangaRecord(categoryId: cId, mangaId: mId).insert(db)
            }

            let fmt = DateFormatter()
            fmt.dateFormat = "yyyy-MM-dd"
            fmt.locale = Locale(identifier: "en_US_POSIX")
            for dayOffset in 0..<14 {
                guard let day = cal.date(byAdding: .day, value: -dayOffset, to: now) else { continue }
                let targetId = dayOffset % 3 == 0 ? "ashen-crown" : (dayOffset % 2 == 0 ? "tidebound" : "moonlit-cafe")
                let sess = ReadingSessionRecord(
                    id: "seed-sess-\(dayOffset)",
                    mangaId: targetId,
                    localDay: fmt.string(from: day),
                    activeSeconds: 900 + (dayOffset % 4) * 420,
                    pagesRead: 18 + (dayOffset % 5) * 6,
                    chaptersCompleted: 1 + (dayOffset % 2),
                    origin: "live"
                )
                try sess.insert(db)
            }
        }
    }

    public func fetchAllManga() throws -> [MangaRecord] {
        try dbQueue.read { db in
            try MangaRecord.order(Column("lastReadAt").desc, Column("dateAdded").desc).fetchAll(db)
        }
    }

    public func fetchLibrary() throws -> [MangaRecord] {
        try dbQueue.read { db in
            try MangaRecord
                .filter(Column("inLibrary") == true)
                .order(Column("lastReadAt").desc, Column("dateAdded").desc)
                .fetchAll(db)
        }
    }

    public func fetchChapters(mangaId: String) throws -> [ChapterRecord] {
        try dbQueue.read { db in
            try ChapterRecord
                .filter(Column("mangaId") == mangaId)
                .order(Column("chapterNumber").desc)
                .fetchAll(db)
        }
    }

    public func fetchCategories() throws -> [CategoryRecord] {
        try dbQueue.read { db in
            try CategoryRecord.order(Column("sortOrder").asc, Column("name").asc).fetchAll(db)
        }
    }

    public func fetchCategoryLinks() throws -> [CategoryMangaRecord] {
        try dbQueue.read { db in
            try CategoryMangaRecord.fetchAll(db)
        }
    }

    @discardableResult
    public func createCategory(name: String) throws -> CategoryRecord {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return try dbQueue.write { db in
            let maxOrder = try Int.fetchOne(db, sql: "SELECT COALESCE(MAX(sortOrder), -1) FROM category") ?? -1
            let rec = CategoryRecord(name: trimmed, sortOrder: maxOrder + 1)
            try rec.insert(db)
            return rec
        }
    }

    public func deleteCategory(id: String) throws {
        try dbQueue.write { db in
            _ = try CategoryRecord.deleteOne(db, key: id)
        }
    }

    public func setMangaInLibrary(id: String, inLibrary: Bool) throws {
        try dbQueue.write { db in
            if var item = try MangaRecord.fetchOne(db, key: id) {
                item.inLibrary = inLibrary
                try item.update(db)
            }
        }
    }

    public func setMangaCategories(mangaId: String, categoryIds: [String]) throws {
        try dbQueue.write { db in
            try db.execute(sql: "DELETE FROM category_manga WHERE mangaId = ?", arguments: [mangaId])
            for catId in Set(categoryIds) {
                try CategoryMangaRecord(categoryId: catId, mangaId: mangaId).save(db)
            }
        }
    }

    public func updatePreferredScanlator(mangaId: String, scanlator: String) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "UPDATE manga SET preferredScanlator = ? WHERE id = ?",
                arguments: [scanlator, mangaId]
            )
        }
    }

    public func updateCustomCover(mangaId: String, customCoverPath: String?) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "UPDATE manga SET customCoverPath = ? WHERE id = ?",
                arguments: [customCoverPath, mangaId]
            )
        }
    }

    public func upsertManga(_ manga: MangaRecord, chapters: [ChapterRecord] = [], categoryIds: [String] = []) throws {
        try dbQueue.write { db in
            var copy = manga
            if copy.customCoverPath == nil, let existing = try MangaRecord.fetchOne(db, key: manga.id) {
                copy.customCoverPath = existing.customCoverPath
            }
            try copy.save(db)
            for ch in chapters {
                try ch.save(db)
            }
            if !categoryIds.isEmpty {
                let validCategories = Set(try String.fetchAll(db, sql: "SELECT id FROM category"))
                for catId in categoryIds where validCategories.contains(catId) {
                    try CategoryMangaRecord(categoryId: catId, mangaId: manga.id).save(db)
                }
            }
        }
    }

    public func updateProgress(mangaId: String, chapterNumber: Double, page: Int, totalPages: Int, bookmarked: Bool? = nil) throws {
        let now = Date()
        try dbQueue.write { db in
            if var manga = try MangaRecord.fetchOne(db, key: mangaId) {
                manga.currentChapterNumber = chapterNumber
                manga.currentPage = max(1, page)
                manga.totalPages = max(1, totalPages)
                manga.lastReadAt = now
                if page >= totalPages {
                    manga.readChapters = max(manga.readChapters, Int(chapterNumber))
                }
                try manga.update(db)
            }
            if var ch = try ChapterRecord
                .filter(Column("mangaId") == mangaId && Column("chapterNumber") == chapterNumber)
                .fetchOne(db)
            {
                ch.lastPageRead = max(1, page)
                ch.lastReadAt = now
                if page >= totalPages {
                    ch.isRead = true
                }
                if let bookmarked {
                    ch.isBookmarked = bookmarked
                }
                try ch.update(db)
            }
        }
    }

    public func recordReadingSession(mangaId: String, activeSeconds: Int, pagesRead: Int = 1, chaptersCompleted: Int = 0) throws {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        let today = fmt.string(from: Date())

        try dbQueue.write { db in
            if var existing = try ReadingSessionRecord
                .filter(Column("mangaId") == mangaId && Column("localDay") == today && Column("origin") == "live")
                .fetchOne(db)
            {
                existing.activeSeconds += activeSeconds
                existing.pagesRead += pagesRead
                existing.chaptersCompleted += chaptersCompleted
                try existing.update(db)
            } else {
                let rec = ReadingSessionRecord(
                    mangaId: mangaId,
                    localDay: today,
                    activeSeconds: activeSeconds,
                    pagesRead: pagesRead,
                    chaptersCompleted: chaptersCompleted,
                    origin: "live"
                )
                try rec.insert(db)
            }

            if var manga = try MangaRecord.fetchOne(db, key: mangaId) {
                manga.totalMinutesRead += Double(activeSeconds) / 60.0
                try manga.update(db)
            }
        }
    }

    public func fetchSessions() throws -> [ReadingSessionRecord] {
        try dbQueue.read { db in
            try ReadingSessionRecord.order(Column("localDay").desc).fetchAll(db)
        }
    }

    public func fetchSources() throws -> [SourceConfigRecord] {
        try dbQueue.read { db in
            try SourceConfigRecord.order(Column("isMain").desc, Column("name").asc).fetchAll(db)
        }
    }

    public func pinMainSource(id: String) throws {
        try dbQueue.write { db in
            try db.execute(sql: "UPDATE source_config SET isMain = 0")
            try db.execute(sql: "UPDATE source_config SET isMain = 1, isInstalled = 1 WHERE id = ?", arguments: [id])
        }
    }

    public func addSource(
        name: String,
        repoURL: String,
        runtime: String = "GenesisJS",
        language: String = "EN",
        isNSFW: Bool = false,
        repoUrl: String = "",
        scriptUrl: String = "",
        scriptBody: String = "",
        authUsername: String = "",
        authSecret: String = ""
    ) throws -> SourceConfigRecord {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = repoURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let id = "src-custom-\(UUID().uuidString.prefix(8).lowercased())"
        let hostLabel = URL(string: trimmedURL)?.host ?? trimmedURL
        let rec = SourceConfigRecord(
            id: id,
            name: trimmedName.isEmpty ? hostLabel : trimmedName,
            repoName: hostLabel.isEmpty ? "Custom Repo" : hostLabel,
            language: language,
            version: "1.0.0",
            runtime: runtime,
            baseUrl: trimmedURL,
            isNSFW: isNSFW,
            isMain: false,
            isInstalled: true,
            accentHex: "#FF3B5C",
            repoUrl: repoUrl,
            scriptUrl: scriptUrl,
            scriptBody: scriptBody,
            authUsername: authUsername.trimmingCharacters(in: .whitespacesAndNewlines),
            authSecret: authSecret.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        try dbQueue.write { db in
            try rec.save(db)
        }
        return rec
    }

    public func upsertSource(_ source: SourceConfigRecord) throws {
        try dbQueue.write { db in
            try source.save(db)
        }
    }

    public func updateSourceInPlace(
        id: String,
        version: String? = nil,
        scriptBody: String? = nil,
        scriptUrl: String? = nil,
        baseUrl: String? = nil,
        name: String? = nil,
        isNSFW: Bool? = nil
    ) throws {
        try dbQueue.write { db in
            if var src = try SourceConfigRecord.fetchOne(db, key: id) {
                if let version { src.version = version }
                if let scriptBody { src.scriptBody = scriptBody }
                if let scriptUrl { src.scriptUrl = scriptUrl }
                if let baseUrl { src.baseUrl = baseUrl }
                if let name, !name.isEmpty { src.name = name }
                if let isNSFW { src.isNSFW = isNSFW }
                try src.update(db)
            }
        }
    }

    public func mergeRemoteChapters(mangaId: String, remoteChapters: [RemoteChapterSummary]) throws {
        try dbQueue.write { db in
            let existing = try ChapterRecord.filter(Column("mangaId") == mangaId).fetchAll(db)
            let byNumber = Dictionary(grouping: existing, by: { $0.chapterNumber }).compactMapValues(\.first)
            let byId = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })

            for (idx, remote) in remoteChapters.enumerated() {
                let prev = byId[remote.id] ?? byNumber[remote.chapterNumber]
                let record = ChapterRecord(
                    id: prev?.id ?? remote.id,
                    mangaId: mangaId,
                    url: remote.url,
                    name: remote.name,
                    chapterNumber: remote.chapterNumber,
                    scanlator: remote.scanlator,
                    uploadedAt: remote.uploadedAt,
                    sourceOrder: idx,
                    isRead: prev?.isRead ?? false,
                    isBookmarked: prev?.isBookmarked ?? false,
                    lastPageRead: prev?.lastPageRead ?? 1,
                    lastReadAt: prev?.lastReadAt,
                    pageCount: max(1, remote.pageCount),
                    isDownloaded: prev?.isDownloaded ?? false,
                    localFolderPath: prev?.localFolderPath
                )
                try record.save(db)
            }

            if var manga = try MangaRecord.fetchOne(db, key: mangaId) {
                let count = try ChapterRecord.filter(Column("mangaId") == mangaId).fetchCount(db)
                manga.totalChapters = max(manga.totalChapters, count)
                try manga.update(db)
            }
        }
    }

    public func markChapterDownloaded(chapterId: String, localFolderPath: String?, pageCount: Int? = nil) throws {
        try dbQueue.write { db in
            if var ch = try ChapterRecord.fetchOne(db, key: chapterId) {
                ch.isDownloaded = localFolderPath != nil
                ch.localFolderPath = localFolderPath
                if let pageCount, pageCount > 0 {
                    ch.pageCount = pageCount
                }
                try ch.update(db)
            }
        }
    }

    public func setChaptersRead(mangaId: String, chapterIds: [String], isRead: Bool) throws {
        guard !chapterIds.isEmpty else { return }
        let now = Date()
        try dbQueue.write { db in
            let targets = try ChapterRecord
                .filter(Column("mangaId") == mangaId && chapterIds.contains(Column("id")))
                .fetchAll(db)
            for var ch in targets {
                ch.isRead = isRead
                ch.lastReadAt = isRead ? now : nil
                ch.lastPageRead = isRead ? max(1, ch.pageCount) : 1
                try ch.update(db)
            }
            let readCount = try ChapterRecord
                .filter(Column("mangaId") == mangaId && Column("isRead") == true)
                .fetchCount(db)
            if var manga = try MangaRecord.fetchOne(db, key: mangaId) {
                manga.readChapters = readCount
                if isRead {
                    manga.lastReadAt = now
                }
                try manga.update(db)
            }
        }
    }

    public func upsertTrackerLink(_ link: TrackerLinkRecord) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "DELETE FROM tracker_link WHERE mangaId = ? AND service = ?",
                arguments: [link.mangaId, link.service]
            )
            try link.save(db)
        }
    }

    public func fetchTrackerLinks(mangaId: String) throws -> [TrackerLinkRecord] {
        try dbQueue.read { db in
            try TrackerLinkRecord
                .filter(Column("mangaId") == mangaId)
                .order(Column("service").asc)
                .fetchAll(db)
        }
    }

    public func deleteTrackerLink(mangaId: String, service: String) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "DELETE FROM tracker_link WHERE mangaId = ? AND service = ?",
                arguments: [mangaId, service]
            )
        }
    }

    @discardableResult
    public func migrateManga(from sourceMangaId: String, to targetManga: MangaRecord, removeSource: Bool = true) throws -> MangaRecord {
        try dbQueue.write { db in
            guard var source = try MangaRecord.fetchOne(db, key: sourceMangaId) else {
                var fresh = targetManga
                fresh.inLibrary = true
                try fresh.save(db)
                return fresh
            }

            var merged = targetManga
            merged.inLibrary = true
            merged.readChapters = max(targetManga.readChapters, source.readChapters)
            merged.currentChapterNumber = max(targetManga.currentChapterNumber, source.currentChapterNumber)
            merged.currentPage = source.currentPage
            merged.totalMinutesRead = max(targetManga.totalMinutesRead, source.totalMinutesRead)
            merged.preferredScanlator = source.preferredScanlator
            merged.readingModeOverride = source.readingModeOverride
            merged.lastReadAt = source.lastReadAt ?? targetManga.lastReadAt
            merged.totalChapters = max(targetManga.totalChapters, source.readChapters)
            if merged.customCoverPath == nil {
                merged.customCoverPath = source.customCoverPath
            }
            try merged.save(db)

            let catIds = try CategoryMangaRecord
                .filter(Column("mangaId") == sourceMangaId)
                .fetchAll(db)
                .map(\.categoryId)
            for catId in Set(catIds) {
                try CategoryMangaRecord(categoryId: catId, mangaId: merged.id).save(db)
            }

            let trackerLinks = try TrackerLinkRecord
                .filter(Column("mangaId") == sourceMangaId)
                .fetchAll(db)
            for link in trackerLinks {
                let moved = TrackerLinkRecord(
                    id: "\(merged.id)::\(link.service)",
                    mangaId: merged.id,
                    service: link.service,
                    remoteMediaId: link.remoteMediaId,
                    remoteTitle: link.remoteTitle,
                    lastSyncedChapter: max(link.lastSyncedChapter, merged.currentChapterNumber),
                    updatedAt: Date()
                )
                try db.execute(
                    sql: "DELETE FROM tracker_link WHERE mangaId = ? AND service = ?",
                    arguments: [merged.id, link.service]
                )
                try moved.save(db)
            }

            let targetChapters = try ChapterRecord
                .filter(Column("mangaId") == merged.id && Column("chapterNumber") <= merged.currentChapterNumber)
                .fetchAll(db)
            for var ch in targetChapters where !ch.isRead {
                ch.isRead = true
                ch.lastReadAt = merged.lastReadAt ?? Date()
                try ch.update(db)
            }

            if removeSource && source.id != merged.id {
                source.inLibrary = false
                try source.update(db)
                try db.execute(sql: "DELETE FROM category_manga WHERE mangaId = ?", arguments: [sourceMangaId])
            }
            return merged
        }
    }

    public func setSourceInstalled(id: String, installed: Bool) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "UPDATE source_config SET isInstalled = ?, isMain = CASE WHEN ? = 0 THEN 0 ELSE isMain END WHERE id = ?",
                arguments: [installed, installed, id]
            )
            // Ensure an installed source stays pinned as Main if the previous Main was removed
            if !installed {
                let hasMain = try Bool.fetchOne(
                    db,
                    sql: "SELECT EXISTS(SELECT 1 FROM source_config WHERE isInstalled = 1 AND isMain = 1)"
                ) ?? false
                if !hasMain, let nextId = try String.fetchOne(
                    db,
                    sql: "SELECT id FROM source_config WHERE isInstalled = 1 ORDER BY name ASC LIMIT 1"
                ) {
                    try db.execute(sql: "UPDATE source_config SET isMain = 1 WHERE id = ?", arguments: [nextId])
                }
            }
        }
    }
}
