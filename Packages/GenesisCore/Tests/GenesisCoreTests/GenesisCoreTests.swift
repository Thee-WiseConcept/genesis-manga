import Foundation
import GRDB
import JavaScriptCore
import Testing
import ZIPFoundation
@testable import GenesisCore

@Suite("GenesisCore Phase 0 Tests")
struct GenesisCoreTests {
    @Test("GRDB schema migration, demo seeding, categories, and progress update")
    func testDatabaseLifecycle() throws {
        let db = try DatabaseManager.inMemory()
        try db.seedDemoDataIfEmpty()

        let library = try db.fetchLibrary()
        #expect(library.count == 5)

        let created = try db.createCategory(name: "Seinen")
        let categories = try db.fetchCategories()
        #expect(categories.contains(where: { $0.id == created.id && $0.name == "Seinen" }))

        try db.updateProgress(mangaId: "ashen-crown", chapterNumber: 48, page: 20, totalPages: 24, bookmarked: true)
        let updated = try db.fetchLibrary().first(where: { $0.id == "ashen-crown" })
        #expect(updated?.currentPage == 20)

        try db.deleteCategory(id: created.id)
        let remaining = try db.fetchCategories()
        #expect(!remaining.contains(where: { $0.id == created.id }))
    }

    @Test("Tachiyomi 64-bit source ID hash is deterministic and non-negative")
    func testTachiyomiHash() {
        let id1 = TachiyomiSourceHash.computeID(name: "MangaDex", language: "en", versionId: 1)
        let id2 = TachiyomiSourceHash.computeID(name: "mangadex", language: "EN", versionId: 1)
        #expect(id1 == id2)
        #expect(id1 >= 0)
    }

    @Test("Tachimanga .tmb nested ZIP + SQLite import")
    func testTachimangaImport() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("test-tmb-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        // 1. Build synthetic tachimanga.db
        let tmbDBURL = tmp.appendingPathComponent("tachimanga.db")
        let extDB = try DatabaseQueue(path: tmbDBURL.path)
        try extDB.write { db in
            try db.execute(sql: """
                CREATE TABLE Source (id BIGINT NOT NULL, name VARCHAR(128) NOT NULL, lang VARCHAR(32) NOT NULL, is_nsfw BOOLEAN DEFAULT 0 NOT NULL);
                CREATE TABLE Category (id INTEGER PRIMARY KEY AUTOINCREMENT, name VARCHAR(64) NOT NULL, "order" INT DEFAULT 0 NOT NULL);
                CREATE TABLE Manga (id INTEGER PRIMARY KEY AUTOINCREMENT, url VARCHAR(2048) NOT NULL, title VARCHAR(512) NOT NULL, author VARCHAR(512), artist VARCHAR(512), description TEXT, genre TEXT, status INT DEFAULT 0 NOT NULL, thumbnail_url VARCHAR(2048), in_library BOOLEAN DEFAULT 0 NOT NULL, in_library_at BIGINT DEFAULT 0 NOT NULL, source BIGINT NOT NULL, real_url VARCHAR(2048));
                CREATE TABLE CategoryManga (id INTEGER PRIMARY KEY AUTOINCREMENT, category INT NOT NULL, manga INT NOT NULL);
                CREATE TABLE Chapter (id INTEGER PRIMARY KEY AUTOINCREMENT, url VARCHAR(2048) NOT NULL, name VARCHAR(512) NOT NULL, date_upload BIGINT DEFAULT 0 NOT NULL, chapter_number SINGLE DEFAULT -1.0 NOT NULL, scanlator VARCHAR(128), read BOOLEAN DEFAULT 0 NOT NULL, bookmark BOOLEAN DEFAULT 0 NOT NULL, last_page_read INT DEFAULT 0 NOT NULL, last_read_at BIGINT DEFAULT 0 NOT NULL, source_order INT NOT NULL, page_count INT DEFAULT 24 NOT NULL, manga INT NOT NULL);
                CREATE TABLE History (id INTEGER PRIMARY KEY AUTOINCREMENT, is_delete BOOLEAN DEFAULT 0 NOT NULL, manga_id INTEGER NOT NULL, read_duration INT DEFAULT 0 NOT NULL);
                CREATE TABLE Stats (id INTEGER PRIMARY KEY AUTOINCREMENT, is_delete BOOLEAN DEFAULT 0 NOT NULL, day INTEGER NOT NULL, manga_id INTEGER NOT NULL, read_duration INT NOT NULL);
            """)
            try db.execute(sql: "INSERT INTO Source (id, name, lang, is_nsfw) VALUES (101, 'DemoDex', 'en', 0)")
            try db.execute(sql: "INSERT INTO Category (id, name, \"order\") VALUES (1, 'Favorites', 0)")
            try db.execute(sql: "INSERT INTO Manga (id, url, title, author, genre, status, in_library, in_library_at, source, real_url) VALUES (10, '/manga/star-blade', 'Star Blade', 'K. Sato', 'Action, Fantasy', 1, 1, 1796800000, 101, 'https://example.org/star-blade')")
            try db.execute(sql: "INSERT INTO CategoryManga (category, manga) VALUES (1, 10)")
            try db.execute(sql: "INSERT INTO Chapter (url, name, chapter_number, scanlator, read, bookmark, last_page_read, last_read_at, source_order, page_count, manga) VALUES ('/ch/1', 'Ch. 1', 1.0, 'CinderScans', 1, 0, 23, 1796810000, 0, 24, 10)")
            try db.execute(sql: "INSERT INTO Chapter (url, name, chapter_number, scanlator, read, bookmark, last_page_read, last_read_at, source_order, page_count, manga) VALUES ('/ch/2', 'Ch. 2', 2.0, 'CinderScans', 0, 1, 11, 1796820000, 1, 24, 10)")
            try db.execute(sql: "INSERT INTO History (is_delete, manga_id, read_duration) VALUES (0, 10, 1800)")
            try db.execute(sql: "INSERT INTO Stats (is_delete, day, manga_id, read_duration) VALUES (0, 20261209, 10, 1200)")
        }

        // 2. Pack contents.zip -> sample.tmb
        let contentsZipURL = tmp.appendingPathComponent("contents.zip")
        do {
            let inner = try Archive(url: contentsZipURL, accessMode: .create)
            try inner.addEntry(with: "tachimanga.db", relativeTo: tmp)
        }
        let tmbURL = tmp.appendingPathComponent("sample.tmb")
        do {
            let outer = try Archive(url: tmbURL, accessMode: .create)
            try outer.addEntry(with: "contents.zip", relativeTo: tmp)
        }

        let importer = BackupImportService()
        let bundle = try importer.parse(url: tmbURL)
        #expect(bundle.format == .tachimanga)
        #expect(bundle.entries.count == 1)
        #expect(bundle.entries[0].manga.title == "Star Blade")
        #expect(bundle.entries[0].chapters.count == 2)
        #expect(bundle.sessions.count == 1)

        let targetDB = try DatabaseManager.inMemory()
        let preview = try importer.previewImport(bundle: bundle, against: targetDB)
        #expect(preview.newTitleCount == 1)
        #expect(preview.conflicts.isEmpty)

        let report = try importer.applyImport(bundle: bundle, to: targetDB)
        #expect(report.titlesAdded == 1)
        #expect(report.chaptersImported == 2)
        #expect(report.sessionsImported == 1)
    }

    @Test("Eclipse .eclipsebk ZIP + JSON import with conflict detection and Smart Merge")
    func testEclipseImportAndConflictMerge() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("test-ec-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let snapshotJSON = """
        {
          "version": 1,
          "titles": [
            {
              "id": "ec-1",
              "title": "Ashen Crown",
              "author": "K. Morikawa",
              "sourceId": "src-mangadex",
              "remoteUrl": "https://mangadex.org/title/ashen-crown",
              "genres": ["Dark Fantasy", "Action"],
              "totalChapters": 54,
              "mature": false,
              "publishStatus": "Ongoing"
            },
            {
              "id": "ec-2",
              "title": "Glass Observatory",
              "author": "M. Lin",
              "sourceId": "src-harbor",
              "genres": ["Mystery"],
              "totalChapters": 18,
              "mature": false,
              "publishStatus": "Ongoing"
            }
          ],
          "chapters": [
            { "id": "ch-g-1", "titleId": "ec-2", "number": 1, "title": "Ch. 1", "pageCount": 22 }
          ],
          "categories": [
            { "id": "c-1", "name": "Favorites" }
          ],
          "libraryEntries": [
            { "titleId": "ec-1", "categoryIds": ["c-1"] },
            { "titleId": "ec-2", "categoryIds": ["c-1"] }
          ],
          "progress": [
            { "titleId": "ec-1", "currentPage": 5, "currentChapter": 41, "completedChapters": 40, "totalReadingMinutes": 900 }
          ]
        }
        """

        let activityJSON = """
        [
          { "titleId": "ec-2", "date": "2026-12-08T19:00:00.000Z", "pagesRead": 22, "chaptersCompleted": 1, "minutesRead": 14 }
        ]
        """

        let manifestJSON = """
        { "format": "eclipse", "version": 1 }
        """

        try manifestJSON.data(using: .utf8)!.write(to: tmp.appendingPathComponent("manifest.json"))
        try snapshotJSON.data(using: .utf8)!.write(to: tmp.appendingPathComponent("snapshot.json"))
        try activityJSON.data(using: .utf8)!.write(to: tmp.appendingPathComponent("activity-archive.json"))

        let ecURL = tmp.appendingPathComponent("sample.eclipsebk")
        do {
            let archive = try Archive(url: ecURL, accessMode: .create)
            try archive.addEntry(with: "manifest.json", relativeTo: tmp)
            try archive.addEntry(with: "snapshot.json", relativeTo: tmp)
            try archive.addEntry(with: "activity-archive.json", relativeTo: tmp)
        }

        let targetDB = try DatabaseManager.inMemory()
        try targetDB.seedDemoDataIfEmpty() // Ashen Crown is locally at Ch. 48 (47 read)

        let importer = BackupImportService()
        let bundle = try importer.parse(url: ecURL)
        #expect(bundle.format == .eclipse)
        #expect(bundle.entries.count == 2)
        #expect(bundle.sessions.count == 1)

        let preview = try importer.previewImport(bundle: bundle, against: targetDB)
        #expect(preview.newTitleCount == 1) // Glass Observatory
        #expect(preview.mergedTitleCount == 1) // Ashen Crown
        #expect(preview.conflicts.count == 1) // Local Ch. 48 vs Backup Ch. 41

        let report = try importer.applyImport(bundle: bundle, strategy: .smartMerge, to: targetDB)
        #expect(report.titlesAdded == 1)
        #expect(report.titlesUpdated == 1)

        let lib = try targetDB.fetchLibrary()
        let ashen = lib.first(where: { $0.title == "Ashen Crown" })
        #expect(ashen?.readChapters == 47) // Smart Merge kept furthest local progress!
        #expect(lib.contains(where: { $0.title == "Glass Observatory" }))
    }

    @Test("Custom category assignment, chapter progress & scanlation persistence")
    func testCategoryAssignmentAndScanlatorPersistence() throws {
        let db = try DatabaseManager.inMemory()
        try db.seedDemoDataIfEmpty()

        let created = try db.createCategory(name: "Sci-Fi Favorites")
        try db.setMangaCategories(mangaId: "ashen-crown", categoryIds: [created.id, "cat-reading"])
        let links = try db.fetchCategoryLinks().filter { $0.mangaId == "ashen-crown" }
        #expect(links.count == 2)
        #expect(links.contains(where: { $0.categoryId == created.id }))

        try db.updatePreferredScanlator(mangaId: "ashen-crown", scanlator: "VanguardTL")
        try db.updateProgress(mangaId: "ashen-crown", chapterNumber: 49, page: 12, totalPages: 24, bookmarked: true)
        let updated = try db.fetchAllManga().first(where: { $0.id == "ashen-crown" })
        #expect(updated?.preferredScanlator == "VanguardTL")
        #expect(updated?.currentChapterNumber == 49)
        #expect(updated?.currentPage == 12)
    }

    @Test("Add, pin, remove & restore repository sources")
    func testAddPinRemoveRestoreSource() throws {
        let db = try DatabaseManager.inMemory()
        try db.seedDemoDataIfEmpty()

        let added = try db.addSource(
            name: "Comick Mirror",
            repoURL: "https://comick.example/index.json",
            runtime: "GenesisJS",
            language: "EN",
            isNSFW: false
        )
        try db.pinMainSource(id: added.id)
        var sources = try db.fetchSources()
        #expect(sources.first(where: { $0.id == added.id })?.isMain == true)

        try db.setSourceInstalled(id: added.id, installed: false)
        sources = try db.fetchSources()
        #expect(sources.first(where: { $0.id == added.id })?.isInstalled == false)
        #expect(sources.contains(where: { $0.isInstalled && $0.isMain }))

        try db.setSourceInstalled(id: added.id, installed: true)
        sources = try db.fetchSources()
        #expect(sources.first(where: { $0.id == added.id })?.isInstalled == true)
    }

    @Test("Dual sequential backup merge (.tmb + .eclipsebk)")
    func testDualBackupMergeTmbAndEclipse() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("test-dual-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let dbPath = tmp.appendingPathComponent("tachimanga.db")
        let tmbQueue = try DatabaseQueue(path: dbPath.path)
        try tmbQueue.write { db in
            try db.execute(sql: """
                CREATE TABLE Source (id BIGINT NOT NULL, name VARCHAR(128) NOT NULL, lang VARCHAR(32) NOT NULL, is_nsfw BOOLEAN DEFAULT 0 NOT NULL);
                CREATE TABLE Category (id INTEGER PRIMARY KEY AUTOINCREMENT, name VARCHAR(64) NOT NULL, "order" INT DEFAULT 0 NOT NULL);
                CREATE TABLE Manga (id INTEGER PRIMARY KEY AUTOINCREMENT, url VARCHAR(2048) NOT NULL, title VARCHAR(512) NOT NULL, author VARCHAR(512), artist VARCHAR(512), description TEXT, genre TEXT, status INT DEFAULT 0 NOT NULL, thumbnail_url VARCHAR(2048), in_library BOOLEAN DEFAULT 0 NOT NULL, in_library_at BIGINT DEFAULT 0 NOT NULL, source BIGINT NOT NULL, real_url VARCHAR(2048));
                CREATE TABLE CategoryManga (id INTEGER PRIMARY KEY AUTOINCREMENT, category INT NOT NULL, manga INT NOT NULL);
                CREATE TABLE Chapter (id INTEGER PRIMARY KEY AUTOINCREMENT, url VARCHAR(2048) NOT NULL, name VARCHAR(512) NOT NULL, date_upload BIGINT DEFAULT 0 NOT NULL, chapter_number SINGLE DEFAULT -1.0 NOT NULL, scanlator VARCHAR(128), read BOOLEAN DEFAULT 0 NOT NULL, bookmark BOOLEAN DEFAULT 0 NOT NULL, last_page_read INT DEFAULT 0 NOT NULL, last_read_at BIGINT DEFAULT 0 NOT NULL, source_order INT NOT NULL, page_count INT DEFAULT 24 NOT NULL, manga INT NOT NULL);
                CREATE TABLE History (id INTEGER PRIMARY KEY AUTOINCREMENT, is_delete BOOLEAN DEFAULT 0 NOT NULL, manga_id INTEGER NOT NULL, read_duration INT DEFAULT 0 NOT NULL);
                CREATE TABLE Stats (id INTEGER PRIMARY KEY AUTOINCREMENT, is_delete BOOLEAN DEFAULT 0 NOT NULL, day INTEGER NOT NULL, manga_id INTEGER NOT NULL, read_duration INT NOT NULL);
            """)
            try db.execute(sql: "INSERT INTO Source (id, name, lang, is_nsfw) VALUES (101, 'DemoDex', 'en', 0)")
            try db.execute(sql: "INSERT INTO Category (id, name, \"order\") VALUES (1, 'Imported', 1)")
            try db.execute(sql: "INSERT INTO Manga (id, url, title, artist, author, description, genre, status, thumbnail_url, in_library, in_library_at, source, real_url) VALUES (10, '/m/10', 'Dual Saga', 'A', 'A', 'Desc', 'Action', 1, '', 1, 1796800000, 101, 'https://example.org/dual')")
            try db.execute(sql: "INSERT INTO CategoryManga (category, manga) VALUES (1, 10)")
            try db.execute(sql: "INSERT INTO Chapter (url, name, chapter_number, scanlator, read, bookmark, last_page_read, last_read_at, source_order, page_count, manga) VALUES ('/ch/10', 'Ch. 10', 10.0, 'TachiScans', 1, 0, 20, 1796820000, 0, 20, 10)")
        }
        let innerZip = tmp.appendingPathComponent("contents.zip")
        do {
            let inner = try Archive(url: innerZip, accessMode: .create)
            try inner.addEntry(with: "tachimanga.db", relativeTo: tmp)
        }
        let tmbURL = tmp.appendingPathComponent("dual.tmb")
        do {
            let outer = try Archive(url: tmbURL, accessMode: .create)
            try outer.addEntry(with: "contents.zip", relativeTo: tmp)
        }

        let snapshotJSON = """
        {
          "version": 1,
          "titles": [
            { "id": "ec-1", "title": "Dual Saga", "author": "A", "sourceId": "src-mangadex", "remoteUrl": "https://mangadex.org/title/dual", "genres": ["Action"], "totalChapters": 20, "mature": false, "publishStatus": "Ongoing" }
          ],
          "chapters": [],
          "categories": [{ "id": "c-2", "name": "Eclipse Picks" }],
          "libraryEntries": [{ "titleId": "ec-1", "categoryIds": ["c-2"] }],
          "progress": [{ "titleId": "ec-1", "currentPage": 7, "currentChapter": 15, "completedChapters": 14, "totalReadingMinutes": 120 }]
        }
        """
        try "{\"format\":\"eclipse\",\"version\":1}".data(using: .utf8)!.write(to: tmp.appendingPathComponent("manifest.json"))
        try snapshotJSON.data(using: .utf8)!.write(to: tmp.appendingPathComponent("snapshot.json"))
        try "[]".data(using: .utf8)!.write(to: tmp.appendingPathComponent("activity-archive.json"))
        let ecURL = tmp.appendingPathComponent("dual.eclipsebk")
        do {
            let ecArchive = try Archive(url: ecURL, accessMode: .create)
            try ecArchive.addEntry(with: "manifest.json", relativeTo: tmp)
            try ecArchive.addEntry(with: "snapshot.json", relativeTo: tmp)
            try ecArchive.addEntry(with: "activity-archive.json", relativeTo: tmp)
        }

        let db = try DatabaseManager.inMemory()
        let importer = BackupImportService()
        _ = try importer.applyImport(bundle: try importer.parse(url: tmbURL), strategy: .smartMerge, to: db)
        let report2 = try importer.applyImport(bundle: try importer.parse(url: ecURL), strategy: .smartMerge, to: db)
        #expect(report2.titlesUpdated == 1)

        let merged = try db.fetchLibrary().first(where: { $0.title == "Dual Saga" })
        #expect(merged?.readChapters == 14)
        #expect(merged?.currentChapterNumber == 15)
    }

    @Test("Local CBZ archive reader sorts natural page order")
    func testLocalCBZArchiveReader() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("test-cbz-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let dummyBytes = Data([0x89, 0x50, 0x4E, 0x47])
        for name in ["10.png", "2.png", "1.jpg", "notes.txt"] {
            try dummyBytes.write(to: tmp.appendingPathComponent(name))
        }
        let cbzURL = tmp.appendingPathComponent("Vol1.cbz")
        do {
            let arc = try Archive(url: cbzURL, accessMode: .create)
            for name in ["10.png", "2.png", "1.jpg", "notes.txt"] {
                try arc.addEntry(with: name, relativeTo: tmp)
            }
        }

        let reader = LocalArchiveReader()
        let entries = try reader.sortedImageEntries(in: cbzURL)
        #expect(entries == ["1.jpg", "2.png", "10.png"])
        let data = try reader.extractPageData(entryPath: "2.png", from: cbzURL)
        #expect(data == dummyBytes)
    }

    @Test("Reader transition styles and navigation modes")
    func testReaderTransitionAndNavigationModes() {
        #expect(ReaderTransitionStyle.allCases == [.pageCurl, .slide, .instant])
        #expect(ReaderNavigationMode.swipeAndTap.allowsSwipe == true)
        #expect(ReaderNavigationMode.swipeAndTap.allowsTapZones == true)
        #expect(ReaderNavigationMode.swipeOnly.allowsSwipe == true)
        #expect(ReaderNavigationMode.swipeOnly.allowsTapZones == false)
        #expect(ReaderNavigationMode.tapOnly.allowsSwipe == false)
        #expect(ReaderNavigationMode.tapOnly.allowsTapZones == true)
    }

    @Test("JavaScriptSourceProvider executes custom 5-method user script end-to-end")
    func testJavaScriptSourceRuntimeEndToEnd() async throws {
        let customJS = """
        var source = {
          name: "IronFox Scans",
          baseUrl: "https://ironfox.test",
          language: "EN",
          version: "1.0.2",
          isNSFW: false,

          getPopular: function(page) {
            var html = '<a href="/series/crimson-oath" title="Crimson &amp; Oath"><img src="https://ironfox.test/c1.jpg"></a>';
            var m = genesis.matchAll(html, '<a href="([^"]+)" title="([^"]+)"><img src="([^"]+)"');
            return m.map(function(hit) {
              return { id: hit[1], url: hit[1], title: genesis.decodeHTML(hit[2]), coverUrl: hit[3], status: "Ongoing", genres: ["Action"] };
            });
          },
          getLatest: function(page) {
            return [{ id: "/series/latest-blade", url: "/series/latest-blade", title: genesis.stripTags("<b>Latest Blade</b>"), coverUrl: "" }];
          },
          search: function(query, page) {
            return [{ id: "/series/q", url: "/series/q", title: "Found: " + query, coverUrl: "" }];
          },
          getChapters: function(mangaUrl, mangaId) {
            return [{ id: "ch-2", url: "https://ironfox.test/ch/2", name: "Ch. 2", chapterNumber: 2.0, scanlator: "IronFox" }];
          },
          getPages: function(chapterUrl, chapterId) {
            return [
              { index: 1, imageUrl: "https://ironfox.test/p1.webp", headers: { "Referer": chapterUrl } },
              { index: 2, imageUrl: "https://ironfox.test/p2.webp", headers: { "Referer": chapterUrl } }
            ];
          }
        };
        """

        let db = try DatabaseManager.inMemory()
        let engine = SourceEngine()
        let saved = try engine.installJSPlugin(name: "", baseUrl: "", scriptBody: customJS, into: db)
        #expect(saved.name == "IronFox Scans")
        #expect(saved.baseUrl == "https://ironfox.test")
        #expect(engine.canFetchLive(source: saved) == true)

        let provider = try engine.provider(for: saved)
        let popular = try await provider.fetchFeed(query: SourceSearchQuery(sort: .popular))
        #expect(popular.count == 1)
        #expect(popular[0].title == "Crimson & Oath")

        let latest = try await provider.fetchFeed(query: SourceSearchQuery(sort: .latest))
        #expect(latest[0].title == "Latest Blade")

        let searched = try await provider.fetchFeed(query: SourceSearchQuery(query: "Oath"))
        #expect(searched[0].title == "Found: Oath")

        let chapters = try await provider.fetchChapters(mangaUrl: popular[0].url, mangaId: popular[0].id)
        #expect(chapters.count == 1)
        #expect(chapters[0].chapterNumber == 2.0)

        let pages = try await provider.fetchPages(chapterUrl: chapters[0].url, chapterId: chapters[0].id)
        #expect(pages.count == 2)
        #expect(pages[0].headers["Referer"] == "https://ironfox.test/ch/2")
    }

    @Test("RepoIndexManifest decoding & mergeRemoteChapters preserves read/bookmark flags")
    func testRepoIndexManifestAndJSSourcePersistence() throws {
        let manifestJSON = """
        {
          "name": "Community Sources",
          "sources": [
            {
              "id": "src-sample-js",
              "name": "Sample JS",
              "baseUrl": "https://sample.test",
              "scriptUrl": "https://sample.test/source.js"
            }
          ]
        }
        """
        let decoded = try JSONDecoder().decode(RepoIndexManifest.self, from: manifestJSON.data(using: .utf8)!)
        #expect(decoded.name == "Community Sources")
        #expect(decoded.sources.count == 1)
        #expect(decoded.sources[0].runtime == "GenesisJS")

        let db = try DatabaseManager.inMemory()
        try db.seedDemoDataIfEmpty()

        let existingCh = ChapterRecord(
            id: "ch-preserve",
            mangaId: "ashen-crown",
            url: "/ch/48",
            name: "Ch. 48",
            chapterNumber: 48,
            scanlator: "Alpha",
            isRead: true,
            isBookmarked: true,
            lastPageRead: 19
        )
        try db.dbQueue.write { dbConn in
            try existingCh.save(dbConn)
        }

        try db.mergeRemoteChapters(
            mangaId: "ashen-crown",
            remoteChapters: [
                RemoteChapterSummary(id: "ch-preserve", url: "/ch/48", name: "Ch. 48 Updated", chapterNumber: 48, scanlator: "Alpha", pageCount: 28),
                RemoteChapterSummary(id: "ch-new-55", url: "/ch/55", name: "Ch. 55", chapterNumber: 55, scanlator: "Alpha", pageCount: 22)
            ]
        )

        let fetched = try db.fetchChapters(mangaId: "ashen-crown")
        let preserved = fetched.first(where: { $0.id == "ch-preserve" })
        #expect(preserved?.isRead == true)
        #expect(preserved?.isBookmarked == true)
        #expect(preserved?.lastPageRead == 19)
        #expect(fetched.contains(where: { $0.id == "ch-new-55" }))
    }

    @Test("Clear library data preserves sources and allows subsequent CBZ/manga inserts")
    func testClearLibraryPreservesSourcesAndFK() throws {
        let db = try DatabaseManager.inMemory()
        try db.seedDemoDataIfEmpty()
        #expect(try !db.fetchLibrary().isEmpty)
        let sourceCountBefore = try db.fetchSources().count

        try db.clearLibraryData()
        #expect(try db.fetchAllManga().isEmpty)
        #expect(try db.fetchLibrary().isEmpty)
        #expect(try db.fetchCategories().isEmpty)
        #expect(try db.fetchSessions().isEmpty)
        #expect(try db.fetchSources().count == sourceCountBefore)

        // Should not throw FK error even though "cat-reading" was cleared
        let cbz = MangaRecord(
            id: "local-cbz-after-clear",
            sourceId: "local-cbz",
            sourceName: "Local Manga",
            url: "Vol1.cbz",
            title: "Post Clear CBZ"
        )
        try db.upsertManga(cbz, categoryIds: ["cat-reading"])
        #expect(try db.fetchLibrary().count == 1)
    }

    @Test("BuiltInSources catalog, v3 migration, and in-place source update")
    func testBuiltInSourcesAndInPlaceUpdate() async throws {
        let engine = SourceEngine()
        #expect(BuiltInSources.all.count == 5)
        let expectedIds = ["src-mangadex", "src-weebcentral", "src-mangapill", "src-mangakatana", "src-dynastyscans"]
        for id in expectedIds {
            let src = BuiltInSources.all.first(where: { $0.id == id })
            #expect(src != nil)
            if let src {
                #expect(engine.canFetchLive(source: src) == true)
                _ = try engine.provider(for: src)
            }
        }

        let db = try DatabaseManager.inMemory()
        try db.seedDemoDataIfEmpty()
        let seededSources = try db.fetchSources()
        #expect(seededSources.count == 5)

        // Simulate an older WeebCentral version in DB and verify checkForUpdates + applyUpdates
        try db.updateSourceInPlace(id: "src-weebcentral", version: "1.0.0", scriptBody: "// old script")
        let outdatedList = try db.fetchSources()
        let candidates = await engine.checkForUpdates(sources: outdatedList)
        let wcUpdate = candidates.first(where: { $0.sourceId == "src-weebcentral" })
        #expect(wcUpdate != nil)
        #expect(wcUpdate?.latestVersion == "2.1.0")

        let updatedCount = try engine.applyUpdates(candidates, into: db)
        #expect(updatedCount >= 1)
        let refreshed = try db.fetchSources().first(where: { $0.id == "src-weebcentral" })
        #expect(refreshed?.version == "2.1.0")
        #expect(refreshed?.scriptBody == BuiltInSources.weebCentralJS)
    }

    @Test("Cloudflare/interactive challenge detection and WebSession headers")
    func testInteractiveChallengeDetectionAndSessionHeaders() {
        let cfMitigated = SourceWebSession.isInteractiveChallenge(
            statusCode: 403,
            headers: ["cf-mitigated": "challenge"],
            bodyText: ""
        )
        let justAMoment = SourceWebSession.isInteractiveChallenge(
            statusCode: 503,
            headers: [:],
            bodyText: "<html><head><title>Just a moment...</title></head><body>Checking browser</body></html>"
        )
        let turnstile = SourceWebSession.isInteractiveChallenge(
            statusCode: 403,
            headers: [:],
            bodyText: "<script src='https://challenges.cloudflare.com/turnstile/v0/api.js'></script>"
        )
        let normalOk = SourceWebSession.isInteractiveChallenge(
            statusCode: 200,
            headers: [:],
            bodyText: "<html><body>Normal Manga Page</body></html>"
        )
        let notFound = SourceWebSession.isInteractiveChallenge(
            statusCode: 404,
            headers: [:],
            bodyText: "<html><body>Not Found</body></html>"
        )

        #expect(cfMitigated == true)
        #expect(justAMoment == true)
        #expect(turnstile == true)
        #expect(normalOk == false)
        #expect(notFound == false)

        let testURL = URL(string: "https://challenge-test.genesis.local/manga")!
        HTTPCookieStorage.shared.cookieAcceptPolicy = .always
        if let cookie = HTTPCookie(properties: [
            .domain: "challenge-test.genesis.local",
            .path: "/",
            .name: "cf_clearance",
            .value: "test_token_123"
        ]) {
            HTTPCookieStorage.shared.setCookie(cookie)
        }

        var req = URLRequest(url: testURL)
        SourceWebSession.shared.applySessionHeaders(to: &req)
        let uaHeader = req.value(forHTTPHeaderField: "User-Agent") ?? ""
        let cookieHeader = req.value(forHTTPHeaderField: "Cookie") ?? ""

        #expect(req.httpShouldHandleCookies == true)
        #expect(!uaHeader.isEmpty)
        #expect(cookieHeader.contains("cf_clearance=test_token_123"))
    }

    @Test("Reading progress status evaluator handles Reading, Caught Up, untranslated gaps, and Finished")
    func testReadingProgressStatusEvaluation() {
        let unread = MangaRecord(
            id: "s-unread",
            sourceId: "src-mangadex",
            sourceName: "MangaDex",
            url: "u",
            title: "Unread Title",
            status: "Ongoing",
            totalChapters: 10,
            readChapters: 0,
            currentChapterNumber: 1,
            currentPage: 1
        )
        #expect(ReadingProgressStatus.evaluate(manga: unread, chapters: []) == nil)

        var reading = unread
        reading.readChapters = 3
        reading.currentChapterNumber = 4
        reading.currentPage = 5
        #expect(ReadingProgressStatus.evaluate(manga: reading, chapters: []) == .reading)

        let partialChs = (1...150).map { n in
            ChapterRecord(
                id: "gap-\(n)",
                mangaId: "gap-manga",
                url: "u",
                name: "Ch. \(n)",
                chapterNumber: Double(n),
                isRead: true
            )
        }
        let completedButUntranslated = MangaRecord(
            id: "gap-manga",
            sourceId: "src-mangadex",
            sourceName: "MangaDex",
            url: "u",
            title: "Gap Series",
            status: "Completed",
            totalChapters: 150,
            readChapters: 150,
            currentChapterNumber: 150,
            currentPage: 20,
            totalPages: 20,
            lastChapterNumber: 200
        )
        #expect(ReadingProgressStatus.evaluate(manga: completedButUntranslated, chapters: partialChs) == .caughtUp)

        var completedMatched = completedButUntranslated
        completedMatched.lastChapterNumber = 150
        #expect(ReadingProgressStatus.evaluate(manga: completedMatched, chapters: partialChs) == .finished)

        var ongoingWithEndTag = partialChs
        ongoingWithEndTag[149].name = "Ch. 150 [End]"
        var ongoingManga = completedButUntranslated
        ongoingManga.status = "Ongoing"
        ongoingManga.lastChapterNumber = nil
        #expect(ReadingProgressStatus.evaluate(manga: ongoingManga, chapters: ongoingWithEndTag) == .finished)
    }

    @Test("HomeGreeting varies across times of day")
    func testHomeGreetingTimeOfDay() {
        let cal = Calendar(identifier: .gregorian)
        func makeHour(_ h: Int) -> Date {
            cal.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: h, minute: 15))!
        }
        let morning = HomeGreeting.message(for: makeHour(7), calendar: cal)
        let afternoon = HomeGreeting.message(for: makeHour(14), calendar: cal)
        let evening = HomeGreeting.message(for: makeHour(19), calendar: cal)
        let night = HomeGreeting.message(for: makeHour(23), calendar: cal)

        #expect(!morning.isEmpty)
        #expect(morning != afternoon)
        #expect(afternoon != evening)
        #expect(evening != night)
    }

    @Test("Offline download flags survive chapter sync and MangaKatana selects multi-page array")
    func testOfflineDownloadPersistenceAndMangaKatanaMultiPageParser() throws {
        let db = try DatabaseManager.inMemory()
        let manga = MangaRecord(
            id: "dl-test",
            sourceId: "src-mangakatana",
            sourceName: "MangaKatana",
            url: "https://mangakatana.com/manga/test.1"
        , title: "Download Test"
        )
        let ch = ChapterRecord(
            id: "dl-ch-1",
            mangaId: "dl-test",
            url: "https://mangakatana.com/manga/test.1/c1",
            name: "Chapter 1",
            chapterNumber: 1
        )
        try db.upsertManga(manga, chapters: [ch])
        try db.markChapterDownloaded(chapterId: "dl-ch-1", localFolderPath: "OfflineChapters/dl-test/dl-ch-1", pageCount: 3)

        // Merging remote chapters should keep isDownloaded and localFolderPath intact
        try db.mergeRemoteChapters(
            mangaId: "dl-test",
            remoteChapters: [
                RemoteChapterSummary(id: "dl-ch-1", url: ch.url, name: "Chapter 1", chapterNumber: 1, pageCount: 3)
            ]
        )
        let stored = try db.fetchChapters(mangaId: "dl-test").first
        #expect(stored?.isDownloaded == true)
        #expect(stored?.localFolderPath == "OfflineChapters/dl-test/dl-ch-1")

        // Verify OfflineDownloadManager file lookup
        let mgr = OfflineDownloadManager()
        let tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent("genesis-dl-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempRoot) }
        let rel = mgr.relativeFolderPath(mangaId: "dl-test", chapterId: "dl-ch-1")
        let folder = tempRoot.appendingPathComponent(rel, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data([1]).write(to: folder.appendingPathComponent("0002.img"))
        try Data([1]).write(to: folder.appendingPathComponent("0001.img"))
        let files = mgr.downloadedPageURLs(relativeFolderPath: rel, documentsDirectory: tempRoot)
        #expect(files.count == 2)
        #expect(files.first?.lastPathComponent == "0001.img")

        // Verify MangaKatana parser picks thzq (3 pages) over ytaw (1 coming_soon placeholder)
        let mockHTML = "var ytaw=['https://mangakatana.com/imgs/coming_soon.jpg']; var thzq=['https://img.mk/1.jpg','https://img.mk/2.jpg','https://img.mk/3.jpg'];"
        let harnessJS = """
        var genesis = {
          httpGet: function() { return \(String(reflecting: mockHTML)); },
          matchAll: function(text, pattern) {
            var re = new RegExp(pattern, 'g');
            var out = [], m;
            while ((m = re.exec(text)) !== null) {
              out.push(Array.prototype.slice.call(m));
            }
            return out;
          },
          decodeHTML: function(t) { return t; },
          stripTags: function(t) { return t; },
          encodeURIComponent: function(t) { return encodeURIComponent(t); }
        };
        """
        let provider = JavaScriptSourceProvider(
            sourceConfig: SourceConfigRecord(
                id: "src-mangakatana",
                name: "MangaKatana",
                repoName: "Test",
                language: "EN",
                version: "2.1.0",
                runtime: "GenesisJS",
                baseUrl: "https://mangakatana.com",
                scriptBody: BuiltInSources.mangaKatanaJS
            )
        )
        _ = provider
        // Execute via JavaScriptCore with mocked HTML
        let ctx = JSContext()!
        ctx.evaluateScript(harnessJS)
        ctx.evaluateScript(BuiltInSources.mangaKatanaJS)
        let pagesVal = ctx.objectForKeyedSubscript("source")?.invokeMethod("getPages", withArguments: ["https://mangakatana.com/manga/test.1/c1", "c1"])
        let arr = pagesVal?.toObject() as? [[String: Any]] ?? []
        let firstURL = arr.first?["imageUrl"] as? String
        #expect(arr.count == 3)
        #expect(firstURL == "https://img.mk/1.jpg")
    }

    @Test("Batch mark chapters read/unread updates manga readChapters count")
    func testBatchChapterReadToggleUpdatesMangaCount() throws {
        let db = try DatabaseManager.inMemory()
        let m = MangaRecord(
            id: "batch-read-manga",
            sourceId: "src-mangadex",
            sourceName: "MangaDex",
            url: "u",
            title: "Batch Test",
            totalChapters: 3,
            readChapters: 0
        )
        let chs = (1...3).map { n in
            ChapterRecord(
                id: "batch-ch-\(n)",
                mangaId: "batch-read-manga",
                url: "u-\(n)",
                name: "Chapter \(n)",
                chapterNumber: Double(n),
                isRead: false
            )
        }
        try db.upsertManga(m, chapters: chs)

        try db.setChaptersRead(mangaId: "batch-read-manga", chapterIds: ["batch-ch-1", "batch-ch-2"], isRead: true)
        let afterRead = try db.fetchAllManga().first(where: { $0.id == "batch-read-manga" })
        let readCountAfterMark = afterRead?.readChapters ?? -1
        #expect(readCountAfterMark == 2)

        try db.setChaptersRead(mangaId: "batch-read-manga", chapterIds: ["batch-ch-1"], isRead: false)
        let afterUnread = try db.fetchAllManga().first(where: { $0.id == "batch-read-manga" })
        let readCountAfterUnmark = afterUnread?.readChapters ?? -1
        #expect(readCountAfterUnmark == 1)
    }
}
