import CryptoKit
import Foundation
import GRDB

public enum ReadingMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case defaultMode = "default"
    case pagedLTR = "paged-ltr"
    case pagedRTL = "paged-rtl"
    case pagedVertical = "paged-vert"
    case continuousLTR = "cont-ltr"
    case continuousRTL = "cont-rtl"
    case continuousVertical = "cont-vert"
    case webtoon = "webtoon"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .defaultMode: "Default"
        case .pagedLTR: "Paged (left to right)"
        case .pagedRTL: "Paged (right to left)"
        case .pagedVertical: "Paged (vertical)"
        case .continuousLTR: "Continuous (left to right)"
        case .continuousRTL: "Continuous (right to left)"
        case .continuousVertical: "Continuous (vertical)"
        case .webtoon: "Webtoon"
        }
    }

    public var subtitle: String? {
        self == .defaultMode ? "Paged (right to left)" : nil
    }

    public var isRightToLeft: Bool {
        self == .defaultMode || self == .pagedRTL || self == .continuousRTL
    }

    public var isContinuousVertical: Bool {
        self == .continuousVertical || self == .webtoon
    }
}

public enum ReaderRotation: String, CaseIterable, Codable, Sendable, Identifiable {
    case followDevice = "Follow Device"
    case portrait = "Portrait Lock"
    case landscape = "Landscape Lock"

    public var id: String { rawValue }
    public var displayName: String { rawValue }
}

public enum ReaderBackground: String, CaseIterable, Codable, Sendable, Identifiable {
    case black = "Black"
    case darkGray = "Dark Gray"
    case paper = "Sepia"
    case white = "White"

    public var id: String { rawValue }
    public var displayName: String { rawValue }
}

public enum ReaderNavigationMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case swipeAndTap = "Swipe + Tap Zones"
    case swipeOnly = "Swipe Only"
    case tapOnly = "Tap Only"

    public var id: String { rawValue }
    public var displayName: String { rawValue }

    public var allowsSwipe: Bool { self != .tapOnly }
    public var allowsTapZones: Bool { self != .swipeOnly }
}

public enum ReaderTransitionStyle: String, CaseIterable, Codable, Sendable, Identifiable {
    case pageCurl = "Page Curl"
    case slide = "Slide"
    case instant = "Instant"

    public var id: String { rawValue }
    public var displayName: String { rawValue }
}

public enum NSFWMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case blur
    case show
    case hide

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .blur: "Blur 18+"
        case .show: "Show 18+"
        case .hide: "Hide 18+"
        }
    }
}

public enum MergeStrategy: String, CaseIterable, Codable, Sendable, Identifiable {
    case smartMerge
    case keepMine
    case preferBackup

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .smartMerge: "Smart Merge"
        case .keepMine: "Keep Mine"
        case .preferBackup: "Prefer Backup"
        }
    }
}

public enum BackupFormat: String, Codable, Sendable {
    case tachimanga
    case eclipse
    case unknown
}

public enum TachiyomiSourceHash {
    /// Computes the standard 64-bit Tachiyomi/Mihon source identifier:
    /// first 8 bytes (big-endian) of MD5("<lowercase name>/<lang>/<versionId>") with the sign bit cleared.
    public static func computeID(name: String, language: String, versionId: Int = 1) -> Int64 {
        let key = "\(name.lowercased())/\(language.lowercased())/\(versionId)"
        let digest = Insecure.MD5.hash(data: Data(key.utf8))
        let bytes = Array(digest.prefix(8))
        var raw: UInt64 = 0
        for byte in bytes {
            raw = (raw << 8) | UInt64(byte)
        }
        return Int64(raw & 0x7FFF_FFFF_FFFF_FFFF)
    }
}

public struct MangaRecord: Codable, FetchableRecord, PersistableRecord, TableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "manga"

    public var id: String
    public var sourceId: String
    public var sourceName: String
    public var url: String
    public var siteUrl: String
    public var title: String
    public var author: String
    public var synopsis: String
    public var genresCSV: String
    public var themesCSV: String
    public var status: String
    public var coverUrl: String
    public var coverAssetKey: String
    public var isNSFW: Bool
    public var inLibrary: Bool
    public var dateAdded: Date
    public var lastReadAt: Date?
    public var preferredScanlator: String
    public var readingModeOverride: String?
    public var totalChapters: Int
    public var readChapters: Int
    public var currentChapterNumber: Double
    public var currentPage: Int
    public var totalPages: Int
    public var totalMinutesRead: Double
    public var localArchivePath: String?
    public var lastChapterNumber: Double?
    public var customCoverPath: String?

    public init(
        id: String = UUID().uuidString,
        sourceId: String,
        sourceName: String,
        url: String,
        siteUrl: String = "",
        title: String,
        author: String = "Unknown",
        synopsis: String = "",
        genresCSV: String = "",
        themesCSV: String = "",
        status: String = "Ongoing",
        coverUrl: String = "",
        coverAssetKey: String = "",
        isNSFW: Bool = false,
        inLibrary: Bool = true,
        dateAdded: Date = Date(),
        lastReadAt: Date? = nil,
        preferredScanlator: String = "Auto",
        readingModeOverride: String? = nil,
        totalChapters: Int = 0,
        readChapters: Int = 0,
        currentChapterNumber: Double = 1,
        currentPage: Int = 1,
        totalPages: Int = 24,
        totalMinutesRead: Double = 0,
        localArchivePath: String? = nil,
        lastChapterNumber: Double? = nil,
        customCoverPath: String? = nil
    ) {
        self.id = id
        self.sourceId = sourceId
        self.sourceName = sourceName
        self.url = url
        self.siteUrl = siteUrl
        self.title = title
        self.author = author
        self.synopsis = synopsis
        self.genresCSV = genresCSV
        self.themesCSV = themesCSV
        self.status = status
        self.coverUrl = coverUrl
        self.coverAssetKey = coverAssetKey
        self.isNSFW = isNSFW
        self.inLibrary = inLibrary
        self.dateAdded = dateAdded
        self.lastReadAt = lastReadAt
        self.preferredScanlator = preferredScanlator
        self.readingModeOverride = readingModeOverride
        self.totalChapters = totalChapters
        self.readChapters = readChapters
        self.currentChapterNumber = currentChapterNumber
        self.currentPage = currentPage
        self.totalPages = totalPages
        self.totalMinutesRead = totalMinutesRead
        self.localArchivePath = localArchivePath
        self.lastChapterNumber = lastChapterNumber
        self.customCoverPath = customCoverPath
    }

    public var effectiveCoverLocation: String {
        if let custom = customCoverPath?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        return coverUrl
    }

    public var genres: [String] {
        genresCSV.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    public var themes: [String] {
        themesCSV.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    public var unreadCount: Int {
        max(0, totalChapters - readChapters)
    }

    public var hoursRead: Double {
        totalMinutesRead / 60.0
    }
}

public struct ChapterRecord: Codable, FetchableRecord, PersistableRecord, TableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "chapter"

    public var id: String
    public var mangaId: String
    public var url: String
    public var name: String
    public var chapterNumber: Double
    public var scanlator: String
    public var uploadedAt: Date
    public var sourceOrder: Int
    public var isRead: Bool
    public var isBookmarked: Bool
    public var lastPageRead: Int
    public var lastReadAt: Date?
    public var pageCount: Int
    public var isDownloaded: Bool
    public var localFolderPath: String?

    public init(
        id: String = UUID().uuidString,
        mangaId: String,
        url: String,
        name: String,
        chapterNumber: Double,
        scanlator: String = "Official",
        uploadedAt: Date = Date(),
        sourceOrder: Int = 0,
        isRead: Bool = false,
        isBookmarked: Bool = false,
        lastPageRead: Int = 1,
        lastReadAt: Date? = nil,
        pageCount: Int = 24,
        isDownloaded: Bool = false,
        localFolderPath: String? = nil
    ) {
        self.id = id
        self.mangaId = mangaId
        self.url = url
        self.name = name
        self.chapterNumber = chapterNumber
        self.scanlator = scanlator
        self.uploadedAt = uploadedAt
        self.sourceOrder = sourceOrder
        self.isRead = isRead
        self.isBookmarked = isBookmarked
        self.lastPageRead = lastPageRead
        self.lastReadAt = lastReadAt
        self.pageCount = pageCount
        self.isDownloaded = isDownloaded
        self.localFolderPath = localFolderPath
    }
}

public enum ReadingProgressStatus: String, Codable, Sendable, CaseIterable {
    case finished = "Finished"
    case caughtUp = "Caught Up"
    case reading = "Reading"

    public static func evaluate(manga: MangaRecord, chapters: [ChapterRecord]) -> ReadingProgressStatus? {
        let hasStarted = manga.readChapters > 0
            || manga.lastReadAt != nil
            || manga.currentPage > 1
            || manga.currentChapterNumber > 1
            || chapters.contains(where: \.isRead)
        guard hasStarted else { return nil }

        let maxTranslated = chapters.map(\.chapterNumber).max() ?? Double(manga.totalChapters)
        let highestCompletedPageCh = manga.currentPage >= max(1, manga.totalPages) ? manga.currentChapterNumber : 0
        let highestReadChapter = max(
            chapters.filter(\.isRead).map(\.chapterNumber).max() ?? 0,
            highestCompletedPageCh,
            Double(manga.readChapters)
        )

        let allChaptersRead: Bool
        if !chapters.isEmpty {
            allChaptersRead = chapters.allSatisfy(\.isRead)
                || (maxTranslated > 0 && highestReadChapter >= maxTranslated - 0.001)
        } else {
            allChaptersRead = manga.totalChapters > 0 && Double(manga.readChapters) >= Double(manga.totalChapters)
        }

        if !allChaptersRead {
            return .reading
        }

        let latestChapterName = chapters.max(by: { $0.chapterNumber < $1.chapterNumber })?.name.lowercased() ?? ""
        let hasEndTag = latestChapterName.contains("[end]")
            || latestChapterName.contains("(end)")
            || latestChapterName.contains("final chapter")
            || latestChapterName.contains("epilogue")
            || latestChapterName.hasSuffix(" end")
            || latestChapterName.hasSuffix(" - end")
            || latestChapterName == "end"

        let lowerStatus = manga.status.lowercased()
        let isCompleted = lowerStatus.contains("complet") || lowerStatus.contains("finish")
        let untranslatedGap: Bool
        if let expectedLast = manga.lastChapterNumber, expectedLast > 0, maxTranslated > 0,
           maxTranslated + 0.01 < expectedLast {
            untranslatedGap = true
        } else {
            untranslatedGap = false
        }

        return ((isCompleted && !untranslatedGap) || hasEndTag) ? .finished : .caughtUp
    }
}

public enum HomeGreeting {
    public static func message(for date: Date = Date(), calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: date)
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: date) ?? 1

        let options: [String]
        switch hour {
        case 5..<9:
            options = [
                "Early morning read?",
                "Fresh chapters await",
                "Coffee & a chapter?"
            ]
        case 9..<12:
            options = [
                "Good morning, reader",
                "Morning queue's ready",
                "Start the day in panels"
            ]
        case 12..<17:
            options = [
                "Afternoon break?",
                "Time for a quick chapter",
                "Back into the story"
            ]
        case 17..<21:
            options = [
                "Evening unwind?",
                "Tonight's reading queue",
                "One more chapter?"
            ]
        default:
            options = [
                "Late night read?",
                "Night owl session",
                "Midnight chapter run"
            ]
        }
        return options[abs(dayOfYear) % options.count]
    }
}

public struct CategoryRecord: Codable, FetchableRecord, PersistableRecord, TableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "category"

    public var id: String
    public var name: String
    public var sortOrder: Int
    public var isDefault: Bool

    public init(id: String = UUID().uuidString, name: String, sortOrder: Int = 0, isDefault: Bool = false) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.isDefault = isDefault
    }
}

public struct CategoryMangaRecord: Codable, FetchableRecord, PersistableRecord, TableRecord, Hashable, Sendable {
    public static let databaseTableName = "category_manga"

    public var categoryId: String
    public var mangaId: String

    public init(categoryId: String, mangaId: String) {
        self.categoryId = categoryId
        self.mangaId = mangaId
    }
}

public struct ReadingSessionRecord: Codable, FetchableRecord, PersistableRecord, TableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "reading_session"

    public var id: String
    public var mangaId: String
    public var localDay: String // YYYY-MM-DD
    public var activeSeconds: Int
    public var pagesRead: Int
    public var chaptersCompleted: Int
    public var origin: String // live | tachimanga | eclipse

    public init(
        id: String = UUID().uuidString,
        mangaId: String,
        localDay: String,
        activeSeconds: Int,
        pagesRead: Int = 0,
        chaptersCompleted: Int = 0,
        origin: String = "live"
    ) {
        self.id = id
        self.mangaId = mangaId
        self.localDay = localDay
        self.activeSeconds = activeSeconds
        self.pagesRead = pagesRead
        self.chaptersCompleted = chaptersCompleted
        self.origin = origin
    }
}

public struct SourceConfigRecord: Codable, FetchableRecord, PersistableRecord, TableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "source_config"

    public var id: String
    public var name: String
    public var repoName: String
    public var language: String
    public var version: String
    public var runtime: String
    public var baseUrl: String
    public var isNSFW: Bool
    public var isMain: Bool
    public var isInstalled: Bool
    public var accentHex: String
    public var repoUrl: String
    public var scriptUrl: String
    public var scriptBody: String
    public var authUsername: String
    public var authSecret: String

    public init(
        id: String,
        name: String,
        repoName: String,
        language: String,
        version: String,
        runtime: String,
        baseUrl: String,
        isNSFW: Bool = false,
        isMain: Bool = false,
        isInstalled: Bool = true,
        accentHex: String = "#D93648",
        repoUrl: String = "",
        scriptUrl: String = "",
        scriptBody: String = "",
        authUsername: String = "",
        authSecret: String = ""
    ) {
        self.id = id
        self.name = name
        self.repoName = repoName
        self.language = language
        self.version = version
        self.runtime = runtime
        self.baseUrl = baseUrl
        self.isNSFW = isNSFW
        self.isMain = isMain
        self.isInstalled = isInstalled
        self.accentHex = accentHex
        self.repoUrl = repoUrl
        self.scriptUrl = scriptUrl
        self.scriptBody = scriptBody
        self.authUsername = authUsername
        self.authSecret = authSecret
    }
}

public struct CoverArtOption: Identifiable, Hashable, Sendable {
    public let id: String
    public let imageUrl: String
    public let label: String
    public let referer: String

    public init(
        id: String = UUID().uuidString,
        imageUrl: String,
        label: String,
        referer: String = ""
    ) {
        self.id = id
        self.imageUrl = imageUrl
        self.label = label
        self.referer = referer
    }
}

public struct SourceUpdateCandidate: Identifiable, Hashable, Sendable {
    public var id: String { sourceId }
    public var sourceId: String
    public var sourceName: String
    public var currentVersion: String
    public var latestVersion: String
    public var newScriptBody: String
    public var newScriptUrl: String
    public var newBaseUrl: String
    public var reason: String

    public init(
        sourceId: String,
        sourceName: String,
        currentVersion: String,
        latestVersion: String,
        newScriptBody: String,
        newScriptUrl: String,
        newBaseUrl: String,
        reason: String = "Update available"
    ) {
        self.sourceId = sourceId
        self.sourceName = sourceName
        self.currentVersion = currentVersion
        self.latestVersion = latestVersion
        self.newScriptBody = newScriptBody
        self.newScriptUrl = newScriptUrl
        self.newBaseUrl = newBaseUrl
        self.reason = reason
    }
}

// MARK: - Live Source Runtime DTOs

public enum SourceFeedSort: String, CaseIterable, Codable, Sendable {
    case popular
    case latest
}

public struct SourceSearchQuery: Codable, Hashable, Sendable {
    public var query: String
    public var page: Int
    public var sort: SourceFeedSort
    public var includeNSFW: Bool
    public var status: String?
    public var genre: String?

    public init(
        query: String = "",
        page: Int = 1,
        sort: SourceFeedSort = .popular,
        includeNSFW: Bool = false,
        status: String? = nil,
        genre: String? = nil
    ) {
        self.query = query
        self.page = max(1, page)
        self.sort = sort
        self.includeNSFW = includeNSFW
        self.status = status
        self.genre = genre
    }
}

public struct RemoteMangaSummary: Codable, Hashable, Sendable {
    public var id: String
    public var sourceId: String
    public var sourceName: String
    public var url: String
    public var siteUrl: String
    public var title: String
    public var author: String
    public var synopsis: String
    public var genres: [String]
    public var themes: [String]
    public var status: String
    public var coverUrl: String
    public var isNSFW: Bool
    public var referer: String?
    public var lastChapterNumber: Double?

    public init(
        id: String,
        sourceId: String,
        sourceName: String,
        url: String,
        siteUrl: String = "",
        title: String,
        author: String = "Unknown",
        synopsis: String = "",
        genres: [String] = [],
        themes: [String] = [],
        status: String = "Ongoing",
        coverUrl: String = "",
        isNSFW: Bool = false,
        referer: String? = nil,
        lastChapterNumber: Double? = nil
    ) {
        self.id = id
        self.sourceId = sourceId
        self.sourceName = sourceName
        self.url = url
        self.siteUrl = siteUrl
        self.title = title
        self.author = author
        self.synopsis = synopsis
        self.genres = genres
        self.themes = themes
        self.status = status
        self.coverUrl = coverUrl
        self.isNSFW = isNSFW
        self.referer = referer
        self.lastChapterNumber = lastChapterNumber
    }

    public func toMangaRecord(inLibrary: Bool = false) -> MangaRecord {
        MangaRecord(
            id: "\(sourceId)::\(id)",
            sourceId: sourceId,
            sourceName: sourceName,
            url: url,
            siteUrl: siteUrl.isEmpty ? url : siteUrl,
            title: title,
            author: author,
            synopsis: synopsis,
            genresCSV: genres.joined(separator: ", "),
            themesCSV: themes.joined(separator: ", "),
            status: status,
            coverUrl: coverUrl,
            coverAssetKey: "",
            isNSFW: isNSFW,
            inLibrary: inLibrary,
            dateAdded: Date(),
            totalChapters: 0,
            readChapters: 0,
            currentChapterNumber: 1,
            currentPage: 1,
            totalPages: 24,
            lastChapterNumber: lastChapterNumber
        )
    }
}

public struct RemoteChapterSummary: Codable, Hashable, Sendable {
    public var id: String
    public var url: String
    public var name: String
    public var chapterNumber: Double
    public var scanlator: String
    public var uploadedAt: Date
    public var pageCount: Int

    public init(
        id: String,
        url: String,
        name: String,
        chapterNumber: Double,
        scanlator: String = "Official",
        uploadedAt: Date = Date(),
        pageCount: Int = 24
    ) {
        self.id = id
        self.url = url
        self.name = name
        self.chapterNumber = chapterNumber
        self.scanlator = scanlator
        self.uploadedAt = uploadedAt
        self.pageCount = pageCount
    }
}

public struct RemotePage: Codable, Hashable, Sendable {
    public var index: Int
    public var imageUrl: String
    public var headers: [String: String]

    public init(index: Int, imageUrl: String, headers: [String: String] = [:]) {
        self.index = index
        self.imageUrl = imageUrl
        self.headers = headers
    }
}

public struct RepoIndexEntry: Codable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var baseUrl: String
    public var language: String
    public var version: String
    public var isNSFW: Bool
    public var accentHex: String
    public var scriptUrl: String
    public var runtime: String

    public init(
        id: String,
        name: String,
        baseUrl: String,
        language: String = "EN",
        version: String = "1.0.0",
        isNSFW: Bool = false,
        accentHex: String = "#FF3B5C",
        scriptUrl: String = "",
        runtime: String = "GenesisJS"
    ) {
        self.id = id
        self.name = name
        self.baseUrl = baseUrl
        self.language = language
        self.version = version
        self.isNSFW = isNSFW
        self.accentHex = accentHex
        self.scriptUrl = scriptUrl
        self.runtime = runtime
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawName = try c.decodeIfPresent(String.self, forKey: .name) ?? "Custom Source"
        self.id = try c.decodeIfPresent(String.self, forKey: .id)
            ?? "src-\(rawName.lowercased().replacingOccurrences(of: " ", with: "-"))"
        self.name = rawName
        self.baseUrl = try c.decodeIfPresent(String.self, forKey: .baseUrl) ?? ""
        self.language = try c.decodeIfPresent(String.self, forKey: .language) ?? "EN"
        self.version = try c.decodeIfPresent(String.self, forKey: .version) ?? "1.0.0"
        self.isNSFW = try c.decodeIfPresent(Bool.self, forKey: .isNSFW) ?? false
        self.accentHex = try c.decodeIfPresent(String.self, forKey: .accentHex) ?? "#FF3B5C"
        self.scriptUrl = try c.decodeIfPresent(String.self, forKey: .scriptUrl) ?? ""
        self.runtime = try c.decodeIfPresent(String.self, forKey: .runtime) ?? "GenesisJS"
    }
}

public struct RepoIndexManifest: Codable, Hashable, Sendable {
    public var name: String
    public var sources: [RepoIndexEntry]

    public init(name: String = "Custom Repository", sources: [RepoIndexEntry] = []) {
        self.name = name
        self.sources = sources
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Custom Repository"
        self.sources = try c.decodeIfPresent([RepoIndexEntry].self, forKey: .sources) ?? []
    }
}

public struct TrackerLinkRecord: Codable, FetchableRecord, PersistableRecord, TableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "tracker_link"

    public var id: String
    public var mangaId: String
    public var service: String // "anilist" | "mal"
    public var remoteMediaId: Int
    public var remoteTitle: String
    public var lastSyncedChapter: Double
    public var updatedAt: Date

    public init(
        id: String = UUID().uuidString,
        mangaId: String,
        service: String,
        remoteMediaId: Int,
        remoteTitle: String,
        lastSyncedChapter: Double = 0,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.mangaId = mangaId
        self.service = service
        self.remoteMediaId = remoteMediaId
        self.remoteTitle = remoteTitle
        self.lastSyncedChapter = lastSyncedChapter
        self.updatedAt = updatedAt
    }
}

public enum SourceHealthState: String, Codable, Sendable {
    case healthy
    case needsWebView
    case failing
    case untested
}

public struct SourceHealthReport: Codable, Hashable, Sendable, Identifiable {
    public var id: String { sourceId }
    public let sourceId: String
    public let sourceName: String
    public let state: SourceHealthState
    public let itemCount: Int
    public let latencyMs: Int
    public let detail: String
    public let checkedAt: Date

    public init(
        sourceId: String,
        sourceName: String,
        state: SourceHealthState,
        itemCount: Int = 0,
        latencyMs: Int = 0,
        detail: String,
        checkedAt: Date = Date()
    ) {
        self.sourceId = sourceId
        self.sourceName = sourceName
        self.state = state
        self.itemCount = itemCount
        self.latencyMs = latencyMs
        self.detail = detail
        self.checkedAt = checkedAt
    }
}

public enum TitleSimilarity {
    public static func normalize(_ text: String) -> String {
        let scalars = text.lowercased().unicodeScalars.map {
            CharacterSet.alphanumerics.contains($0) ? Character($0) : Character(" ")
        }
        return String(scalars)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    public static func score(query: String, candidate: String) -> Double {
        let a = normalize(query)
        let b = normalize(candidate)
        guard !a.isEmpty && !b.isEmpty else { return 0.0 }
        if a == b { return 1.0 }
        if a.contains(b) || b.contains(a) { return 0.85 }
        let tokensA = Set(a.split(separator: " ").map(String.init))
        let tokensB = Set(b.split(separator: " ").map(String.init))
        let unionCount = tokensA.union(tokensB).count
        guard unionCount > 0 else { return 0.0 }
        let jaccard = Double(tokensA.intersection(tokensB).count) / Double(unionCount)
        return min(0.80, jaccard * 0.90)
    }
}

public struct MigrationCandidate: Identifiable, Hashable, Sendable {
    public var id: String { manga.id }
    public var manga: MangaRecord
    public var matchScore: Double
    public var chapterCount: Int?
    public var latestChapterNumber: Double?
    public var matchedQuery: String

    public init(
        manga: MangaRecord,
        matchScore: Double,
        chapterCount: Int? = nil,
        latestChapterNumber: Double? = nil,
        matchedQuery: String = ""
    ) {
        self.manga = manga
        self.matchScore = matchScore
        self.chapterCount = chapterCount
        self.latestChapterNumber = latestChapterNumber
        self.matchedQuery = matchedQuery
    }
}

public enum TitleTruncation: Sendable {
    public static func shouldCollapse(_ title: String, maxLength: Int = 34) -> Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).count > maxLength
    }

    public static func collapsedPreview(_ title: String, maxLength: Int = 34) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxLength else { return trimmed }

        let slice = String(trimmed.prefix(maxLength))
        var cut: String
        if let lastSpace = slice.lastIndex(of: " ") {
            let wordCut = String(slice[..<lastSpace])
            cut = wordCut.count >= maxLength / 2 ? wordCut : slice
        } else {
            cut = slice
        }

        let punctuation = CharacterSet(charactersIn: ",.:;-–—!")
        cut = cut.trimmingCharacters(in: .whitespacesAndNewlines.union(punctuation))
        if cut.isEmpty {
            cut = slice.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return cut + "…"
    }
}
