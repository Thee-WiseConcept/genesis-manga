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
    public let trackerService = TrackerService()
    public let cloudSyncService = CloudSyncService()
    private let oauthCoordinator = TrackerOAuthCoordinator()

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
        didSet {
            UserDefaults.standard.set(nsfwMode.rawValue, forKey: "genesis.nsfwMode")
            browseFilters.sanitizeForNSFW(allowed: nsfwMode != .hide)
        }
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
    public var autoDeleteReadDownloads: Bool {
        didSet { UserDefaults.standard.set(autoDeleteReadDownloads, forKey: "genesis.autoDeleteReadDownloads") }
    }
    public var autoCheckLibraryUpdates: Bool {
        didSet { UserDefaults.standard.set(autoCheckLibraryUpdates, forKey: "genesis.autoCheckLibraryUpdates") }
    }
    public var doublePageInLandscape: Bool {
        didSet { UserDefaults.standard.set(doublePageInLandscape, forKey: "genesis.doublePageInLandscape") }
    }
    public var volumeKeyNavigation: Bool {
        didSet { UserDefaults.standard.set(volumeKeyNavigation, forKey: "genesis.volumeKeyNavigation") }
    }
    public var aniListToken: String {
        didSet { UserDefaults.standard.set(aniListToken, forKey: "genesis.tracker.anilist.token") }
    }
    public var aniListUsername: String {
        didSet { UserDefaults.standard.set(aniListUsername, forKey: "genesis.tracker.anilist.username") }
    }
    public var malToken: String {
        didSet { UserDefaults.standard.set(malToken, forKey: "genesis.tracker.mal.token") }
    }
    public var malUsername: String {
        didSet { UserDefaults.standard.set(malUsername, forKey: "genesis.tracker.mal.username") }
    }
    public var aniListClientId: String {
        didSet { UserDefaults.standard.set(aniListClientId, forKey: "genesis.tracker.anilist.clientId") }
    }
    public var malClientId: String {
        didSet { UserDefaults.standard.set(malClientId, forKey: "genesis.tracker.mal.clientId") }
    }
    public var malRefreshToken: String {
        didSet { UserDefaults.standard.set(malRefreshToken, forKey: "genesis.tracker.mal.refreshToken") }
    }
    public var malTokenExpiresAt: Double {
        didSet { UserDefaults.standard.set(malTokenExpiresAt, forKey: "genesis.tracker.mal.expiresAt") }
    }
    public var backgroundRefreshEnabled: Bool {
        didSet { UserDefaults.standard.set(backgroundRefreshEnabled, forKey: "genesis.backgroundRefreshEnabled") }
    }
    public var newChapterNotificationsEnabled: Bool {
        didSet { UserDefaults.standard.set(newChapterNotificationsEnabled, forKey: "genesis.newChapterNotifications") }
    }
    public var webDAVURL: String {
        didSet { UserDefaults.standard.set(webDAVURL, forKey: "genesis.sync.webdav.url") }
    }
    public var webDAVUsername: String {
        didSet { UserDefaults.standard.set(webDAVUsername, forKey: "genesis.sync.webdav.user") }
    }
    public var webDAVPassword: String {
        didSet { UserDefaults.standard.set(webDAVPassword, forKey: "genesis.sync.webdav.pass") }
    }
    public var cloudAutoSyncOnLaunch: Bool {
        didSet { UserDefaults.standard.set(cloudAutoSyncOnLaunch, forKey: "genesis.sync.autoOnLaunch") }
    }
    public var lastCloudSyncLabel: String {
        didSet { UserDefaults.standard.set(lastCloudSyncLabel, forKey: "genesis.sync.lastLabel") }
    }
    public var isSyncingCloud: Bool = false
    public var readerCropBorders: Bool = false
    public var readerAutoScroll: Bool = false

    // Experimental In-App Manga Translation
    public var readerTranslationMode: MangaTranslationMode {
        didSet { UserDefaults.standard.set(readerTranslationMode.rawValue, forKey: "genesis.translation.mode") }
    }
    public var translationEngine: MangaTranslationEngine {
        didSet {
            UserDefaults.standard.set(translationEngine.rawValue, forKey: "genesis.translation.engine")
            let trimmed = translationAPIModel.trimmingCharacters(in: .whitespacesAndNewlines)
            let knownDefaults: Set<String> = ["gemini-2.5-flash", "claude-haiku-4-5", "gpt-4o-mini"]
            if !translationEngine.defaultModel.isEmpty && (trimmed.isEmpty || knownDefaults.contains(trimmed)) {
                translationAPIModel = translationEngine.defaultModel
            }
        }
    }
    public var translationSourceLanguage: MangaSourceLanguage {
        didSet { UserDefaults.standard.set(translationSourceLanguage.rawValue, forKey: "genesis.translation.sourceLang") }
    }
    public var translationAPIKey: String {
        didSet { UserDefaults.standard.set(translationAPIKey, forKey: "genesis.translation.apiKey") }
    }
    public var translationAPIEndpoint: String {
        didSet { UserDefaults.standard.set(translationAPIEndpoint, forKey: "genesis.translation.apiEndpoint") }
    }
    public var translationAPIModel: String {
        didSet { UserDefaults.standard.set(translationAPIModel, forKey: "genesis.translation.apiModel") }
    }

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
    public var browseFilters: SearchFilterState = SearchFilterState()
    public var sourceFilterSchemas: [String: SourceFilterSchema] = [:]
    public var isLoadingFilterSchema: Bool = false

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

    // All-Sources Global Search
    public var globalSearchResults: [MangaRecord] = []
    public var isSearchingAllSources: Bool = false
    public var globalSearchStatusText: String = ""
    public var globalSearchLastQuery: String = ""
    public var globalSearchFailedSources: [String] = []
    private var globalSearchTask: Task<Void, Never>?

    // Background Updates, Download Queue, Source Health & Trackers
    public struct RecentChapterDrop: Identifiable, Hashable {
        public var id: String { chapter.id }
        public let manga: MangaRecord
        public let chapter: ChapterRecord
    }
    public var isUpdatingLibrary: Bool = false
    public var libraryUpdateStatusText: String = ""
    public var isDownloadsPaused: Bool = false
    public var queuedDownloadLabels: [String: String] = [:]
    private var activeDownloadTask: Task<Void, Never>?
    public var sourceHealthReports: [String: SourceHealthReport] = [:]
    public var isCheckingSourceHealth: Bool = false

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
        self.autoDeleteReadDownloads = UserDefaults.standard.bool(forKey: "genesis.autoDeleteReadDownloads")
        self.autoCheckLibraryUpdates = UserDefaults.standard.bool(forKey: "genesis.autoCheckLibraryUpdates")
        if UserDefaults.standard.object(forKey: "genesis.doublePageInLandscape") != nil {
            self.doublePageInLandscape = UserDefaults.standard.bool(forKey: "genesis.doublePageInLandscape")
        } else {
            self.doublePageInLandscape = true
        }
        self.volumeKeyNavigation = UserDefaults.standard.bool(forKey: "genesis.volumeKeyNavigation")
        self.aniListToken = UserDefaults.standard.string(forKey: "genesis.tracker.anilist.token") ?? ""
        self.aniListUsername = UserDefaults.standard.string(forKey: "genesis.tracker.anilist.username") ?? ""
        self.malToken = UserDefaults.standard.string(forKey: "genesis.tracker.mal.token") ?? ""
        self.malUsername = UserDefaults.standard.string(forKey: "genesis.tracker.mal.username") ?? ""
        self.aniListClientId = UserDefaults.standard.string(forKey: "genesis.tracker.anilist.clientId") ?? ""
        self.malClientId = UserDefaults.standard.string(forKey: "genesis.tracker.mal.clientId") ?? ""
        self.malRefreshToken = UserDefaults.standard.string(forKey: "genesis.tracker.mal.refreshToken") ?? ""
        self.malTokenExpiresAt = UserDefaults.standard.double(forKey: "genesis.tracker.mal.expiresAt")
        if UserDefaults.standard.object(forKey: "genesis.backgroundRefreshEnabled") != nil {
            self.backgroundRefreshEnabled = UserDefaults.standard.bool(forKey: "genesis.backgroundRefreshEnabled")
        } else {
            self.backgroundRefreshEnabled = true
        }
        self.newChapterNotificationsEnabled = UserDefaults.standard.bool(forKey: "genesis.newChapterNotifications")
        self.webDAVURL = UserDefaults.standard.string(forKey: "genesis.sync.webdav.url") ?? ""
        self.webDAVUsername = UserDefaults.standard.string(forKey: "genesis.sync.webdav.user") ?? ""
        self.webDAVPassword = UserDefaults.standard.string(forKey: "genesis.sync.webdav.pass") ?? ""
        self.cloudAutoSyncOnLaunch = UserDefaults.standard.bool(forKey: "genesis.sync.autoOnLaunch")
        self.lastCloudSyncLabel = UserDefaults.standard.string(forKey: "genesis.sync.lastLabel") ?? ""

        self.readerTranslationMode = MangaTranslationMode(rawValue: UserDefaults.standard.string(forKey: "genesis.translation.mode") ?? "") ?? .off
        self.translationEngine = MangaTranslationEngine(rawValue: UserDefaults.standard.string(forKey: "genesis.translation.engine") ?? "") ?? .appleOnDevice
        self.translationSourceLanguage = MangaSourceLanguage(rawValue: UserDefaults.standard.string(forKey: "genesis.translation.sourceLang") ?? "") ?? .japanese
        self.translationAPIKey = UserDefaults.standard.string(forKey: "genesis.translation.apiKey") ?? ""
        let savedEndpoint = UserDefaults.standard.string(forKey: "genesis.translation.apiEndpoint") ?? ""
        self.translationAPIEndpoint = savedEndpoint.isEmpty ? "https://api.openai.com/v1" : savedEndpoint
        let savedModel = UserDefaults.standard.string(forKey: "genesis.translation.apiModel") ?? ""
        self.translationAPIModel = savedModel.isEmpty ? "gemini-2.5-flash" : savedModel

        loadAll()

        CoverImageCache.shared.authHeaderProvider = { [weak self] sourceId in
            guard let self,
                  let src = self.sources.first(where: { $0.id == sourceId }) else {
                return [:]
            }
            return SourceHTTP.authHeaders(for: src)
        }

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
            if page >= totalPages {
                if autoDeleteReadDownloads,
                   let ch = chapters(for: mangaId).first(where: { abs($0.chapterNumber - chapterNumber) < 0.001 }),
                   ch.isDownloaded {
                    if let relPath = ch.localFolderPath, !relPath.isEmpty {
                        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                        try? downloadManager.deleteDownloadedChapter(relativeFolderPath: relPath, documentsDirectory: docs)
                    }
                    try? db.markChapterDownloaded(chapterId: ch.id, localFolderPath: nil)
                }
                if trackerAutoSync {
                    Task { [weak self] in
                        await self?.syncTrackersIfLinked(mangaId: mangaId, chapterNumber: chapterNumber)
                    }
                }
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
            var activeFilters = browseFilters
            activeFilters.sanitizeForNSFW(allowed: nsfwMode != .hide)
            let caps = SearchFilterCatalog.capabilities(for: source)
            let allowNSFW = nsfwMode != .hide

            let provider = try sourceEngine.provider(for: source)
            let tagValueMap = sourceFilterSchemas[source.id]?.valueByLowerName ?? [:]
            let items = try await provider.fetchFeed(
                query: SourceSearchQuery(
                    query: query,
                    page: 1,
                    sort: sort,
                    includeNSFW: allowNSFW,
                    status: status,
                    genre: genre,
                    filters: activeFilters,
                    tagValueMap: tagValueMap
                )
            )
            let byID = Dictionary(uniqueKeysWithValues: allManga.map { ($0.id, $0) })
            let mapped = items.map { summary in
                let candidateID = "\(summary.sourceId)::\(summary.id)"
                if let existing = byID[candidateID] {
                    return existing
                }
                return summary.toMangaRecord(inLibrary: false)
            }
            liveSearchResults = activeFilters.isDefault
                ? mapped
                : mapped.filter {
                    activeFilters.matches(
                        manga: $0,
                        allowNSFW: allowNSFW,
                        enforceUnknownMetadata: false
                    ) || (caps.supportsNativeTags && caps.supportsNativeType)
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

    public func loadFilterSchema(for source: SourceConfigRecord, forceRefresh: Bool = false) async {
        isLoadingFilterSchema = true
        defer { isLoadingFilterSchema = false }
        if let schema = await sourceEngine.fetchFilterSchema(for: source, forceRefresh: forceRefresh) {
            sourceFilterSchemas[source.id] = schema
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
            var activeFilters = browseFilters
            activeFilters.sanitizeForNSFW(allowed: nsfwMode != .hide)
            let provider = try sourceEngine.provider(for: source)
            let tagValueMap = sourceFilterSchemas[source.id]?.valueByLowerName ?? [:]
            let items = try await provider.fetchFeed(
                query: SourceSearchQuery(
                    query: query,
                    page: nextPage,
                    sort: sort,
                    includeNSFW: nsfwMode != .hide,
                    status: status,
                    genre: genre,
                    filters: activeFilters,
                    tagValueMap: tagValueMap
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

    public func cancelGlobalSearch() {
        globalSearchTask?.cancel()
        globalSearchTask = nil
        isSearchingAllSources = false
        if !globalSearchLastQuery.isEmpty {
            globalSearchStatusText = "Cancelled · \(globalSearchResults.count) match\(globalSearchResults.count == 1 ? "" : "es") shown"
        }
    }

    public func searchAllLiveSources(
        query: String,
        sort: SourceFeedSort = .popular,
        status: String? = nil,
        genre: String? = nil
    ) {
        globalSearchTask?.cancel()
        globalSearchTask = nil

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var activeFilters = browseFilters
        activeFilters.sanitizeForNSFW(allowed: nsfwMode != .hide)

        guard !trimmed.isEmpty || !activeFilters.isDefault else {
            isSearchingAllSources = false
            globalSearchResults = []
            globalSearchLastQuery = ""
            globalSearchStatusText = ""
            globalSearchFailedSources = []
            return
        }

        let includeNSFW = nsfwMode != .hide
        let eligible = sources.filter {
            $0.isInstalled && sourceEngine.canFetchLive(source: $0) && (includeNSFW || !$0.isNSFW)
        }

        guard !eligible.isEmpty else {
            isSearchingAllSources = false
            globalSearchResults = []
            globalSearchLastQuery = trimmed.isEmpty ? "Filtered" : trimmed
            globalSearchFailedSources = []
            globalSearchStatusText = "No live sources installed"
            return
        }

        let stFilter = (status == "Any" || status?.isEmpty == true) ? nil : status
        let gFilter = genre?.isEmpty == true ? nil : genre
        let engine = self.sourceEngine
        let totalSources = eligible.count
        let frozenFilters = activeFilters
        let schemaSnapshot = self.sourceFilterSchemas

        isSearchingAllSources = true
        globalSearchLastQuery = trimmed.isEmpty ? "Filtered Search" : trimmed
        globalSearchResults = []
        globalSearchFailedSources = []
        globalSearchStatusText = "Searching \(totalSources) sources (0/\(totalSources))..."

        globalSearchTask = Task { @MainActor [weak self] in
            guard let self else { return }
            var completed = 0
            var failedNames: [String] = []
            var mergedById: [String: MangaRecord] = [:]
            let localById = Dictionary(uniqueKeysWithValues: self.allManga.map { ($0.id, $0) })

            await withTaskGroup(of: (String, [MangaRecord], Bool).self) { group in
                for src in eligible {
                    let tagValueMap = schemaSnapshot[src.id]?.valueByLowerName ?? [:]
                    group.addTask {
                        do {
                            let provider = try engine.provider(for: src)
                            let items = try await provider.fetchFeed(
                                query: SourceSearchQuery(
                                    query: trimmed,
                                    page: 1,
                                    sort: sort,
                                    includeNSFW: includeNSFW,
                                    status: stFilter,
                                    genre: gFilter,
                                    filters: frozenFilters,
                                    tagValueMap: tagValueMap
                                )
                            )
                            let mapped = items.map { summary in
                                summary.toMangaRecord(inLibrary: false)
                            }
                            let refined = frozenFilters.isDefault
                                ? mapped
                                : mapped.filter { frozenFilters.matches(manga: $0, allowNSFW: includeNSFW) }
                            return (src.name, refined, false)
                        } catch {
                            return (src.name, [], true)
                        }
                    }
                }

                for await (srcName, batch, failed) in group {
                    if Task.isCancelled { break }
                    completed += 1
                    if failed {
                        failedNames.append(srcName)
                    }
                    for rec in batch {
                        let resolved = localById[rec.id] ?? rec
                        if mergedById[resolved.id] == nil {
                            mergedById[resolved.id] = resolved
                        }
                    }
                    self.globalSearchResults = mergedById.values.sorted { a, b in
                        if !trimmed.isEmpty {
                            let sa = TitleSimilarity.score(query: trimmed, candidate: a.title)
                            let sb = TitleSimilarity.score(query: trimmed, candidate: b.title)
                            if abs(sa - sb) > 0.01 { return sa > sb }
                        }
                        if frozenFilters.sortBy == .titleAsc {
                            return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
                        }
                        return a.title < b.title
                    }
                    self.globalSearchStatusText = "Searching \(totalSources) sources (\(completed)/\(totalSources))..."
                }
            }

            guard !Task.isCancelled else { return }
            self.isSearchingAllSources = false
            self.globalSearchFailedSources = failedNames
            let count = self.globalSearchResults.count
            self.globalSearchStatusText = "Searched \(totalSources) sources · \(count) match\(count == 1 ? "" : "es")"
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
            queuedDownloadLabels[ch.id] = "\(manga.title) · \(ch.name)"
        }
        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                for ch in pending {
                    self.queuedDownloadLabels.removeValue(forKey: ch.id)
                }
                self.activeDownloadTask = nil
            }
            for ch in pending {
                while self.isDownloadsPaused && !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(350))
                }
                if Task.isCancelled { break }
                await self.downloadChapter(ch, for: manga)
                self.queuedDownloadLabels.removeValue(forKey: ch.id)
            }
        }
        activeDownloadTask = task
        await task.value
    }

    public func pauseOrResumeDownloads() {
        isDownloadsPaused.toggle()
        Haptics.lightTap()
        showToast(isDownloadsPaused ? "Download queue paused" : "Download queue resumed")
    }

    public func cancelAllDownloads() {
        activeDownloadTask?.cancel()
        activeDownloadTask = nil
        isDownloadsPaused = false
        queuedDownloadLabels.removeAll()
        downloadingChapterProgress.removeAll()
        Haptics.lightTap()
        showToast("Cancelled download queue")
    }

    public func totalOfflineStorageBytes() -> Int64 {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return downloadManager.totalOfflineStorageBytes(documentsDirectory: docs)
    }

    public func offlineMangaStorageBreakdown() -> [(manga: MangaRecord, downloadedChapters: Int, bytes: Int64)] {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        var rows: [(manga: MangaRecord, downloadedChapters: Int, bytes: Int64)] = []
        for manga in allManga {
            let dlCount = chapters(for: manga.id).filter(\.isDownloaded).count
            let bytes = downloadManager.perMangaStorageBytes(mangaId: manga.id, documentsDirectory: docs)
            if dlCount > 0 || bytes > 0 {
                rows.append((manga, dlCount, bytes))
            }
        }
        return rows.sorted { $0.bytes > $1.bytes }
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
            if isRead && autoDeleteReadDownloads {
                let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let idSet = Set(chapterIds)
                for ch in chapters(for: mangaId) where idSet.contains(ch.id) && ch.isDownloaded {
                    if let relPath = ch.localFolderPath, !relPath.isEmpty {
                        try? downloadManager.deleteDownloadedChapter(relativeFolderPath: relPath, documentsDirectory: docs)
                    }
                    try? db.markChapterDownloaded(chapterId: ch.id, localFolderPath: nil)
                }
            }
            if isRead && trackerAutoSync {
                let maxCh = chapters(for: mangaId)
                    .filter { chapterIds.contains($0.id) }
                    .map(\.chapterNumber)
                    .max() ?? 0
                if maxCh > 0 {
                    Task { [weak self] in
                        await self?.syncTrackersIfLinked(mangaId: mangaId, chapterNumber: maxCh)
                    }
                }
            }
            loadAll()
            Haptics.success()
            showToast("Marked \(chapterIds.count) chapter(s) as \(isRead ? "read" : "unread")")
        } catch {
            showToast("Failed to update chapters.")
        }
    }

    // MARK: - Background Updates, Source Health, Migration & Trackers

    public var recentChapterDrops: [RecentChapterDrop] {
        var drops: [RecentChapterDrop] = []
        for manga in libraryManga {
            let unread = chapters(for: manga.id).filter { !$0.isRead }
            for ch in unread.prefix(3) {
                drops.append(RecentChapterDrop(manga: manga, chapter: ch))
            }
        }
        return drops.sorted { $0.chapter.uploadedAt > $1.chapter.uploadedAt }
    }

    public func checkLibraryUpdates(silent: Bool = false) async {
        guard !isUpdatingLibrary else { return }
        let liveTitles = libraryManga.filter { isLiveManga($0) }
        guard !liveTitles.isEmpty else {
            libraryUpdateStatusText = "No live library titles to refresh"
            if !silent {
                showToast("Add live manga to Library to check updates")
            }
            return
        }
        isUpdatingLibrary = true
        defer { isUpdatingLibrary = false }
        var newDropsCount = 0
        var updatedTitles: [String] = []
        for (idx, item) in liveTitles.enumerated() {
            libraryUpdateStatusText = "Checking \(idx + 1)/\(liveTitles.count): \(item.title)..."
            let before = chapters(for: item.id).count
            guard let src = sources.first(where: { $0.id == item.sourceId }),
                  let provider = try? sourceEngine.provider(for: src),
                  let remote = try? await provider.fetchChapters(mangaUrl: item.url, mangaId: item.id),
                  !remote.isEmpty else {
                continue
            }
            try? db.mergeRemoteChapters(mangaId: item.id, remoteChapters: remote)
            let after = chapters(for: item.id).count
            if after > before {
                newDropsCount += (after - before)
                updatedTitles.append(item.title)
            }
        }
        loadAll()
        libraryUpdateStatusText = newDropsCount > 0
            ? "Found \(newDropsCount) new chapter(s)"
            : "Library up to date"
        if newDropsCount > 0 && newChapterNotificationsEnabled {
            BackgroundRefreshManager.shared.postNewChaptersNotification(
                count: newDropsCount,
                titles: updatedTitles
            )
        }
        if !silent {
            Haptics.success()
            showToast(libraryUpdateStatusText)
        }
    }

    public func performBackgroundLibraryRefresh() async -> Int {
        let beforeUnread = libraryManga.reduce(0) { $0 + $1.unreadCount }
        await checkLibraryUpdates(silent: true)
        let afterUnread = libraryManga.reduce(0) { $0 + $1.unreadCount }
        return max(0, afterUnread - beforeUnread)
    }

    public func setNotificationsEnabled(_ enabled: Bool) async {
        if enabled {
            let granted = await BackgroundRefreshManager.shared.requestNotificationPermission()
            newChapterNotificationsEnabled = granted
            showToast(granted ? "Chapter notifications enabled" : "Allow notifications in iOS Settings")
        } else {
            newChapterNotificationsEnabled = false
        }
    }

    public func checkAllSourcesHealth() async {
        guard !isCheckingSourceHealth else { return }
        isCheckingSourceHealth = true
        defer { isCheckingSourceHealth = false }
        let installed = sources.filter(\.isInstalled)
        for src in installed {
            let report = await sourceEngine.checkSourceHealth(source: src)
            sourceHealthReports[src.id] = report
        }
        let healthyCount = installed.filter { sourceHealthReports[$0.id]?.state == .healthy }.count
        Haptics.lightTap()
        showToast("Checked \(installed.count) source(s): \(healthyCount) healthy")
    }

    public func checkSingleSourceHealth(_ source: SourceConfigRecord) async {
        let report = await sourceEngine.checkSourceHealth(source: source)
        sourceHealthReports[source.id] = report
        showToast("\(source.name): \(report.detail)")
    }

    public func searchMigrationCandidates(
        for manga: MangaRecord,
        customQuery: String? = nil,
        useAlternateTitles: Bool = true,
        targetSourceId: String? = nil
    ) async -> (candidates: [MigrationCandidate], alternateTitlesUsed: [String]) {
        let baseQuery = (customQuery ?? manga.title).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !baseQuery.isEmpty else { return ([], []) }

        let targets = sources.filter { src in
            guard src.isInstalled, src.id != manga.sourceId, sourceEngine.canFetchLive(source: src) else {
                return false
            }
            if let targetSourceId, !targetSourceId.isEmpty {
                return src.id == targetSourceId
            }
            return true
        }
        guard !targets.isEmpty else { return ([], []) }

        let altTitles = useAlternateTitles ? await trackerService.fetchAlternateTitles(for: baseQuery) : []
        let engine = self.sourceEngine
        let allowNSFW = self.nsfwMode != .hide

        var collected: [MigrationCandidate] = await withTaskGroup(of: [MigrationCandidate].self) { group in
            for src in targets {
                group.addTask {
                    guard let provider = try? engine.provider(for: src) else { return [] }
                    var matchedQuery = baseQuery
                    var feed = (try? await provider.fetchFeed(
                        query: SourceSearchQuery(
                            query: baseQuery,
                            page: 1,
                            sort: .popular,
                            includeNSFW: allowNSFW
                        )
                    )) ?? []

                    if feed.isEmpty {
                        for alt in altTitles.prefix(2) {
                            let altFeed = (try? await provider.fetchFeed(
                                query: SourceSearchQuery(
                                    query: alt,
                                    page: 1,
                                    sort: .popular,
                                    includeNSFW: allowNSFW
                                )
                            )) ?? []
                            if !altFeed.isEmpty {
                                feed = altFeed
                                matchedQuery = alt
                                break
                            }
                        }
                    }

                    let scored = feed.map { item -> MigrationCandidate in
                        let rec = item.toMangaRecord(inLibrary: false)
                        let s1 = TitleSimilarity.score(query: baseQuery, candidate: rec.title)
                        let s2 = TitleSimilarity.score(query: matchedQuery, candidate: rec.title)
                        return MigrationCandidate(
                            manga: rec,
                            matchScore: max(s1, s2),
                            matchedQuery: matchedQuery
                        )
                    }
                    .sorted { $0.matchScore > $1.matchScore }

                    return Array(scored.prefix(3))
                }
            }

            var merged: [MigrationCandidate] = []
            for await batch in group {
                merged.append(contentsOf: batch)
            }
            return merged
        }

        // Deduplicate by manga ID while preserving highest score
        var bestById: [String: MigrationCandidate] = [:]
        for cand in collected {
            if let existing = bestById[cand.id] {
                if cand.matchScore > existing.matchScore {
                    bestById[cand.id] = cand
                }
            } else {
                bestById[cand.id] = cand
            }
        }
        collected = bestById.values.sorted {
            if abs($0.matchScore - $1.matchScore) > 0.01 {
                return $0.matchScore > $1.matchScore
            }
            return $0.manga.title < $1.manga.title
        }

        // Pre-fetch chapter counts in parallel for top 8 candidates
        let sourceById = Dictionary(uniqueKeysWithValues: targets.map { ($0.id, $0) })
        let previewLimit = min(8, collected.count)
        let chapterPreviews: [(Int, Int?, Double?)] = await withTaskGroup(of: (Int, Int?, Double?).self) { group in
            for idx in 0..<previewLimit {
                let cand = collected[idx]
                guard let src = sourceById[cand.manga.sourceId] else { continue }
                group.addTask {
                    guard let provider = try? engine.provider(for: src),
                          let chs = try? await provider.fetchChapters(mangaUrl: cand.manga.url, mangaId: cand.manga.id) else {
                        return (idx, nil, nil)
                    }
                    return (idx, chs.count, chs.map(\.chapterNumber).max())
                }
            }
            var out: [(Int, Int?, Double?)] = []
            for await row in group {
                out.append(row)
            }
            return out
        }

        for (idx, count, latest) in chapterPreviews where collected.indices.contains(idx) {
            collected[idx].chapterCount = count
            collected[idx].latestChapterNumber = latest
        }

        return (collected, altTitles)
    }

    @discardableResult
    public func migrateManga(from sourceManga: MangaRecord, to targetManga: MangaRecord, removeOld: Bool) -> MangaRecord? {
        do {
            let migrated = try db.migrateManga(from: sourceManga.id, to: targetManga, removeSource: removeOld)
            loadAll()
            detailManga = allManga.first(where: { $0.id == migrated.id }) ?? migrated
            Haptics.success()
            showToast("Migrated \"\(migrated.title)\" to \(migrated.sourceName)")
            if isLiveManga(migrated) {
                Task { [weak self] in
                    guard let self else { return }
                    await self.refreshChapters(for: migrated)
                    let readIds = self.chapters(for: migrated.id)
                        .filter { $0.chapterNumber <= migrated.currentChapterNumber }
                        .map(\.id)
                    if !readIds.isEmpty {
                        try? self.db.setChaptersRead(mangaId: migrated.id, chapterIds: readIds, isRead: true)
                        self.loadAll()
                    }
                }
            }
            return migrated
        } catch {
            showToast("Migration failed: \(error.localizedDescription)")
            return nil
        }
    }

    public func trackerLinks(for mangaId: String) -> [TrackerLinkRecord] {
        (try? db.fetchTrackerLinks(mangaId: mangaId)) ?? []
    }

    public func connectAniList(token: String) async {
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let profile = try await trackerService.verifyAniListToken(clean)
            aniListToken = clean
            aniListUsername = profile.username
            Haptics.success()
            showToast("Connected AniList as \(profile.username)")
        } catch {
            showToast("AniList error: \(error.localizedDescription)")
        }
    }

    public func disconnectAniList() {
        aniListToken = ""
        aniListUsername = ""
        showToast("Disconnected AniList")
    }

    public func connectMAL(token: String) async {
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let profile = try await trackerService.verifyMALToken(clean)
            malToken = clean
            malUsername = profile.username
            Haptics.success()
            showToast("Connected MyAnimeList as \(profile.username)")
        } catch {
            showToast("MyAnimeList error: \(error.localizedDescription)")
        }
    }

    public func disconnectMAL() {
        malToken = ""
        malRefreshToken = ""
        malTokenExpiresAt = 0
        malUsername = ""
        showToast("Disconnected MyAnimeList")
    }

    public func signInAniListOAuth() async {
        let clientId = aniListClientId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clientId.isEmpty,
              let authURL = TrackerService.buildAniListAuthorizeURL(clientId: clientId) else {
            showToast("Enter your AniList App Client ID first (Redirect URI: genesis://oauth/anilist)")
            return
        }
        do {
            let callbackURL = try await oauthCoordinator.authenticate(url: authURL, callbackScheme: "genesis")
            guard let token = TrackerService.parseAniListCallbackToken(from: callbackURL) else {
                showToast("AniList callback did not include an access token.")
                return
            }
            await connectAniList(token: token)
        } catch {
            showToast("AniList OAuth cancelled or failed: \(error.localizedDescription)")
        }
    }

    public func signInMALOAuth() async {
        let clientId = malClientId.trimmingCharacters(in: .whitespacesAndNewlines)
        let verifier = TrackerService.generatePKCEVerifier()
        guard !clientId.isEmpty,
              let authURL = TrackerService.buildMALAuthorizeURL(clientId: clientId, codeChallenge: verifier) else {
            showToast("Enter your MyAnimeList Client ID first (Redirect URI: genesis://oauth/mal)")
            return
        }
        do {
            let callbackURL = try await oauthCoordinator.authenticate(url: authURL, callbackScheme: "genesis")
            guard let code = TrackerService.parseMALCallbackCode(from: callbackURL) else {
                showToast("MyAnimeList callback did not include an authorization code.")
                return
            }
            let tokens = try await trackerService.exchangeMALCode(
                clientId: clientId,
                code: code,
                codeVerifier: verifier
            )
            malRefreshToken = tokens.refreshToken
            malTokenExpiresAt = Date().timeIntervalSince1970 + Double(tokens.expiresIn)
            await connectMAL(token: tokens.accessToken)
        } catch {
            showToast("MyAnimeList OAuth error: \(error.localizedDescription)")
        }
    }

    public func refreshMALTokenIfNeeded(force: Bool = false) async {
        let refresh = malRefreshToken.trimmingCharacters(in: .whitespacesAndNewlines)
        let clientId = malClientId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !refresh.isEmpty, !clientId.isEmpty else { return }
        if !force && malTokenExpiresAt > 0 && Date().timeIntervalSince1970 < malTokenExpiresAt - 3600 {
            return
        }
        do {
            let tokens = try await trackerService.refreshMALToken(clientId: clientId, refreshToken: refresh)
            malToken = tokens.accessToken
            malRefreshToken = tokens.refreshToken
            malTokenExpiresAt = Date().timeIntervalSince1970 + Double(tokens.expiresIn)
            if force {
                Haptics.success()
                showToast("Refreshed MyAnimeList session")
            }
        } catch {
            if force {
                showToast("MAL refresh failed: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Custom Cover Art & Multi-Cover Lookup

    public func fetchAvailableCovers(for manga: MangaRecord) async -> [CoverArtOption] {
        var options: [CoverArtOption] = []
        var seenUrls: Set<String> = []

        func appendUnique(_ opt: CoverArtOption) {
            let clean = opt.imageUrl.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty, !seenUrls.contains(clean) else { return }
            seenUrls.insert(clean)
            options.append(opt)
        }

        if !manga.coverUrl.isEmpty {
            appendUnique(
                CoverArtOption(
                    id: "default-\(manga.id)",
                    imageUrl: manga.coverUrl,
                    label: "Default (\(manga.sourceName))",
                    referer: manga.siteUrl
                )
            )
        }

        if let src = sources.first(where: { $0.id == manga.sourceId }),
           let provider = try? sourceEngine.provider(for: src) {
            let sourceCovers = await provider.fetchAvailableCovers(mangaUrl: manga.url, mangaId: manga.id)
            for cov in sourceCovers {
                appendUnique(cov)
            }
        }

        let aniListCovers = await trackerService.fetchAniListCoverArt(for: manga.title)
        for cov in aniListCovers {
            appendUnique(cov)
        }

        return options
    }

    public func setCustomCoverImageData(_ data: Data, for manga: MangaRecord) {
        do {
            let filename = try CoverImageCache.shared.saveCustomCoverData(data, mangaId: manga.id)
            CoverImageCache.shared.deleteCustomCoverIfLocal(manga.customCoverPath)
            if !allManga.contains(where: { $0.id == manga.id }) {
                try db.upsertManga(manga)
            }
            try db.updateCustomCover(mangaId: manga.id, customCoverPath: filename)
            loadAll()
            Haptics.success()
            showToast("Updated cover art for \(manga.title)")
        } catch {
            showToast("Could not set cover: \(error.localizedDescription)")
        }
    }

    public func setCustomCoverURL(_ urlString: String, for manga: MangaRecord) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            showToast("Enter a valid http/https image URL")
            return
        }
        do {
            CoverImageCache.shared.deleteCustomCoverIfLocal(manga.customCoverPath)
            if !allManga.contains(where: { $0.id == manga.id }) {
                try db.upsertManga(manga)
            }
            try db.updateCustomCover(mangaId: manga.id, customCoverPath: trimmed)
            loadAll()
            Haptics.success()
            showToast("Applied cover art for \(manga.title)")
        } catch {
            showToast("Could not save cover URL.")
        }
    }

    public func resetCustomCover(for manga: MangaRecord) {
        CoverImageCache.shared.deleteCustomCoverIfLocal(manga.customCoverPath)
        try? db.updateCustomCover(mangaId: manga.id, customCoverPath: nil)
        loadAll()
        Haptics.lightTap()
        showToast("Restored default cover art")
    }

    public func totalCoverCacheBytes() -> Int64 {
        CoverImageCache.shared.totalRemoteCoverCacheBytes()
    }

    public func clearCoverCache() {
        CoverImageCache.shared.clearRemoteDiskCache()
        Haptics.lightTap()
        showToast("Cleared cached cover images")
    }

    // MARK: - Two-Way Cloud & Folder Sync

    private var syncDeviceId: String {
        let key = "genesis.deviceSyncId"
        if let existing = UserDefaults.standard.string(forKey: key), !existing.isEmpty {
            return existing
        }
        let fresh = UUID().uuidString
        UserDefaults.standard.set(fresh, forKey: key)
        return fresh
    }

    public func syncWebDAVNow(silent: Bool = false) async {
        let cleanURL = webDAVURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanURL.isEmpty else {
            if !silent { showToast("Enter your WebDAV server URL first.") }
            return
        }
        guard !isSyncingCloud else { return }
        isSyncingCloud = true
        defer { isSyncingCloud = false }

        do {
            let cfg = WebDAVSyncConfig(
                serverURL: cleanURL,
                username: webDAVUsername,
                password: webDAVPassword
            )
            let result = try await cloudSyncService.syncWebDAV(config: cfg, db: db, deviceId: syncDeviceId)
            loadAll()
            lastCloudSyncLabel = "WebDAV · \(result.syncedAt.formatted(date: .abbreviated, time: .shortened)) (\(result.addedTitles) added, \(result.updatedTitles) updated)"
            if !silent {
                Haptics.success()
                showToast("Synced with WebDAV (\(result.totalLibraryCount) titles)")
            }
        } catch {
            if !silent {
                showToast("WebDAV sync failed: \(error.localizedDescription)")
            }
        }
    }

    public func saveSyncFolderURL(_ folderURL: URL) {
        let secured = folderURL.startAccessingSecurityScopedResource()
        defer {
            if secured { folderURL.stopAccessingSecurityScopedResource() }
        }
        do {
            let data = try folderURL.bookmarkData(
                options: [],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            UserDefaults.standard.set(data, forKey: "genesis.sync.folderBookmark")
            syncFolderOrICloudNow()
        } catch {
            showToast("Could not save sync folder: \(error.localizedDescription)")
        }
    }

    public func syncFolderOrICloudNow() {
        guard let bookmarkData = UserDefaults.standard.data(forKey: "genesis.sync.folderBookmark") else {
            showToast("Choose a Files / iCloud Drive folder first.")
            return
        }
        var stale = false
        guard let folderURL = try? URL(
            resolvingBookmarkData: bookmarkData,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        ) else {
            showToast("Sync folder access expired. Re-select folder.")
            return
        }
        let secured = folderURL.startAccessingSecurityScopedResource()
        defer {
            if secured { folderURL.stopAccessingSecurityScopedResource() }
        }
        do {
            let syncFile = folderURL.appendingPathComponent("genesis-sync.json")
            let result = try cloudSyncService.syncWithFileURL(syncFile, db: db, deviceId: syncDeviceId)
            loadAll()
            lastCloudSyncLabel = "Folder · \(result.syncedAt.formatted(date: .abbreviated, time: .shortened)) (\(result.addedTitles) added, \(result.updatedTitles) updated)"
            Haptics.success()
            showToast("Folder sync complete (\(result.totalLibraryCount) titles)")
        } catch {
            showToast("Folder sync failed: \(error.localizedDescription)")
        }
    }

    public func bindTracker(manga: MangaRecord, result: TrackerSearchResult) {
        let link = TrackerLinkRecord(
            id: "\(manga.id)::\(result.service.rawValue)",
            mangaId: manga.id,
            service: result.service.rawValue,
            remoteMediaId: result.id,
            remoteTitle: result.title,
            lastSyncedChapter: manga.currentChapterNumber,
            updatedAt: Date()
        )
        do {
            if !allManga.contains(where: { $0.id == manga.id }) {
                try db.upsertManga(manga)
            }
            try db.upsertTrackerLink(link)
            loadAll()
            Haptics.success()
            showToast("Linked to \(result.service.displayName): \(result.title)")
            Task {
                await syncTrackersIfLinked(mangaId: manga.id, chapterNumber: manga.currentChapterNumber)
            }
        } catch {
            showToast("Could not save tracker link.")
        }
    }

    public func unlinkTracker(mangaId: String, service: TrackerProvider) {
        try? db.deleteTrackerLink(mangaId: mangaId, service: service.rawValue)
        loadAll()
        showToast("Unlinked \(service.displayName)")
    }

    public func syncTrackersIfLinked(mangaId: String, chapterNumber: Double, completed: Bool = false) async {
        let links = trackerLinks(for: mangaId)
        guard !links.isEmpty else { return }
        let chInt = max(1, Int(chapterNumber.rounded(.down)))
        for var link in links {
            if link.service == TrackerProvider.anilist.rawValue, !aniListToken.isEmpty {
                do {
                    try await trackerService.syncAniListProgress(
                        mediaId: link.remoteMediaId,
                        chapter: chInt,
                        completed: completed,
                        token: aniListToken
                    )
                    link.lastSyncedChapter = chapterNumber
                    link.updatedAt = Date()
                    try? db.upsertTrackerLink(link)
                } catch {}
            } else if link.service == TrackerProvider.mal.rawValue, !malToken.isEmpty {
                await refreshMALTokenIfNeeded()
                do {
                    try await trackerService.syncMALProgress(
                        mediaId: link.remoteMediaId,
                        chapter: chInt,
                        completed: completed,
                        token: malToken
                    )
                    link.lastSyncedChapter = chapterNumber
                    link.updatedAt = Date()
                    try? db.upsertTrackerLink(link)
                } catch {}
            }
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
