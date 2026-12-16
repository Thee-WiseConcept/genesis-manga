import Foundation
import GenesisCore
import Observation
import SwiftUI

public enum RootTab: String, CaseIterable, Identifiable {
    case home
    case library
    case browse
    case history
    case settings

    public var id: String { rawValue }
}

@Observable
@MainActor
public final class AppStore {
    public let db: DatabaseManager
    public let importer = BackupImportService()
    public let archiveReader = LocalArchiveReader()
    public let sourceEngine = SourceEngine()
    public let downloadManager = OfflineDownloadManager()

    // Navigation & Sheets
    public var activeTab: RootTab = .home
    public var browseSubTab: String = "search" // "search" | "sources"
    public var detailManga: MangaRecord?
    public var readerManga: MangaRecord?
    public var safariItem: WebURLItem?
    public var webVerificationRequest: WebVerificationRequest?
    public var peekedNSFWIds: Set<String> = []

    // Persisted Preferences
    public var theme: GenesisThemeID {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "genesis.theme") }
    }
    public var nsfwMode: NSFWMode {
        didSet { UserDefaults.standard.set(nsfwMode.rawValue, forKey: "genesis.nsfwMode") }
    }
    public var autoBestScanlation: Bool {
        didSet { UserDefaults.standard.set(autoBestScanlation, forKey: "genesis.autoBestScanlation") }
    }
    public var incognito: Bool = false

    // Default Reader Settings
    public var readerMode: ReadingMode {
        didSet { UserDefaults.standard.set(readerMode.rawValue, forKey: "genesis.readerMode") }
    }
    public var readerRotation: ReaderRotation {
        didSet { UserDefaults.standard.set(readerRotation.rawValue, forKey: "genesis.readerRotation") }
    }
    public var readerTapZones: Bool {
        didSet {
            UserDefaults.standard.set(readerTapZones, forKey: "genesis.readerTapZones")
            if !readerTapZones && readerNavigationMode != .swipeOnly {
                readerNavigationMode = .swipeOnly
            } else if readerTapZones && readerNavigationMode == .swipeOnly {
                readerNavigationMode = .swipeAndTap
            }
        }
    }
    public var readerNavigationMode: ReaderNavigationMode {
        didSet {
            UserDefaults.standard.set(readerNavigationMode.rawValue, forKey: "genesis.readerNavMode")
            let shouldTap = readerNavigationMode.allowsTapZones
            if readerTapZones != shouldTap {
                readerTapZones = shouldTap
            }
        }
    }
    public var readerBg: ReaderBackground {
        didSet { UserDefaults.standard.set(readerBg.rawValue, forKey: "genesis.readerBg") }
    }
    public var readerSidePadPercent: Double {
        didSet { UserDefaults.standard.set(readerSidePadPercent, forKey: "genesis.readerSidePad") }
    }
    public var readerTransitionStyle: ReaderTransitionStyle {
        didSet { UserDefaults.standard.set(readerTransitionStyle.rawValue, forKey: "genesis.readerTransitionStyle") }
    }
    public var hapticsEnabled: Bool {
        didSet { UserDefaults.standard.set(hapticsEnabled, forKey: "genesis.hapticsEnabled") }
    }
    public var trackerAutoSync: Bool {
        didSet { UserDefaults.standard.set(trackerAutoSync, forKey: "genesis.trackerAutoSync") }
    }
    public var defaultLibraryCategory: String {
        didSet { UserDefaults.standard.set(defaultLibraryCategory, forKey: "genesis.defaultLibraryCategory") }
    }
    public var readerCropBorders: Bool = false
    public var readerAutoScroll: Bool = false

    // Data Snapshot
    public var allManga: [MangaRecord] = []
    public var categories: [CategoryRecord] = []
    public var categoryLinks: [CategoryMangaRecord] = []
    public var sources: [SourceConfigRecord] = []
    public var sessions: [ReadingSessionRecord] = []

    // Import Staging
    public var pendingBundle: ImportBundle?
    public var pendingPreview: ImportPreview?
    public var isImportingBackup: Bool = false
    public var importErrorMessage: String?
    public var toastMessage: String?

    // Live Source Feed, Search Persistence & Source Updates
    public var browseSearchQuery: String = ""
    public var browseSelectedSourceName: String = "All Sources"
    public var browseFeedSort: String = "popular"
    public var browseFilterStatus: String = "Any"
    public var browseFilterGenre: String = ""
    public var browseFilterTheme: String = ""
    public var browseFilterDate: String = "Any time"

    public var liveSearchResults: [MangaRecord] = []
    public var isLoadingLiveFeed: Bool = false
    public var liveFeedError: String?
    public var isLoadingChapters: Bool = false
    public var chapterLoadError: String?
    public var availableSourceUpdates: [SourceUpdateCandidate] = []
    public var isCheckingSourceUpdates: Bool = false
    public var downloadingChapterProgress: [String: Double] = [:]
    public var homeTrendingManga: [MangaRecord] = []
    public var homeTrendingSourceName: String = ""
    public var isLoadingHomeTrending: Bool = false
    private var homeTrendingSourceId: String?
    private let lastTrendingSourceKey = "genesis.lastTrendingSourceId"
    public var browseCurrentPage: Int = 1
    public var canLoadMoreBrowse: Bool = true
    public var isLoadingMoreLiveFeed: Bool = false

    private static let demoMangaIds: Set<String> = [
        "ashen-crown", "tidebound", "neon-ronin", "moonlit-cafe", "spring-letter"
    ]

    public var palette: GenesisPalette { theme.palette }

    public var visibleManga: [MangaRecord] {
        nsfwMode == .hide ? allManga.filter { !$0.isNSFW } : allManga
    }

    public var libraryManga: [MangaRecord] {
        visibleManga.filter(\.inLibrary)
    }

    public var nowReadingManga: MangaRecord? {
        libraryManga.sorted { ($0.lastReadAt ?? .distantPast) > ($1.lastReadAt ?? .distantPast) }.first
    }

    public var mainSource: SourceConfigRecord? {
        sources.first(where: \.isMain) ?? sources.first(where: \.isInstalled)
    }

    public init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dbURL = docs.appendingPathComponent("genesis.sqlite")
        let hasSeeded = UserDefaults.standard.bool(forKey: "genesis.hasSeededOnce")
        do {
            let manager = try DatabaseManager(path: dbURL.path)
            if !hasSeeded {
                try manager.seedDemoDataIfEmpty()
                UserDefaults.standard.set(true, forKey: "genesis.hasSeededOnce")
            }
            self.db = manager
        } catch {
            // Fallback to in-memory database if disk path fails unexpectedly
            self.db = try! DatabaseManager.inMemory()
            if !hasSeeded {
                try? self.db.seedDemoDataIfEmpty()
                UserDefaults.standard.set(true, forKey: "genesis.hasSeededOnce")
            }
        }

        self.theme = GenesisThemeID(rawValue: UserDefaults.standard.string(forKey: "genesis.theme") ?? "") ?? .crimson
        self.nsfwMode = NSFWMode(rawValue: UserDefaults.standard.string(forKey: "genesis.nsfwMode") ?? "") ?? .blur
        if UserDefaults.standard.object(forKey: "genesis.autoBestScanlation") != nil {
            self.autoBestScanlation = UserDefaults.standard.bool(forKey: "genesis.autoBestScanlation")
        } else {
            self.autoBestScanlation = true
        }
        self.readerMode = ReadingMode(rawValue: UserDefaults.standard.string(forKey: "genesis.readerMode") ?? "") ?? .pagedRTL
        self.readerRotation = ReaderRotation(rawValue: UserDefaults.standard.string(forKey: "genesis.readerRotation") ?? "") ?? .followDevice
        let savedNav = ReaderNavigationMode(rawValue: UserDefaults.standard.string(forKey: "genesis.readerNavMode") ?? "")
        if let savedNav {
            self.readerNavigationMode = savedNav
            self.readerTapZones = savedNav.allowsTapZones
        } else if UserDefaults.standard.object(forKey: "genesis.readerTapZones") != nil {
            let tap = UserDefaults.standard.bool(forKey: "genesis.readerTapZones")
            self.readerTapZones = tap
            self.readerNavigationMode = tap ? .swipeAndTap : .swipeOnly
        } else {
            self.readerTapZones = true
            self.readerNavigationMode = .swipeAndTap
        }
        self.readerBg = ReaderBackground(rawValue: UserDefaults.standard.string(forKey: "genesis.readerBg") ?? "") ?? .black
        self.readerSidePadPercent = UserDefaults.standard.double(forKey: "genesis.readerSidePad")
        self.readerTransitionStyle = ReaderTransitionStyle(rawValue: UserDefaults.standard.string(forKey: "genesis.readerTransitionStyle") ?? "") ?? .pageCurl
        if UserDefaults.standard.object(forKey: "genesis.hapticsEnabled") != nil {
            self.hapticsEnabled = UserDefaults.standard.bool(forKey: "genesis.hapticsEnabled")
        } else {
            self.hapticsEnabled = true
        }
        if UserDefaults.standard.object(forKey: "genesis.trackerAutoSync") != nil {
            self.trackerAutoSync = UserDefaults.standard.bool(forKey: "genesis.trackerAutoSync")
        } else {
            self.trackerAutoSync = true
        }
        self.defaultLibraryCategory = UserDefaults.standard.string(forKey: "genesis.defaultLibraryCategory") ?? "All"

        loadAll()

        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--tab"), args.indices.contains(idx + 1) {
            switch args[idx + 1] {
            case "home":
                activeTab = .home
            case "library":
                activeTab = .library
            case "search":
                activeTab = .browse
                browseSubTab = "search"
            case "sources":
                activeTab = .browse
                browseSubTab = "sources"
            case "history":
                activeTab = .history
            case "settings":
                activeTab = .settings
            case "details":
                detailManga = allManga.first
            case "reader":
                readerManga = allManga.first
            default:
                break
            }
        }
    }

    public func loadAll() {
        do {
            allManga = try db.fetchAllManga()
            categories = try db.fetchCategories()
            categoryLinks = try db.fetchCategoryLinks()
            sources = try db.fetchSources()
            sessions = try db.fetchSessions()

            if let cur = detailManga, let refreshed = allManga.first(where: { $0.id == cur.id }) {
                detailManga = refreshed
            }
            if let rCur = readerManga, let refreshed = allManga.first(where: { $0.id == rCur.id }) {
                readerManga = refreshed
            }
        } catch {
            showToast("Database error: \(error.localizedDescription)")
        }
    }

    public func isBlurred(_ manga: MangaRecord) -> Bool {
        manga.isNSFW && nsfwMode == .blur && !peekedNSFWIds.contains(manga.id)
    }

    public func togglePeek(_ mangaId: String) {
        if peekedNSFWIds.contains(mangaId) {
            peekedNSFWIds.remove(mangaId)
        } else {
            peekedNSFWIds.insert(mangaId)
        }
    }

    public func categories(for mangaId: String) -> [String] {
        let catIds = Set(categoryLinks.filter { $0.mangaId == mangaId }.map(\.categoryId))
        return categories.filter { catIds.contains($0.id) }.map(\.name)
    }

    public func chapters(for mangaId: String) -> [ChapterRecord] {
        (try? db.fetchChapters(mangaId: mangaId)) ?? []
    }

    public func openReader(for manga: MangaRecord, chapterNumber: Double? = nil) {
        var target = manga
        if let ch = chapterNumber {
            target.currentChapterNumber = ch
            target.currentPage = 1
        }
        readerManga = target
    }

    public func saveReaderProgress(mangaId: String, chapterNumber: Double, page: Int, totalPages: Int, bookmarked: Bool? = nil) {
        do {
            try db.updateProgress(mangaId: mangaId, chapterNumber: chapterNumber, page: page, totalPages: totalPages, bookmarked: bookmarked)
            if !incognito {
                try db.recordReadingSession(mangaId: mangaId, activeSeconds: 12, pagesRead: 1, chaptersCompleted: page >= totalPages ? 1 : 0)
            }
            loadAll()
        } catch {
            showToast("Failed to save progress.")
        }
    }

    public func createCategory(name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        do {
            try db.createCategory(name: clean)
            loadAll()
            Haptics.success()
            showToast("Created category \"\(clean)\"")
        } catch {
            showToast("Could not create category.")
        }
    }

    public func deleteCategory(id: String) {
        do {
            try db.deleteCategory(id: id)
            loadAll()
        } catch {
            showToast("Could not delete category.")
        }
    }

    public func toggleInLibrary(_ manga: MangaRecord) {
        do {
            try db.setMangaInLibrary(id: manga.id, inLibrary: !manga.inLibrary)
            loadAll()
            Haptics.lightTap()
            showToast(manga.inLibrary ? "Removed from Library" : "Added to Library")
        } catch {
            showToast("Library update failed.")
        }
    }

    public func setCategories(for mangaId: String, categoryIds: [String]) {
        do {
            try db.setMangaCategories(mangaId: mangaId, categoryIds: categoryIds)
            loadAll()
            Haptics.success()
            showToast("Updated library categories")
        } catch {
            showToast("Could not save categories.")
        }
    }

    public func addToLibrary(_ manga: MangaRecord, categoryIds: [String]) {
        do {
            var updated = allManga.first(where: { $0.id == manga.id }) ?? manga
            updated.inLibrary = true
            try db.upsertManga(updated, categoryIds: [])
            try db.setMangaCategories(mangaId: updated.id, categoryIds: categoryIds)
            loadAll()
            Haptics.success()
            showToast("Added \"\(updated.title)\" to Library")
        } catch {
            showToast("Could not add to library.")
        }
    }

    public func readingStatus(for manga: MangaRecord) -> ReadingProgressStatus? {
        let normalizedTitle = manga.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let local = allManga.first(where: { $0.id == manga.id })
            ?? allManga.first(where: {
                !$0.title.isEmpty && $0.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedTitle
            })
            ?? manga
        let chs = chapters(for: local.id)
        return ReadingProgressStatus.evaluate(manga: local, chapters: chs)
    }

    public func setPreferredScanlator(for mangaId: String, scanlator: String) {
        do {
            try db.updatePreferredScanlator(mangaId: mangaId, scanlator: scanlator)
            loadAll()
            showToast("Scanlation group set to \(scanlator)")
        } catch {
            showToast("Could not update scanlation group.")
        }
    }

    public func pinMainSource(_ id: String) {
        do {
            try db.pinMainSource(id: id)
            loadAll()
            Haptics.lightTap()
            if let name = sources.first(where: { $0.id == id })?.name {
                showToast("Pinned \(name) as Main source")
            }
        } catch {
            showToast("Could not update main source.")
        }
    }

    public func addCustomSource(name: String, url: String) {
        let cleanURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanURL.isEmpty else {
            showToast("Enter a repository URL.")
            return
        }
        do {
            let added = try db.addSource(name: name, repoURL: cleanURL)
            loadAll()
            Haptics.success()
            showToast("Added \"\(added.name)\"")
        } catch {
            showToast("Could not add source.")
        }
    }

    public func removeSource(_ id: String) {
        do {
            try db.setSourceInstalled(id: id, installed: false)
            loadAll()
            showToast("Removed source")
        } catch {
            showToast("Could not remove source.")
        }
    }

    public func restoreSource(_ id: String) {
        do {
            try db.setSourceInstalled(id: id, installed: true)
            loadAll()
            showToast("Restored source")
        } catch {
            showToast("Could not restore source.")
        }
    }

    // MARK: - Live Source Browsing & Custom JS Plugins

    public func isLiveManga(_ manga: MangaRecord) -> Bool {
        if let path = manga.localArchivePath, !path.isEmpty { return false }
        if Self.demoMangaIds.contains(manga.id) { return false }
        guard let src = sources.first(where: { $0.id == manga.sourceId }) else { return false }
        return sourceEngine.canFetchLive(source: src)
    }

    public func fetchLiveFeed(
        source: SourceConfigRecord,
        query: String,
        sort: SourceFeedSort,
        status: String? = nil,
        genre: String? = nil
    ) async {
        isLoadingLiveFeed = true
        liveFeedError = nil
        browseCurrentPage = 1
        canLoadMoreBrowse = true
        do {
            let provider = try sourceEngine.provider(for: source)
            let items = try await provider.fetchFeed(
                query: SourceSearchQuery(
                    query: query,
                    page: 1,
                    sort: sort,
                    includeNSFW: nsfwMode != .hide,
                    status: status,
                    genre: genre
                )
            )
            let byID = Dictionary(uniqueKeysWithValues: allManga.map { ($0.id, $0) })
            liveSearchResults = items.map { summary in
                let candidateID = "\(summary.sourceId)::\(summary.id)"
                if let existing = byID[candidateID] {
                    return existing
                }
                return summary.toMangaRecord(inLibrary: false)
            }
            canLoadMoreBrowse = !items.isEmpty
            isLoadingLiveFeed = false
        } catch {
            liveFeedError = error.localizedDescription
            isLoadingLiveFeed = false
            _ = presentWebViewIfVerificationNeeded(error) { [weak self] in
                guard let self else { return }
                Task {
                    await self.fetchLiveFeed(
                        source: source,
                        query: query,
                        sort: sort,
                        status: status,
                        genre: genre
                    )
                }
            }
        }
    }

    public func loadMoreLiveFeed(
        source: SourceConfigRecord,
        query: String,
        sort: SourceFeedSort,
        status: String? = nil,
        genre: String? = nil
    ) async {
        guard !isLoadingMoreLiveFeed, !isLoadingLiveFeed, canLoadMoreBrowse else { return }
        isLoadingMoreLiveFeed = true
        defer { isLoadingMoreLiveFeed = false }
        let nextPage = browseCurrentPage + 1
        do {
            let provider = try sourceEngine.provider(for: source)
            let items = try await provider.fetchFeed(
                query: SourceSearchQuery(
                    query: query,
                    page: nextPage,
                    sort: sort,
                    includeNSFW: nsfwMode != .hide,
                    status: status,
                    genre: genre
                )
            )
            let byID = Dictionary(uniqueKeysWithValues: allManga.map { ($0.id, $0) })
            let existingIds = Set(liveSearchResults.map(\.id))
            let newRecords = items.compactMap { summary -> MangaRecord? in
                let candidateID = "\(summary.sourceId)::\(summary.id)"
                guard !existingIds.contains(candidateID) else { return nil }
                return byID[candidateID] ?? summary.toMangaRecord(inLibrary: false)
            }
            browseCurrentPage = nextPage
            liveSearchResults.append(contentsOf: newRecords)
            canLoadMoreBrowse = !newRecords.isEmpty
        } catch {
            _ = presentWebViewIfVerificationNeeded(error) { [weak self] in
                guard let self else { return }
                Task {
                    await self.loadMoreLiveFeed(
                        source: source,
                        query: query,
                        sort: sort,
                        status: status,
                        genre: genre
                    )
                }
            }
        }
    }

    public func openRemoteManga(_ manga: MangaRecord) {
        chapterLoadError = nil
        if !allManga.contains(where: { $0.id == manga.id }) {
            try? db.upsertManga(manga)
            loadAll()
        }
        detailManga = allManga.first(where: { $0.id == manga.id }) ?? manga
    }

    public func refreshChapters(for manga: MangaRecord) async {
        guard isLiveManga(manga),
              let src = sources.first(where: { $0.id == manga.sourceId })
        else { return }
        isLoadingChapters = true
        chapterLoadError = nil
        defer { isLoadingChapters = false }
        do {
            let provider = try sourceEngine.provider(for: src)
            let remote = try await provider.fetchChapters(mangaUrl: manga.url, mangaId: manga.id)
            if !remote.isEmpty {
                try db.mergeRemoteChapters(mangaId: manga.id, remoteChapters: remote)
                loadAll()
            }
        } catch {
            chapterLoadError = error.localizedDescription
            let prompted = presentWebViewIfVerificationNeeded(error) { [weak self] in
                guard let self else { return }
                Task { await self.refreshChapters(for: manga) }
            }
            if !prompted {
                showToast("Chapter sync failed: \(error.localizedDescription)")
            }
        }
    }

    public func fetchChapterPages(for manga: MangaRecord, chapterNumber: Double) async throws -> [RemotePage] {
        guard let src = sources.first(where: { $0.id == manga.sourceId }) else {
            throw SourceRuntimeError.unsupportedRuntime("Missing source configuration for \(manga.sourceName)")
        }
        let provider = try sourceEngine.provider(for: src)
        let chList = chapters(for: manga.id)
        let match = chList.first(where: { abs($0.chapterNumber - chapterNumber) < 0.001 }) ?? chList.first
        let chURL = match?.url ?? manga.url
        let chID = match?.id ?? "\(manga.id)-ch-\(Int(chapterNumber))"
        return try await provider.fetchPages(chapterUrl: chURL, chapterId: chID)
    }

    public func offlinePageURLs(for chapter: ChapterRecord) -> [URL] {
        guard let relPath = chapter.localFolderPath, !relPath.isEmpty else { return [] }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return downloadManager.downloadedPageURLs(relativeFolderPath: relPath, documentsDirectory: docs)
    }

    public func downloadChapter(_ chapter: ChapterRecord, for manga: MangaRecord) async {
        guard downloadingChapterProgress[chapter.id] == nil else { return }
        guard let src = sources.first(where: { $0.id == manga.sourceId }) else {
            showToast("Missing source for \(manga.sourceName)")
            return
        }
        downloadingChapterProgress[chapter.id] = 0.05
        defer { downloadingChapterProgress.removeValue(forKey: chapter.id) }

        do {
            if !allManga.contains(where: { $0.id == manga.id }) {
                try db.upsertManga(manga)
            }
            let provider = try sourceEngine.provider(for: src)
            let pages = try await provider.fetchPages(chapterUrl: chapter.url, chapterId: chapter.id)
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let chapterId = chapter.id
            let relPath = try await downloadManager.downloadChapter(
                mangaId: manga.id,
                chapterId: chapterId,
                sourceName: manga.sourceName,
                pages: pages,
                documentsDirectory: docs
            ) { [weak self] done, total in
                Task { @MainActor [weak self] in
                    self?.downloadingChapterProgress[chapterId] = Double(done) / Double(max(1, total))
                }
            }
            try db.markChapterDownloaded(chapterId: chapter.id, localFolderPath: relPath, pageCount: pages.count)
            loadAll()
            Haptics.success()
            showToast("Downloaded \(chapter.name)")
        } catch {
            let prompted = presentWebViewIfVerificationNeeded(error) { [weak self] in
                guard let self else { return }
                Task { await self.downloadChapter(chapter, for: manga) }
            }
            if !prompted {
                showToast("Download failed: \(error.localizedDescription)")
            }
        }
    }

    public func downloadChapters(_ targetChapters: [ChapterRecord], for manga: MangaRecord) async {
        let pending = targetChapters.filter { !$0.isDownloaded }
        guard !pending.isEmpty else {
            showToast("All selected chapters are already downloaded")
            return
        }
        for ch in pending {
            await downloadChapter(ch, for: manga)
        }
    }

    public func removeDownloadedChapter(_ chapter: ChapterRecord) {
        if let relPath = chapter.localFolderPath, !relPath.isEmpty {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            try? downloadManager.deleteDownloadedChapter(relativeFolderPath: relPath, documentsDirectory: docs)
        }
        try? db.markChapterDownloaded(chapterId: chapter.id, localFolderPath: nil)
        loadAll()
        Haptics.lightTap()
        showToast("Removed offline copy of \(chapter.name)")
    }

    public func removeAllDownloads(for manga: MangaRecord) {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let downloaded = chapters(for: manga.id).filter(\.isDownloaded)
        for ch in downloaded {
            if let relPath = ch.localFolderPath, !relPath.isEmpty {
                try? downloadManager.deleteDownloadedChapter(relativeFolderPath: relPath, documentsDirectory: docs)
            }
            try? db.markChapterDownloaded(chapterId: ch.id, localFolderPath: nil)
        }
        loadAll()
        Haptics.lightTap()
        showToast("Cleared offline chapters for \(manga.title)")
    }

    public func setChaptersRead(mangaId: String, chapterIds: [String], isRead: Bool) {
        guard !chapterIds.isEmpty else { return }
        do {
            try db.setChaptersRead(mangaId: mangaId, chapterIds: chapterIds, isRead: isRead)
            loadAll()
            Haptics.success()
            showToast("Marked \(chapterIds.count) chapter(s) as \(isRead ? "read" : "unread")")
        } catch {
            showToast("Failed to update chapters.")
        }
    }

    public func selectNextTrendingSource() -> SourceConfigRecord? {
        let eligible = sources
            .filter { $0.isInstalled && !$0.isNSFW && sourceEngine.canFetchLive(source: $0) }
            .sorted { $0.id < $1.id }
        guard !eligible.isEmpty else { return nil }

        let lastId = UserDefaults.standard.string(forKey: lastTrendingSourceKey)
        let nextIndex: Int
        if let lastId, let idx = eligible.firstIndex(where: { $0.id == lastId }) {
            nextIndex = (idx + 1) % eligible.count
        } else {
            nextIndex = 0
        }
        let chosen = eligible[nextIndex]
        UserDefaults.standard.set(chosen.id, forKey: lastTrendingSourceKey)
        return chosen
    }

    public func loadHomeTrendingIfNeeded(force: Bool = false) async {
        if !force && homeTrendingSourceId != nil && !homeTrendingManga.isEmpty {
            return
        }
        guard let src = selectNextTrendingSource() else {
            homeTrendingManga = []
            homeTrendingSourceId = nil
            homeTrendingSourceName = ""
            return
        }
        homeTrendingSourceId = src.id
        homeTrendingSourceName = src.name
        isLoadingHomeTrending = true
        defer { isLoadingHomeTrending = false }
        do {
            let provider = try sourceEngine.provider(for: src)
            let items = try await provider.fetchFeed(
                query: SourceSearchQuery(
                    query: "",
                    page: 1,
                    sort: .popular,
                    includeNSFW: false
                )
            )
            let byID = Dictionary(uniqueKeysWithValues: allManga.map { ($0.id, $0) })
            homeTrendingManga = items.prefix(12).map { summary in
                let candidateID = "\(summary.sourceId)::\(summary.id)"
                return byID[candidateID] ?? summary.toMangaRecord(inLibrary: false)
            }
        } catch {
            homeTrendingManga = []
        }
    }

    public func installRepoFromURL(_ urlString: String, fallbackName: String) async {
        let cleanURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanURL.isEmpty else {
            showToast("Enter a repository or script URL.")
            return
        }

        let lower = cleanURL.lowercased()
        let host = URL(string: cleanURL)?.host?.lowercased() ?? ""
        let isLocalPlaceholder = host.hasSuffix(".example") || host.hasSuffix(".test")

        if !isLocalPlaceholder, let url = URL(string: cleanURL), lower.hasSuffix(".json") {
            do {
                let installed = try await sourceEngine.installSourcesFromRepo(url: url, into: db)
                loadAll()
                Haptics.success()
                showToast("Installed \(installed.count) live source(s)")
                return
            } catch {
                // Fall back to registering endpoint if JSON catalog wasn't reachable
            }
        } else if !isLocalPlaceholder, let url = URL(string: cleanURL), lower.hasSuffix(".js") {
            do {
                var req = URLRequest(url: url, timeoutInterval: 8)
                req.setValue("Genesis-iOS/0.2.0", forHTTPHeaderField: "User-Agent")
                let (data, _) = try await URLSession.shared.data(for: req)
                if let script = String(data: data, encoding: .utf8), !script.isEmpty {
                    let saved = try sourceEngine.installJSPlugin(
                        name: fallbackName,
                        baseUrl: "",
                        scriptBody: script,
                        scriptUrl: cleanURL,
                        into: db
                    )
                    loadAll()
                    Haptics.success()
                    showToast("Installed JS source \"\(saved.name)\"")
                    return
                }
            } catch {
                // Fall through to metadata registration
            }
        }

        addCustomSource(name: fallbackName, url: cleanURL)
    }

    public func importJSSourceFile(from url: URL) {
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }
        do {
            let script = try String(contentsOf: url, encoding: .utf8)
            let saved = try sourceEngine.installJSPlugin(
                name: url.deletingPathExtension().lastPathComponent,
                baseUrl: "",
                scriptBody: script,
                into: db
            )
            loadAll()
            Haptics.success()
            showToast("Installed JS plugin \"\(saved.name)\"")
        } catch {
            showToast("JS import failed: \(error.localizedDescription)")
        }
    }

    public func createCustomJSSource(name: String, baseUrl: String, scriptBody: String, isNSFW: Bool = false) {
        do {
            let saved = try sourceEngine.installJSPlugin(
                name: name,
                baseUrl: baseUrl,
                scriptBody: scriptBody,
                isNSFW: isNSFW,
                into: db
            )
            loadAll()
            Haptics.success()
            showToast("Saved JS source \"\(saved.name)\"")
        } catch {
            showToast("Could not save JS source: \(error.localizedDescription)")
        }
    }

    public func updateCustomJSSource(id: String, name: String, baseUrl: String, scriptBody: String, isNSFW: Bool) {
        let meta = JavaScriptSourceProvider.inspectMetadata(scriptBody: scriptBody)
        let resolvedName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? meta.name
            : name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedBase = baseUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? meta.baseUrl
            : baseUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try db.updateSourceInPlace(
                id: id,
                version: meta.version,
                scriptBody: scriptBody,
                baseUrl: resolvedBase,
                name: resolvedName,
                isNSFW: isNSFW
            )
            loadAll()
            Haptics.success()
            showToast("Updated source script")
        } catch {
            showToast("Could not update script: \(error.localizedDescription)")
        }
    }

    public func checkForSourceUpdates() async {
        isCheckingSourceUpdates = true
        let found = await sourceEngine.checkForUpdates(sources: sources)
        availableSourceUpdates = found
        isCheckingSourceUpdates = false
        if found.isEmpty {
            showToast("All \(sources.filter(\.isInstalled).count) sources are up to date")
        } else {
            Haptics.lightTap()
            showToast("\(found.count) source update(s) available")
        }
    }

    public func updateSource(_ candidate: SourceUpdateCandidate) {
        do {
            _ = try sourceEngine.applyUpdates([candidate], into: db)
            availableSourceUpdates.removeAll { $0.sourceId == candidate.sourceId }
            loadAll()
            Haptics.success()
            showToast("Updated \(candidate.sourceName) to v\(candidate.latestVersion)")
        } catch {
            showToast("Update failed: \(error.localizedDescription)")
        }
    }

    public func updateAllSources() {
        guard !availableSourceUpdates.isEmpty else { return }
        do {
            let count = try sourceEngine.applyUpdates(availableSourceUpdates, into: db)
            availableSourceUpdates = []
            loadAll()
            Haptics.success()
            showToast("Updated \(count) source(s)")
        } catch {
            showToast("Update failed: \(error.localizedDescription)")
        }
    }

    public func openWebsite(_ urlString: String) {
        let normalized = urlString.hasPrefix("http") ? urlString : "https://\(urlString)"
        guard let url = URL(string: normalized) else { return }
        safariItem = WebURLItem(url: url)
    }

    public func openSourceWebView(
        urlString: String,
        sourceName: String,
        isVerificationPrompt: Bool = false,
        onComplete: (@MainActor () -> Void)? = nil
    ) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showToast("No website URL configured for \(sourceName)")
            return
        }
        let normalized = trimmed.hasPrefix("http") ? trimmed : "https://\(trimmed)"
        guard let url = URL(string: normalized) else { return }
        webVerificationRequest = WebVerificationRequest(
            url: url,
            sourceName: sourceName,
            isVerificationPrompt: isVerificationPrompt,
            onComplete: onComplete
        )
    }

    @discardableResult
    public func presentWebViewIfVerificationNeeded(
        _ error: Error,
        onRetry: @escaping @MainActor () -> Void
    ) -> Bool {
        guard case SourceRuntimeError.interactiveVerificationRequired(let url, let sourceName) = error else {
            return false
        }
        webVerificationRequest = WebVerificationRequest(
            url: url,
            sourceName: sourceName,
            isVerificationPrompt: true,
            onComplete: onRetry
        )
        return true
    }

    // MARK: - Backup & Local Archive Imports

    public func handleIncomingFileURL(_ url: URL) {
        let ext = url.pathExtension.lowercased()
        if ext == "cbz" || ext == "zip" {
            importLocalCBZ(from: url)
        } else {
            stageBackupImport(from: url)
        }
    }

    public func stageBackupImport(from url: URL) {
        let secured = url.startAccessingSecurityScopedResource()
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("genesis-import-\(UUID().uuidString)-\(url.lastPathComponent)")
        do {
            if FileManager.default.fileExists(atPath: tempURL.path) {
                try FileManager.default.removeItem(at: tempURL)
            }
            try FileManager.default.copyItem(at: url, to: tempURL)
        } catch {
            if secured { url.stopAccessingSecurityScopedResource() }
            importErrorMessage = "Could not read file: \(error.localizedDescription)"
            showToast("Import error: \(error.localizedDescription)")
            return
        }
        if secured { url.stopAccessingSecurityScopedResource() }

        isImportingBackup = true
        importErrorMessage = nil
        pendingBundle = nil
        pendingPreview = nil
        let database = self.db

        Task.detached(priority: .userInitiated) {
            defer { try? FileManager.default.removeItem(at: tempURL) }
            do {
                let svc = BackupImportService()
                let bundle = try svc.parse(url: tempURL)
                let preview = try svc.previewImport(bundle: bundle, against: database)
                await MainActor.run {
                    self.pendingBundle = bundle
                    self.pendingPreview = preview
                    self.isImportingBackup = false
                }
            } catch {
                await MainActor.run {
                    self.importErrorMessage = error.localizedDescription
                    self.isImportingBackup = false
                    self.showToast("Import error: \(error.localizedDescription)")
                }
            }
        }
    }

    public func applyPendingImport(strategy: MergeStrategy, resolutions: [String: ConflictChoice]) {
        guard let bundle = pendingBundle else { return }
        do {
            let report = try importer.applyImport(bundle: bundle, strategy: strategy, resolutions: resolutions, to: db)
            pendingBundle = nil
            pendingPreview = nil
            loadAll()
            Haptics.success()
            showToast("Imported \(report.titlesAdded) new, \(report.titlesUpdated) merged, \(report.sessionsImported) sessions.")
        } catch {
            showToast("Apply failed: \(error.localizedDescription)")
        }
    }

    public func importLocalCBZ(from url: URL) {
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }

        do {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let localURL = try archiveReader.copyToLocalLibrary(sourceURL: url, documentsDirectory: docs)
            let images = try archiveReader.sortedImageEntries(in: localURL)
            guard !images.isEmpty else {
                showToast("No readable images found in archive.")
                return
            }

            let title = localURL.deletingPathExtension().lastPathComponent
            let mangaId = "local-\(UUID().uuidString.prefix(8))"
            let record = MangaRecord(
                id: mangaId,
                sourceId: "local-cbz",
                sourceName: "Local Manga",
                url: localURL.lastPathComponent,
                title: title,
                author: "Local Archive",
                synopsis: "Imported offline CBZ archive stored in Documents/LocalManga.",
                status: "Completed",
                coverAssetKey: "skyforge",
                isNSFW: false,
                inLibrary: true,
                totalChapters: 1,
                readChapters: 0,
                currentChapterNumber: 1,
                currentPage: 1,
                totalPages: images.count,
                localArchivePath: localURL.path
            )
            let chapter = ChapterRecord(
                id: "\(mangaId)-ch-1",
                mangaId: mangaId,
                url: localURL.lastPathComponent,
                name: "Archive Chapter 1",
                chapterNumber: 1,
                scanlator: "Local CBZ",
                pageCount: images.count
            )
            try db.upsertManga(record, chapters: [chapter], categoryIds: ["cat-reading"])
            loadAll()
            showToast("Imported \"\(title)\" (\(images.count) pages)")
        } catch {
            showToast("CBZ import failed: \(error.localizedDescription)")
        }
    }

    public func clearAllDataAndReseed(seedDemo: Bool) {
        detailManga = nil
        readerManga = nil
        pendingBundle = nil
        pendingPreview = nil
        importErrorMessage = nil
        liveSearchResults = []
        liveFeedError = nil
        peekedNSFWIds = []

        do {
            UserDefaults.standard.set(true, forKey: "genesis.hasSeededOnce")
            if seedDemo {
                try db.clearAllData()
                try db.seedDemoDataIfEmpty()
                Haptics.success()
                showToast("Demo library restored")
            } else {
                try db.clearLibraryData()
                Haptics.success()
                showToast("All library data cleared")
            }
            loadAll()
        } catch {
            showToast("Reset failed: \(error.localizedDescription)")
        }
    }

    public func clearReadingHistory() {
        do {
            try db.clearReadingHistory()
            loadAll()
            Haptics.success()
            showToast("Reading history cleared")
        } catch {
            showToast("Could not clear history: \(error.localizedDescription)")
        }
    }

    public func exportLibraryJSON() -> String {
        struct ExportPayload: Encodable {
            let exportedAt: String
            let libraryCount: Int
            let titles: [MangaRecord]
            let categories: [CategoryRecord]
            let sessions: [ReadingSessionRecord]
        }
        let payload = ExportPayload(
            exportedAt: ISO8601DateFormatter().string(from: Date()),
            libraryCount: libraryManga.count,
            titles: libraryManga,
            categories: categories,
            sessions: sessions
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(payload),
              let json = String(data: data, encoding: .utf8)
        else { return "{}" }
        return json
    }

    public func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(for: .seconds(2.8))
            if self.toastMessage == message {
                self.toastMessage = nil
            }
        }
    }
}
