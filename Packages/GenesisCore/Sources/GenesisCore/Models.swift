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
        localArchivePath: String? = nil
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
        pageCount: Int = 24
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
        accentHex: String = "#D93648"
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
    }
}
