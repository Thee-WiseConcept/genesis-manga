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
        #expect(BuiltInSources.all.count == 6)
        let expectedIds = ["src-mangadex", "src-weebcentral", "src-mangapill", "src-mangakatana", "src-dynastyscans", "src-rawkuma"]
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
        #expect(seededSources.count == 6)

        // Simulate an older WeebCentral version in DB and verify checkForUpdates + applyUpdates
        try db.updateSourceInPlace(id: "src-weebcentral", version: "1.0.0", scriptBody: "// old script")
        let outdatedList = try db.fetchSources()
        let candidates = await engine.checkForUpdates(sources: outdatedList)
        let wcUpdate = candidates.first(where: { $0.sourceId == "src-weebcentral" })
        #expect(wcUpdate != nil)
        #expect(wcUpdate?.latestVersion == "2.3.0")

        let updatedCount = try engine.applyUpdates(candidates, into: db)
        #expect(updatedCount >= 1)
        let refreshed = try db.fetchSources().first(where: { $0.id == "src-weebcentral" })
        #expect(refreshed?.version == "2.3.0")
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

    @Test("Legacy v1 SQLite database migrates cleanly through v2, v3, v4, and v5")
    func testDatabaseMigrationFromLegacyV1ToLatest() throws {
        let dbPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("genesis-v1-mig-\(UUID().uuidString).sqlite")
            .path
        defer { try? FileManager.default.removeItem(atPath: dbPath) }

        // Create a real v1_initial SQLite database with pre-existing manga & v1 source row
        do {
            let legacyQueue = try DatabaseQueue(path: dbPath)
            try legacyQueue.write { db in
                try db.create(table: "grdb_migrations") { t in
                    t.column("identifier", .text).notNull().primaryKey()
                }
                try db.execute(sql: "INSERT INTO grdb_migrations (identifier) VALUES ('v1_initial')")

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
                try db.create(table: "chapter") { t in
                    t.primaryKey("id", .text)
                    t.column("mangaId", .text).notNull()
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
                try db.create(table: "category") { t in
                    t.primaryKey("id", .text)
                    t.column("name", .text).notNull()
                    t.column("sortOrder", .integer).notNull().defaults(to: 0)
                    t.column("isDefault", .boolean).notNull().defaults(to: false)
                }
                try db.create(table: "category_manga") { t in
                    t.column("categoryId", .text).notNull()
                    t.column("mangaId", .text).notNull()
                }
                try db.create(table: "reading_session") { t in
                    t.primaryKey("id", .text)
                    t.column("mangaId", .text).notNull()
                    t.column("localDay", .text).notNull()
                    t.column("activeSeconds", .integer).notNull().defaults(to: 0)
                    t.column("pagesRead", .integer).notNull().defaults(to: 0)
                    t.column("chaptersCompleted", .integer).notNull().defaults(to: 0)
                    t.column("origin", .text).notNull().defaults(to: "live")
                }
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

                try db.execute(
                    sql: "INSERT INTO manga (id, sourceId, sourceName, url, title, dateAdded, totalChapters, readChapters, currentChapterNumber) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                    arguments: ["legacy-1", "src-mangadex", "MangaDex", "/title/legacy", "Legacy Series", Date(), 12, 5, 6.0]
                )
            }
        }

        let upgraded = try DatabaseManager(path: dbPath)
        let migratedManga = try upgraded.fetchAllManga().first(where: { $0.id == "legacy-1" })
        #expect(migratedManga?.title == "Legacy Series")
        #expect(migratedManga?.readChapters == 5)
        let sources = try upgraded.fetchSources()
        let wc = sources.first(where: { $0.id == "src-weebcentral" })
        let rk = sources.first(where: { $0.id == "src-rawkuma" })
        #expect(wc?.version == "2.3.0")
        #expect(rk?.language == "JA")
    }

    @Test("Manga migration transfers progress, categories, and tracker links")
    func testMangaMigrationTransfersProgressCategoriesAndTrackers() throws {
        let db = try DatabaseManager.inMemory()
        try db.seedDemoDataIfEmpty()

        let oldManga = MangaRecord(
            id: "old-src::hero",
            sourceId: "src-mangadex",
            sourceName: "MangaDex",
            url: "old-u",
            title: "Hero",
            inLibrary: true,
            totalChapters: 30,
            readChapters: 12,
            currentChapterNumber: 12,
            currentPage: 9,
            totalMinutesRead: 95
        )
        try db.upsertManga(oldManga, categoryIds: ["cat-reading"])
        try db.upsertTrackerLink(
            TrackerLinkRecord(
                id: "old-src::hero::anilist",
                mangaId: oldManga.id,
                service: "anilist",
                remoteMediaId: 9999,
                remoteTitle: "Hero AL",
                lastSyncedChapter: 12
            )
        )

        let target = MangaRecord(
            id: "new-src::hero",
            sourceId: "src-weebcentral",
            sourceName: "WeebCentral",
            url: "new-u",
            title: "Hero",
            inLibrary: false,
            totalChapters: 32
        )
        let targetCh = ChapterRecord(
            id: "new-ch-10",
            mangaId: target.id,
            url: "ch-10",
            name: "Ch. 10",
            chapterNumber: 10
        )
        try db.upsertManga(target, chapters: [targetCh])

        let migrated = try db.migrateManga(from: oldManga.id, to: target, removeSource: true)
        #expect(migrated.readChapters == 12)
        #expect(migrated.currentChapterNumber == 12)
        #expect(migrated.currentPage == 9)

        let oldRefreshed = try db.fetchAllManga().first(where: { $0.id == oldManga.id })
        #expect(oldRefreshed?.inLibrary == false)

        let links = try db.fetchCategoryLinks().filter { $0.mangaId == target.id }
        #expect(links.contains(where: { $0.categoryId == "cat-reading" }))

        let trackerLinks = try db.fetchTrackerLinks(mangaId: target.id)
        #expect(trackerLinks.first?.remoteMediaId == 9999)

        let updatedTargetCh = try db.fetchChapters(mangaId: target.id).first
        #expect(updatedTargetCh?.isRead == true)
    }

    @Test("Offline storage size calculation and deletion")
    func testOfflineStorageBreakdownAndDeletion() throws {
        let mgr = OfflineDownloadManager()
        let tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent("genesis-size-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let rel = mgr.relativeFolderPath(mangaId: "size-manga", chapterId: "ch-1")
        let folder = tempRoot.appendingPathComponent(rel, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(repeating: 0xAB, count: 2048).write(to: folder.appendingPathComponent("0001.img"))
        try Data(repeating: 0xCD, count: 1024).write(to: folder.appendingPathComponent("0002.img"))

        let folderBytes = mgr.folderByteSize(relativeFolderPath: rel, documentsDirectory: tempRoot)
        let totalBytes = mgr.totalOfflineStorageBytes(documentsDirectory: tempRoot)
        #expect(folderBytes == 3072)
        #expect(totalBytes == 3072)

        try mgr.deleteDownloadedChapter(relativeFolderPath: rel, documentsDirectory: tempRoot)
        let afterDelete = mgr.totalOfflineStorageBytes(documentsDirectory: tempRoot)
        #expect(afterDelete == 0)
    }

    @Test("Tracker payload generation and DB link persistence")
    func testTrackerPayloadAndLinkPersistence() throws {
        let svc = TrackerService()
        let payload = svc.buildAniListProgressMutationPayload(mediaId: 30002, chapter: 45, completed: false)
        let vars = payload["variables"] as? [String: Any]
        let mediaId = vars?["mediaId"] as? Int
        let progress = vars?["progress"] as? Int
        let status = vars?["status"] as? String

        #expect(mediaId == 30002)
        #expect(progress == 45)
        #expect(status == "CURRENT")

        let db = try DatabaseManager.inMemory()
        try db.seedDemoDataIfEmpty()
        try db.upsertTrackerLink(
            TrackerLinkRecord(
                id: "ashen-crown::anilist",
                mangaId: "ashen-crown",
                service: "anilist",
                remoteMediaId: 30002,
                remoteTitle: "Ashen Crown",
                lastSyncedChapter: 45
            )
        )
        let fetched = try db.fetchTrackerLinks(mangaId: "ashen-crown")
        #expect(fetched.count == 1)
        #expect(fetched.first?.remoteMediaId == 30002)

        try db.deleteTrackerLink(mangaId: "ashen-crown", service: "anilist")
        let afterDel = try db.fetchTrackerLinks(mangaId: "ashen-crown")
        #expect(afterDel.isEmpty)
    }

    @Test("Source health checker flags unscripted sources safely without network")
    func testSourceHealthReportOfflineFallback() async {
        let engine = SourceEngine()
        let unscripted = SourceConfigRecord(
            id: "src-unscripted",
            name: "Unscripted",
            repoName: "Custom",
            language: "EN",
            version: "1.0.0",
            runtime: "CustomSite",
            baseUrl: "https://example.org"
        )
        let report = await engine.checkSourceHealth(source: unscripted)
        #expect(report.state == .untested)
    }

    @Test("TitleSimilarity ranks exact, punctuation-variant, and token matches cleanly")
    func testTitleSimilarityScoring() {
        let exactPunct = TitleSimilarity.score(query: "Solo Leveling", candidate: "solo leveling!")
        let containment = TitleSimilarity.score(query: "One Piece", candidate: "One Piece (Digital Colored)")
        let partial = TitleSimilarity.score(query: "Hunter x Hunter", candidate: "Hunter Assassin")
        let unrelated = TitleSimilarity.score(query: "Naruto", candidate: "Berserk")

        #expect(exactPunct == 1.0)
        #expect(containment >= 0.80)
        #expect(partial > 0.0 && partial < 0.80)
        #expect(unrelated == 0.0)
    }

    @Test("TitleTruncation collapses long titles cleanly at word boundaries and preserves short ones")
    func testTitleTruncationHelper() {
        let shortTitle = "Ashen Crown"
        let shortShouldCollapse = TitleTruncation.shouldCollapse(shortTitle)
        let shortPreview = TitleTruncation.collapsedPreview(shortTitle)
        #expect(shortShouldCollapse == false)
        #expect(shortPreview == "Ashen Crown")

        let longTitle = "That Time I Got Reincarnated as a Level 999 Archmage in Another World"
        let longShouldCollapse = TitleTruncation.shouldCollapse(longTitle)
        let longPreview = TitleTruncation.collapsedPreview(longTitle)
        let longEndsWithEllipsis = longPreview.hasSuffix("…")
        let longCount = longPreview.count
        #expect(longShouldCollapse == true)
        #expect(longEndsWithEllipsis == true)
        #expect(longCount <= 35)

        let unbrokenWord = String(repeating: "a", count: 45)
        let unbrokenCollapse = TitleTruncation.shouldCollapse(unbrokenWord)
        let unbrokenPreview = TitleTruncation.collapsedPreview(unbrokenWord)
        let unbrokenEnds = unbrokenPreview.hasSuffix("…")
        let unbrokenCount = unbrokenPreview.count
        #expect(unbrokenCollapse == true)
        #expect(unbrokenEnds == true)
        #expect(unbrokenCount == 35)
    }

    @Test("ASCIIArtScene catalog provides 6 pure-ASCII multi-frame animations with stable dimensions")
    func testASCIIArtCatalogInvariants() {
        let allScenes = ASCIIArtScene.allCases
        let sceneCount = allScenes.count
        #expect(sceneCount == 6)

        for scene in allScenes {
            let frames = scene.frames
            let frameCount = frames.count
            let distinctCount = Set(frames).count
            #expect(frameCount == 4)
            #expect(distinctCount >= 2)

            let lineCounts = frames.map { $0.split(separator: "\n", omittingEmptySubsequences: false).count }
            let uniqueLineCounts = Set(lineCounts).count
            let firstLineCount = lineCounts.first ?? 0
            #expect(uniqueLineCounts == 1)
            #expect(firstLineCount >= 6)

            for frame in frames {
                let lines = frame.split(separator: "\n", omittingEmptySubsequences: false)
                for line in lines {
                    let isPureASCII = line.unicodeScalars.allSatisfy(\.isASCII)
                    let width = line.count
                    #expect(isPureASCII == true)
                    #expect(width <= 28)
                }
            }
        }

        let negScene = ASCIIArtScene.scene(forVariant: -1)
        let lastScene = allScenes.last
        let zeroScene = ASCIIArtScene.scene(forVariant: 0)
        let wrapScene = ASCIIArtScene.scene(forVariant: 6)
        let wrapThirteen = ASCIIArtScene.scene(forVariant: 13)
        let secondScene = allScenes[1]
        #expect(negScene == lastScene)
        #expect(zeroScene == allScenes[0])
        #expect(wrapScene == allScenes[0])
        #expect(wrapThirteen == secondScene)
    }

    @Test("Custom cover art persists across upsertManga and computes effectiveCoverLocation")
    func testCustomCoverPersistenceAndEffectiveLocation() throws {
        let db = try DatabaseManager.inMemory()
        var manga = MangaRecord(
            id: "cover-test-1",
            sourceId: "src-mangadex",
            sourceName: "MangaDex",
            url: "u",
            title: "Cover Test",
            coverUrl: "https://example.org/default.jpg"
        )
        let defaultLoc = manga.effectiveCoverLocation
        #expect(defaultLoc == "https://example.org/default.jpg")

        try db.upsertManga(manga)
        try db.updateCustomCover(mangaId: manga.id, customCoverPath: "cover-custom.jpg")

        let fetched = try db.fetchAllManga().first(where: { $0.id == manga.id })
        let customPath = fetched?.customCoverPath
        let effectiveAfterSet = fetched?.effectiveCoverLocation
        #expect(customPath == "cover-custom.jpg")
        #expect(effectiveAfterSet == "cover-custom.jpg")

        // Remote refresh without customCoverPath should preserve existing user custom cover
        manga.totalChapters = 99
        manga.customCoverPath = nil
        try db.upsertManga(manga)
        let refreshed = try db.fetchAllManga().first(where: { $0.id == manga.id })
        let preservedCustom = refreshed?.customCoverPath
        let refreshedTotal = refreshed?.totalChapters
        #expect(preservedCustom == "cover-custom.jpg")
        #expect(refreshedTotal == 99)

        try db.updateCustomCover(mangaId: manga.id, customCoverPath: nil)
        let reset = try db.fetchAllManga().first(where: { $0.id == manga.id })
        let effectiveAfterReset = reset?.effectiveCoverLocation
        #expect(effectiveAfterReset == "https://example.org/default.jpg")
    }

    @Test("MangaDex chapter feed parser handles >500 multi-page pagination and deduplication")
    func testMangaDexMultiPageChapterPagination() throws {
        let page1JSON: [String: Any] = [
            "total": 502,
            "data": [
                [
                    "id": "ch-502",
                    "attributes": ["chapter": "502", "title": "Finale", "pages": 20],
                    "relationships": [["type": "scanlation_group", "attributes": ["name": "Group A"]]]
                ],
                [
                    "id": "ch-501",
                    "attributes": ["chapter": "501", "title": "", "pages": 18],
                    "relationships": []
                ]
            ]
        ]
        let page2JSON: [String: Any] = [
            "total": 502,
            "data": [
                [
                    "id": "ch-501",
                    "attributes": ["chapter": "501", "title": "Dup", "pages": 18],
                    "relationships": []
                ],
                [
                    "id": "ch-500",
                    "attributes": ["chapter": "500", "title": "Five Hundred", "pages": 22],
                    "relationships": []
                ]
            ]
        ]
        let data1 = try JSONSerialization.data(withJSONObject: page1JSON)
        let data2 = try JSONSerialization.data(withJSONObject: page2JSON)

        var seen: Set<String> = []
        let parsed1 = MangaDexSourceProvider.parseChapterFeedPage(data: data1, seenIds: &seen, fallbackStart: 502)
        let parsed2 = MangaDexSourceProvider.parseChapterFeedPage(data: data2, seenIds: &seen, fallbackStart: 500)

        let p1Count = parsed1.chapters.count
        let p1Total = parsed1.total
        let p2Count = parsed2.chapters.count
        let p2FirstId = parsed2.chapters.first?.id
        #expect(p1Count == 2)
        #expect(p1Total == 502)
        #expect(p2Count == 1)
        #expect(p2FirstId == "ch-500")
    }

    @Test("Komga & Suwayomi parsers and SourceHTTP auth headers produce valid summaries and headers")
    func testKomgaAndSuwayomiParsersAndAuthHeaders() throws {
        let komgaCfg = SourceConfigRecord(
            id: "src-komga",
            name: "Home Komga",
            repoName: "komga.local",
            language: "EN",
            version: "1.0.0",
            runtime: "KOMGA API",
            baseUrl: "https://komga.local",
            authSecret: "secret_api_key_123"
        )
        let komgaHeaders = SourceHTTP.authHeaders(for: komgaCfg)
        let komgaApiKey = komgaHeaders["X-API-Key"]
        #expect(komgaApiKey == "secret_api_key_123")

        let basicCfg = SourceConfigRecord(
            id: "src-suwayomi",
            name: "Suwayomi",
            repoName: "suwa.local",
            language: "EN",
            version: "1.0.0",
            runtime: "SUWAYOMI",
            baseUrl: "https://suwa.local",
            authUsername: "reader",
            authSecret: "pass"
        )
        let basicHeaders = SourceHTTP.authHeaders(for: basicCfg)
        let authVal = basicHeaders["Authorization"] ?? ""
        let isBasic = authVal.hasPrefix("Basic ")
        #expect(isBasic == true)

        let komgaSeriesJSON: [String: Any] = [
            "content": [
                [
                    "id": "series-42",
                    "name": "Witch Atelier",
                    "booksCount": 12,
                    "metadata": [
                        "title": "Witch Hat Atelier",
                        "summary": "Magic drawn in ink.",
                        "status": "ONGOING",
                        "genres": ["Fantasy"],
                        "publisher": "Kodansha",
                        "ageRating": 13
                    ]
                ]
            ]
        ]
        let komgaData = try JSONSerialization.data(withJSONObject: komgaSeriesJSON)
        let komgaSeries = KomgaSourceProvider.parseSeriesResponse(komgaData, sourceConfig: komgaCfg)
        let kCount = komgaSeries.count
        let kTitle = komgaSeries.first?.title
        let kCover = komgaSeries.first?.coverUrl
        #expect(kCount == 1)
        #expect(kTitle == "Witch Hat Atelier")
        #expect(kCover == "https://komga.local/api/v1/series/series-42/thumbnail")

        let suwaChaptersJSON: [[String: Any]] = [
            ["index": 7, "chapterNumber": 7.0, "name": "Ch. 7", "pageCount": 19]
        ]
        let suwaData = try JSONSerialization.data(withJSONObject: suwaChaptersJSON)
        let suwaChs = SuwayomiSourceProvider.parseChaptersResponse(suwaData, mangaId: "55")
        let sCount = suwaChs.count
        let sUrl = suwaChs.first?.url
        #expect(sCount == 1)
        #expect(sUrl == "55::7::19")
    }

    @Test("CloudSyncService performs non-destructive two-way merge preserving highest progress")
    func testCloudSyncSnapshotTwoWayMerge() throws {
        let localDB = try DatabaseManager.inMemory()
        try localDB.seedDemoDataIfEmpty()

        let remoteManga = MangaRecord(
            id: "ashen-crown",
            sourceId: "src-mangadex",
            sourceName: "MangaDex",
            url: "/title/ashen-crown",
            title: "Ashen Crown",
            totalChapters: 60,
            readChapters: 52,
            currentChapterNumber: 53,
            currentPage: 9,
            totalMinutesRead: 2200,
            customCoverPath: "https://cdn.example/ashen-alt.jpg"
        )
        let remoteExtra = MangaRecord(
            id: "remote-only-title",
            sourceId: "src-mangadex",
            sourceName: "MangaDex",
            url: "/title/remote-only",
            title: "Remote Only Series",
            inLibrary: true,
            totalChapters: 12,
            readChapters: 4,
            currentChapterNumber: 5
        )
        let remoteSnapshot = CloudSyncSnapshot(
            deviceId: "ipad-device",
            manga: [remoteManga, remoteExtra],
            categories: [CategoryRecord(id: "cat-cloud", name: "Cloud Picks", sortOrder: 9)],
            categoryLinks: [CategoryMangaRecord(categoryId: "cat-cloud", mangaId: "remote-only-title")],
            sessions: [ReadingSessionRecord(id: "sess-remote-1", mangaId: "ashen-crown", localDay: "2026-12-15", activeSeconds: 420, pagesRead: 15)]
        )

        let svc = CloudSyncService()
        let result = try svc.mergeSnapshot(remoteSnapshot, into: localDB)
        let added = result.addedTitles
        let updated = result.updatedTitles
        let sessCount = result.mergedSessions
        #expect(added == 1)
        #expect(updated == 1)
        #expect(sessCount == 1)

        let updatedAshen = try localDB.fetchAllManga().first(where: { $0.id == "ashen-crown" })
        let mergedCh = updatedAshen?.currentChapterNumber
        let mergedCover = updatedAshen?.customCoverPath
        #expect(mergedCh == 53)
        #expect(mergedCover == "https://cdn.example/ashen-alt.jpg")
    }

    @Test("TrackerService OAuth URL builders and callback parsers handle AniList fragments & MAL PKCE codes")
    func testTrackerOAuthURLAndCallbackParsing() {
        let aniURL = TrackerService.buildAniListAuthorizeURL(clientId: "12345")
        let aniHost = aniURL?.host
        #expect(aniHost == "anilist.co")

        let aniCallback = URL(string: "genesis://oauth/anilist#access_token=abc_xyz_token&token_type=Bearer&expires_in=31536000")!
        let parsedAniToken = TrackerService.parseAniListCallbackToken(from: aniCallback)
        #expect(parsedAniToken == "abc_xyz_token")

        let verifier = TrackerService.generatePKCEVerifier()
        let verifierLen = verifier.count
        #expect(verifierLen == 64)

        let malURL = TrackerService.buildMALAuthorizeURL(clientId: "mal_cid_99", codeChallenge: verifier)
        let malHost = malURL?.host
        #expect(malHost == "myanimelist.net")

        let malCallback = URL(string: "genesis://oauth/mal?code=mal_auth_code_777&state=ok")!
        let parsedMalCode = TrackerService.parseMALCallbackCode(from: malCallback)
        #expect(parsedMalCode == "mal_auth_code_777")
    }

    @Test("SourceConfigRecord stores and fetches self-hosted auth credentials cleanly")
    func testSourceConfigAuthPersistence() throws {
        let db = try DatabaseManager.inMemory()
        let added = try db.addSource(
            name: "Private Komga",
            repoURL: "https://komga.home.arpa",
            runtime: "KOMGA API",
            authUsername: "rashae",
            authSecret: "super-secret"
        )
        let fetched = try db.fetchSources().first(where: { $0.id == added.id })
        let savedUser = fetched?.authUsername
        let savedSecret = fetched?.authSecret
        let savedRuntime = fetched?.runtime
        #expect(savedUser == "rashae")
        #expect(savedSecret == "super-secret")
        #expect(savedRuntime == "KOMGA API")
    }

    @Test("CoverRequestPolicy strips Referer and spoofed UA on MangaDex while supporting protected hosts and auth")
    func testCoverRequestPolicyForMangaDexAndProtectedHosts() {
        let mdURL = URL(string: "https://uploads.mangadex.org/covers/abc/cover.jpg")!
        let mdReq = CoverRequestPolicy.buildRequest(url: mdURL, referer: "https://mangadex.org/")
        let mdUA = mdReq.value(forHTTPHeaderField: "User-Agent")
        let mdRef = mdReq.value(forHTTPHeaderField: "Referer")
        let mdCookies = mdReq.httpShouldHandleCookies
        let mdIsMD = CoverRequestPolicy.isMangaDexHost(mdURL.host)
        #expect(mdIsMD == true)
        #expect(mdUA == "Genesis-iOS/0.2.0")
        #expect(mdRef == nil)
        #expect(mdCookies == false)

        let hostURL = URL(string: "https://komga.local/api/v1/series/1/thumbnail")!
        let withRefReq = CoverRequestPolicy.buildRequest(
            url: hostURL,
            referer: "https://komga.local/",
            authHeaders: ["X-API-Key": "k-123"],
            includeReferer: true
        )
        let refHeader = withRefReq.value(forHTTPHeaderField: "Referer")
        let keyHeader = withRefReq.value(forHTTPHeaderField: "X-API-Key")
        let isMDHost = CoverRequestPolicy.isMangaDexHost(hostURL.host)
        #expect(isMDHost == false)
        #expect(refHeader == "https://komga.local/")
        #expect(keyHeader == "k-123")

        let noRefReq = CoverRequestPolicy.buildRequest(
            url: hostURL,
            referer: "https://komga.local/",
            authHeaders: ["X-API-Key": "k-123"],
            includeReferer: false
        )
        let strippedRef = noRefReq.value(forHTTPHeaderField: "Referer")
        let preservedKey = noRefReq.value(forHTTPHeaderField: "X-API-Key")
        #expect(strippedRef == nil)
        #expect(preservedKey == "k-123")
    }

    @Test("SearchFilterState handles 3-state tag cycling, AND/OR matching, demographics, MangaDex groups, and NSFW sanitization")
    func testSearchFilterStateToggleAndMatching() {
        #expect(SearchFilterCatalog.genres.contains("Boys' Love") == true)
        #expect(SearchFilterCatalog.genres.contains("Girls' Love") == true)
        #expect(SearchFilterCatalog.nsfwTags.contains("Boys' Love") == false)
        #expect(SearchFilterCatalog.nsfwTags.contains("Girls' Love") == false)
        #expect(SearchFilterCatalog.nsfwTags.contains("Doujinshi") == false)
        #expect(SearchFilterCatalog.formatTags.contains("Doujinshi") == true)

        let regularTagSet = Set((SearchFilterCatalog.genres + SearchFilterCatalog.themes + SearchFilterCatalog.formatTags + SearchFilterCatalog.contentWarningTags).map { $0.lowercased() })
        let nsfwTagSet = Set(SearchFilterCatalog.nsfwTags.map { $0.lowercased() })
        #expect(regularTagSet.isDisjoint(with: nsfwTagSet) == true)

        var state = SearchFilterState()
        let initialDefault = state.isDefault
        #expect(initialDefault == true)

        state.cycleTag("Action")
        let afterFirstTap = state.tagState("Action")
        #expect(afterFirstTap == .include)

        state.cycleTag("Action")
        let afterSecondTap = state.tagState("Action")
        #expect(afterSecondTap == .exclude)

        state.cycleTag("Action")
        let afterThirdTap = state.tagState("Action")
        #expect(afterThirdTap == .none)

        state.includedTags = ["Fantasy", "Romance"]
        state.includedTagsMode = .and
        state.excludedTags = ["Horror"]
        state.statuses = ["Ongoing"]
        state.demographics = [.seinen]
        state.authorOrArtist = "Morikawa"
        state.contentRatings = [.safe, .pornographic]

        let sample = MangaRecord(
            id: "filter-sample",
            sourceId: "src-mangadex",
            sourceName: "MangaDex",
            url: "u",
            title: "Ashen Crown",
            author: "K. Morikawa",
            genresCSV: "Fantasy, Action, Seinen",
            themesCSV: "Supernatural",
            status: "Ongoing",
            isNSFW: false
        )

        let strictAndMatch = state.matches(manga: sample, allowNSFW: true, enforceUnknownMetadata: true)
        #expect(strictAndMatch == false)

        state.includedTagsMode = .or
        let orMatch = state.matches(manga: sample, allowNSFW: true, enforceUnknownMetadata: true)
        #expect(orMatch == true)

        state.demographics = [.shoujo]
        let wrongDemoMatch = state.matches(manga: sample, allowNSFW: true, enforceUnknownMetadata: true)
        #expect(wrongDemoMatch == false)
        state.demographics = [.seinen]

        state.excludedTags = ["Action"]
        let excludedMatch = state.matches(manga: sample, allowNSFW: true, enforceUnknownMetadata: true)
        #expect(excludedMatch == false)

        state.includedTags.insert("Boys' Love")
        state.includedTags.insert("Girls' Love")
        state.includedTags.insert("Erotica")
        state.includedTags.insert("Uncensored")
        state.sanitizeForNSFW(allowed: false)
        let hasPornographicAfterSanitize = state.contentRatings.contains(.pornographic)
        let hasEroticaAfterSanitize = state.includedTags.contains("Erotica")
        let hasUncensoredAfterSanitize = state.includedTags.contains("Uncensored")
        let keepsBLAfterSanitize = state.includedTags.contains("Boys' Love")
        let keepsGLAfterSanitize = state.includedTags.contains("Girls' Love")
        #expect(hasPornographicAfterSanitize == false)
        #expect(hasEroticaAfterSanitize == false)
        #expect(hasUncensoredAfterSanitize == false)
        #expect(keepsBLAfterSanitize == true)
        #expect(keepsGLAfterSanitize == true)
    }

    @Test("MangaDexSourceProvider encodes tags, demographics, AND/OR modes, language, status, rating, author, year, and sort")
    func testMangaDexFilterQueryItemBuilder() {
        var filters = SearchFilterState()
        filters.sortBy = .rating
        filters.statuses = ["Completed"]
        filters.demographics = [.seinen]
        filters.types = [.manhwa]
        filters.contentRatings = [.safe, .suggestive]
        filters.includedTags = ["Action", "Isekai", "Boys' Love", "4-Koma"]
        filters.excludedTags = ["Harem"]
        filters.includedTagsMode = .and
        filters.excludedTagsMode = .or
        filters.authorOrArtist = "Chugong"
        filters.yearFrom = 2018
        filters.yearTo = 2018

        let query = SourceSearchQuery(
            query: "",
            page: 1,
            sort: .popular,
            includeNSFW: false,
            filters: filters
        )
        let tagMap: [String: String] = [
            "action": "tag-action-uuid",
            "isekai": "tag-isekai-uuid",
            "boys' love": "tag-bl-uuid",
            "4-koma": "tag-4koma-uuid",
            "harem": "tag-harem-uuid"
        ]
        let items = MangaDexSourceProvider.buildFeedQueryItems(
            query: query,
            tagUUIDByName: tagMap,
            authorUUIDs: ["author-chugong-uuid"]
        )

        let hasOrderRating = items.contains(URLQueryItem(name: "order[rating]", value: "desc"))
        let hasLangKo = items.contains(URLQueryItem(name: "originalLanguage[]", value: "ko"))
        let hasStatusCompleted = items.contains(URLQueryItem(name: "status[]", value: "completed"))
        let hasDemoSeinen = items.contains(URLQueryItem(name: "publicationDemographic[]", value: "seinen"))
        let hasIncludeMode = items.contains(URLQueryItem(name: "includedTagsMode", value: "AND"))
        let hasExcludeMode = items.contains(URLQueryItem(name: "excludedTagsMode", value: "OR"))
        let hasActionTag = items.contains(URLQueryItem(name: "includedTags[]", value: "tag-action-uuid"))
        let hasBLTag = items.contains(URLQueryItem(name: "includedTags[]", value: "tag-bl-uuid"))
        let has4KomaTag = items.contains(URLQueryItem(name: "includedTags[]", value: "tag-4koma-uuid"))
        let hasHaremExcluded = items.contains(URLQueryItem(name: "excludedTags[]", value: "tag-harem-uuid"))
        let hasAuthor = items.contains(URLQueryItem(name: "authors[]", value: "author-chugong-uuid"))
        let hasYear = items.contains(URLQueryItem(name: "year", value: "2018"))
        #expect(hasOrderRating == true)
        #expect(hasLangKo == true)
        #expect(hasStatusCompleted == true)
        #expect(hasDemoSeinen == true)
        #expect(hasIncludeMode == true)
        #expect(hasExcludeMode == true)
        #expect(hasActionTag == true)
        #expect(hasBLTag == true)
        #expect(has4KomaTag == true)
        #expect(hasHaremExcluded == true)
        #expect(hasAuthor == true)
        #expect(hasYear == true)
    }

    @Test("MangaDexSourceProvider parses dynamic tag schema into grouped sections and value map")
    func testMangaDexDynamicTagSchemaParsing() {
        let json = """
        {
          "result": "ok",
          "data": [
            { "id": "uuid-action", "attributes": { "name": { "en": "Action" }, "group": "genre" } },
            { "id": "uuid-bl", "attributes": { "name": { "en": "Boys' Love" }, "group": "genre" } },
            { "id": "uuid-gyaru", "attributes": { "name": { "en": "Gyaru" }, "group": "theme" } },
            { "id": "uuid-4koma", "attributes": { "name": { "en": "4-Koma" }, "group": "format" } },
            { "id": "uuid-gore", "attributes": { "name": { "en": "Gore" }, "group": "content" } }
          ]
        }
        """.data(using: .utf8)!

        let result = MangaDexSourceProvider.parseTagSchemaResponse(
            json,
            sourceId: "src-mangadex",
            sourceName: "MangaDex"
        )
        let actionUUID = result.tagMap["action"]
        let blUUID = result.tagMap["boys' love"]
        #expect(actionUUID == "uuid-action")
        #expect(blUUID == "uuid-bl")
        #expect(result.schema != nil)
        if let schema = result.schema {
            #expect(schema.totalTagCount == 5)
            #expect(schema.sections.count == 4)
            #expect(schema.valueByLowerName["gyaru"] == "uuid-gyaru")
            #expect(schema.valueByLowerName["4-koma"] == "uuid-4koma")
            #expect(schema.valueByLowerName["gore"] == "uuid-gore")
        }
    }

    @Test("JavaScriptSourceProvider and KomgaSourceProvider parse dynamic per-source tag schemas")
    func testJavaScriptAndKomgaDynamicFilterSchemaParsing() {
        let jsRich: [String: Any] = [
            "statuses": ["Ongoing", "Completed"],
            "types": ["Manga", "Doujinshi"],
            "supportsCustomTagInput": true,
            "sections": [
                [
                    "id": "site-tags",
                    "title": "Site Tags",
                    "isNSFW": false,
                    "tags": [
                        ["name": "Isekai", "value": "isekai-slug", "count": 420],
                        ["name": "Mystery", "value": "mystery-slug", "count": 88]
                    ]
                ],
                [
                    "id": "site-adult",
                    "title": "Adult Tags",
                    "isNSFW": true,
                    "tags": ["Uncensored", "Vanilla"]
                ]
            ]
        ]

        let richSchema = JavaScriptSourceProvider.parseFilterSchemaObject(
            jsRich,
            sourceId: "src-custom",
            sourceName: "CustomSite"
        )
        #expect(richSchema != nil)
        if let richSchema {
            #expect(richSchema.totalTagCount == 4)
            #expect(richSchema.sections.count == 2)
            #expect(richSchema.sections[1].isNSFW == true)
            #expect(richSchema.valueByLowerName["isekai"] == "isekai-slug")
            #expect(richSchema.statuses == ["Ongoing", "Completed"])
            #expect(richSchema.types == [.manga, .doujinshi])
        }

        let jsShorthand: [String: Any] = [
            "genres": ["Action", "Comedy"],
            "nsfwTags": ["Ecchi"]
        ]
        let shortSchema = JavaScriptSourceProvider.parseFilterSchemaObject(
            jsShorthand,
            sourceId: "src-short",
            sourceName: "ShortSite"
        )
        #expect(shortSchema != nil)
        #expect(shortSchema?.totalTagCount == 3)
        #expect(shortSchema?.sections.last?.isNSFW == true)

        let komgaGenres = "[\"Fantasy\",\"Horror\"]".data(using: .utf8)
        let komgaTags = "[\"School Life\",\"Vampires\"]".data(using: .utf8)
        let komgaSchema = KomgaSourceProvider.parseFilterArrays(
            genresData: komgaGenres,
            tagsData: komgaTags,
            sourceId: "src-komga",
            sourceName: "My Komga"
        )
        #expect(komgaSchema != nil)
        #expect(komgaSchema?.totalTagCount == 4)
        #expect(komgaSchema?.sections.count == 2)
    }

    @Test("MangaTextBubbleClusterer merges vertical/horizontal lines and filters noise in reading order")
    func testMangaTextBubbleClustererMergesVerticalAndHorizontalBubbles() {
        let obs: [OCRTextObservation] = [
            // Right-hand bubble: two vertical columns close together
            OCRTextObservation(text: "だよ", bounds: NormalizedRect(x: 0.72, y: 0.14, width: 0.03, height: 0.12), confidence: 0.9),
            OCRTextObservation(text: "本当", bounds: NormalizedRect(x: 0.77, y: 0.13, width: 0.03, height: 0.12), confidence: 0.92),
            // Left-hand bubble far away
            OCRTextObservation(text: "嘘だ", bounds: NormalizedRect(x: 0.15, y: 0.14, width: 0.04, height: 0.11), confidence: 0.88),
            // Low-confidence noise & single stray punctuation
            OCRTextObservation(text: "ノイズ", bounds: NormalizedRect(x: 0.50, y: 0.50, width: 0.05, height: 0.05), confidence: 0.12),
            OCRTextObservation(text: "!", bounds: NormalizedRect(x: 0.52, y: 0.52, width: 0.02, height: 0.04), confidence: 0.95)
        ]

        let rtlBubbles = MangaTextBubbleClusterer.cluster(observations: obs, isRightToLeft: true)
        #expect(rtlBubbles.count == 2)
        #expect(rtlBubbles[0].sourceText == "本当 だよ")
        #expect(rtlBubbles[1].sourceText == "嘘だ")

        let ltrBubbles = MangaTextBubbleClusterer.cluster(observations: obs, isRightToLeft: false)
        #expect(ltrBubbles.count == 2)
        #expect(ltrBubbles[0].sourceText == "嘘だ")
        #expect(ltrBubbles[1].sourceText == "本当 だよ")
    }

    @Test("AIMangaTranslatorClient parses plain and markdown-fenced batch JSON responses")
    func testAIMangaTranslatorJSONParsing() {
        let plain = "[{\"id\":0,\"translation\":\"For real?!\"},{\"id\":1,\"translation\":\"No way!\"}]"
        let parsedPlain = AIMangaTranslatorClient.parseBatchResponseJSON(plain, count: 2)
        #expect(parsedPlain[0] == "For real?!")
        #expect(parsedPlain[1] == "No way!")

        let fenced = """
        ```json
        [
          {"id": "0", "translation": "Wait up!"},
          {"id": 1, "english": "Don't go!"}
        ]
        ```
        """
        let parsedFenced = AIMangaTranslatorClient.parseBatchResponseJSON(fenced, count: 2)
        #expect(parsedFenced[0] == "Wait up!")
        #expect(parsedFenced[1] == "Don't go!")
    }

    @Test("MangaRecord searchSubtitle formats chapter count, lastChapterNumber, or status cleanly without 0 ch")
    func testMangaRecordSearchSubtitleDisplay() {
        let withLoadedChapters = MangaRecord(
            id: "s1",
            sourceId: "src-mangadex",
            sourceName: "MangaDex",
            url: "u",
            title: "T1",
            status: "Ongoing",
            totalChapters: 42
        )
        #expect(withLoadedChapters.searchSubtitle == "MangaDex · 42 ch")

        let withLastChapterOnly = MangaRecord(
            id: "s2",
            sourceId: "src-rawkuma",
            sourceName: "RawKuma (JP)",
            url: "u",
            title: "T2",
            status: "Ongoing",
            totalChapters: 0,
            lastChapterNumber: 68
        )
        #expect(withLastChapterOnly.searchSubtitle == "RawKuma (JP) · Ch. 68")

        let withDecimalChapter = MangaRecord(
            id: "s3",
            sourceId: "src-mangakatana",
            sourceName: "MangaKatana",
            url: "u",
            title: "T3",
            status: "Ongoing",
            totalChapters: 0,
            lastChapterNumber: 12.5
        )
        #expect(withDecimalChapter.searchSubtitle == "MangaKatana · Ch. 12.5")

        let withStatusFallback = MangaRecord(
            id: "s4",
            sourceId: "src-weebcentral",
            sourceName: "WeebCentral",
            url: "u",
            title: "T4",
            status: "Completed",
            totalChapters: 0,
            lastChapterNumber: nil
        )
        #expect(withStatusFallback.searchSubtitle == "WeebCentral · Completed")
        #expect(withStatusFallback.searchSubtitle.contains("0 ch") == false)
    }

    @Test("BuiltInSources.rawKumaJS parses Japanese manga search cards, chapter_list AJAX, and chapter pages")
    func testRawKumaJavaScriptParsing() {
        let ctx = JSContext()!
        let bridge = JSValue(newObjectIn: ctx)!

        let matchAll: @convention(block) (String, String) -> [[String]] = { text, pattern in
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else {
                return []
            }
            let ns = text as NSString
            return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { match in
                (0..<match.numberOfRanges).map { idx in
                    let r = match.range(at: idx)
                    return r.location == NSNotFound ? "" : ns.substring(with: r)
                }
            }
        }
        let decodeHTML: @convention(block) (String) -> String = { $0.replacingOccurrences(of: "&amp;", with: "&") }
        let encodeComp: @convention(block) (String) -> String = { $0.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0 }

        let searchHTML = """
        <div><div class="flex rounded-lg overflow-hidden h-46 group-data-[mode=vertical]:hidden"><a href="https://rawkuma.net/manga/renge-to-naruto/"><img alt="Renge to Naruto!" src="https://rawkuma.net/wp-content/uploads/2025/09/i492216.jpg"></a><div><span>Chapter 68</span><span class="bg-accent text-xs">Ongoing</span></div></div></div>
        """
        let seriesHTML = """
        <html><body><div hx-get="https://rawkuma.net/wp-admin/admin-ajax.php?manga_id=443655&page=1&action=chapter_list"></div></body></html>
        """
        let chaptersHTML = """
        <div id="chapter-list"><div data-chapter-number="68"><a href="https://rawkuma.net/manga/renge-to-naruto/chapter-68.443663/">Ch 68</a></div></div>
        """
        let pageHTML = """
        <section class="mx-auto"><section class="w-full" data-image-data="1"><img src="https://cdn.rawkuma.com/r/renge/68/1.jpg" /><img src="https://cdn.rawkuma.com/r/renge/68/2.jpg" /></section></section>
        """

        let httpPost: @convention(block) (String, String, [String: String]?) -> String = { url, body, _ in
            url.contains("admin-ajax.php") && body.contains("advanced_search") ? searchHTML : ""
        }
        let httpGet: @convention(block) (String, [String: String]?) -> String = { url, _ in
            if url.contains("action=chapter_list") {
                return url.contains("page=1") ? chaptersHTML : ""
            }
            if url.contains("chapter-68") {
                return pageHTML
            }
            return seriesHTML
        }

        bridge.setObject(matchAll, forKeyedSubscript: "matchAll" as NSString)
        bridge.setObject(decodeHTML, forKeyedSubscript: "decodeHTML" as NSString)
        bridge.setObject(encodeComp, forKeyedSubscript: "encodeURIComponent" as NSString)
        bridge.setObject(httpPost, forKeyedSubscript: "httpPost" as NSString)
        bridge.setObject(httpGet, forKeyedSubscript: "httpGet" as NSString)
        ctx.setObject(bridge, forKeyedSubscript: "genesis" as NSString)

        ctx.evaluateScript(BuiltInSources.rawKumaJS)
        let sourceObj = ctx.objectForKeyedSubscript("source")!

        let feedArr = sourceObj.invokeMethod("search", withArguments: ["renge", 1, [:]])?.toObject() as? [[String: Any]] ?? []
        #expect(feedArr.count == 1)
        #expect(feedArr.first?["title"] as? String == "Renge to Naruto!")
        #expect((feedArr.first?["lastChapter"] as? NSNumber)?.doubleValue == 68.0)

        let chArr = sourceObj.invokeMethod("getChapters", withArguments: ["https://rawkuma.net/manga/renge-to-naruto/", "renge-to-naruto"])?.toObject() as? [[String: Any]] ?? []
        #expect(chArr.count == 1)
        #expect((chArr.first?["chapterNumber"] as? NSNumber)?.doubleValue == 68.0)

        let pgArr = sourceObj.invokeMethod("getPages", withArguments: ["https://rawkuma.net/manga/renge-to-naruto/chapter-68.443663/", "ch68"])?.toObject() as? [[String: Any]] ?? []
        #expect(pgArr.count == 2)
        #expect(pgArr.first?["imageUrl"] as? String == "https://cdn.rawkuma.com/r/renge/68/1.jpg")
    }

    @Test("AIMangaTranslatorClient extracts Anthropic Messages text and checks engine API key defaults")
    func testAnthropicResponseExtractionAndEngineDefaults() {
        #expect(MangaTranslationEngine.claudeAPI.defaultModel == "claude-haiku-4-5")
        #expect(MangaTranslationEngine.claudeAPI.requiresAPIKey == true)
        #expect(MangaTranslationEngine.openAICompatible.requiresAPIKey == false)
        #expect(MangaTranslationEngine.openAICompatible.usesRemoteConfiguration == true)

        let anthropicJSON = """
        {
          "id": "msg_123",
          "type": "message",
          "content": [
            { "type": "text", "text": "[{\\"id\\":0,\\"translation\\":\\"No way!\\"}]" }
          ]
        }
        """.data(using: .utf8)!

        let extracted = AIMangaTranslatorClient.extractAnthropicText(from: anthropicJSON)
        #expect(extracted != nil)
        let parsed = AIMangaTranslatorClient.parseBatchResponseJSON(extracted ?? "", count: 1)
        #expect(parsed[0] == "No way!")
    }
}
