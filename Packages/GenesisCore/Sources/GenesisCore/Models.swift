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

    public var searchSubtitle: String {
        if totalChapters > 0 {
            return "\(sourceName) · \(totalChapters) ch"
        }
        if let last = lastChapterNumber, last > 0 {
            let formatted = last.truncatingRemainder(dividingBy: 1) == 0
                ? "\(Int(last))"
                : String(format: "%.1f", last)
            return "\(sourceName) · Ch. \(formatted)"
        }
        let cleanStatus = status.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanStatus.isEmpty {
            return "\(sourceName) · \(cleanStatus)"
        }
        return sourceName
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

public enum TagMatchMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case and
    case or

    public var id: String { rawValue }
    public var displayName: String { rawValue.uppercased() }
}

public enum TagFilterState: Int, Codable, Sendable {
    case none = 0
    case include = 1
    case exclude = 2
}

public enum SearchSortOption: String, CaseIterable, Codable, Sendable, Identifiable {
    case popular
    case latest
    case relevance
    case rating
    case recentlyAdded
    case yearDesc
    case yearAsc
    case titleAsc

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .popular: "Most Popular"
        case .latest: "Latest Updates"
        case .relevance: "Relevance"
        case .rating: "Highest Rated"
        case .recentlyAdded: "Recently Added"
        case .yearDesc: "Year (Newest)"
        case .yearAsc: "Year (Oldest)"
        case .titleAsc: "Title (A–Z)"
        }
    }

    public var feedSort: SourceFeedSort {
        switch self {
        case .latest, .recentlyAdded: .latest
        default: .popular
        }
    }
}

public enum MangaTypeOption: String, CaseIterable, Codable, Sendable, Identifiable {
    case manga
    case manhwa
    case manhua
    case webtoon
    case oneShot
    case doujinshi

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .manga: "Manga"
        case .manhwa: "Manhwa"
        case .manhua: "Manhua"
        case .webtoon: "Webtoon"
        case .oneShot: "One-Shot"
        case .doujinshi: "Doujinshi"
        }
    }
}

public enum ContentRatingOption: String, CaseIterable, Codable, Sendable, Identifiable {
    case safe
    case suggestive
    case erotica
    case pornographic

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .safe: "Safe"
        case .suggestive: "Suggestive"
        case .erotica: "Erotica"
        case .pornographic: "18+ Explicit"
        }
    }

    public var isNSFW: Bool {
        self == .erotica || self == .pornographic
    }
}

public enum PublicationDemographic: String, CaseIterable, Codable, Sendable, Identifiable {
    case shounen
    case shoujo
    case seinen
    case josei
    case none

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .shounen: "Shounen"
        case .shoujo: "Shoujo"
        case .seinen: "Seinen"
        case .josei: "Josei"
        case .none: "None"
        }
    }
}

public struct SearchFilterState: Codable, Hashable, Sendable {
    public var sortBy: SearchSortOption
    public var statuses: Set<String>
    public var demographics: Set<PublicationDemographic>
    public var types: Set<MangaTypeOption>
    public var contentRatings: Set<ContentRatingOption>
    public var includedTags: Set<String>
    public var excludedTags: Set<String>
    public var includedTagsMode: TagMatchMode
    public var excludedTagsMode: TagMatchMode
    public var authorOrArtist: String
    public var yearFrom: Int?
    public var yearTo: Int?
    public var uploadDate: String

    public init(
        sortBy: SearchSortOption = .popular,
        statuses: Set<String> = [],
        demographics: Set<PublicationDemographic> = [],
        types: Set<MangaTypeOption> = [],
        contentRatings: Set<ContentRatingOption> = [],
        includedTags: Set<String> = [],
        excludedTags: Set<String> = [],
        includedTagsMode: TagMatchMode = .and,
        excludedTagsMode: TagMatchMode = .or,
        authorOrArtist: String = "",
        yearFrom: Int? = nil,
        yearTo: Int? = nil,
        uploadDate: String = "Any time"
    ) {
        self.sortBy = sortBy
        self.statuses = statuses
        self.demographics = demographics
        self.types = types
        self.contentRatings = contentRatings
        self.includedTags = includedTags
        self.excludedTags = excludedTags
        self.includedTagsMode = includedTagsMode
        self.excludedTagsMode = excludedTagsMode
        self.authorOrArtist = authorOrArtist
        self.yearFrom = yearFrom
        self.yearTo = yearTo
        self.uploadDate = uploadDate
    }

    public func tagState(_ tag: String) -> TagFilterState {
        if includedTags.contains(tag) { return .include }
        if excludedTags.contains(tag) { return .exclude }
        return .none
    }

    public mutating func cycleTag(_ tag: String) {
        switch tagState(tag) {
        case .none:
            excludedTags.remove(tag)
            includedTags.insert(tag)
        case .include:
            includedTags.remove(tag)
            excludedTags.insert(tag)
        case .exclude:
            includedTags.remove(tag)
            excludedTags.remove(tag)
        }
    }

    public mutating func reset() {
        self = SearchFilterState()
    }

    public mutating func sanitizeForNSFW(allowed: Bool) {
        guard !allowed else { return }
        contentRatings = contentRatings.filter { !$0.isNSFW }
        let blocked = Set(SearchFilterCatalog.nsfwTags.map { $0.lowercased() })
        includedTags = includedTags.filter { !blocked.contains($0.lowercased()) }
    }

    public var activeFilterCount: Int {
        var count = 0
        if sortBy != .popular { count += 1 }
        count += statuses.count
        count += demographics.count
        count += types.count
        count += contentRatings.count
        count += includedTags.count
        count += excludedTags.count
        if !authorOrArtist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { count += 1 }
        if yearFrom != nil || yearTo != nil { count += 1 }
        if uploadDate != "Any time" { count += 1 }
        return count
    }

    public var isDefault: Bool {
        activeFilterCount == 0
    }

    public func matches(manga: MangaRecord, allowNSFW: Bool, enforceUnknownMetadata: Bool = false) -> Bool {
        if !allowNSFW && manga.isNSFW {
            return false
        }

        if !contentRatings.isEmpty {
            let wantsNSFWOnly = contentRatings.allSatisfy(\.isNSFW)
            let wantsSafeOnly = contentRatings.allSatisfy { !$0.isNSFW }
            if wantsNSFWOnly && !manga.isNSFW { return false }
            if wantsSafeOnly && manga.isNSFW { return false }
        }

        if !statuses.isEmpty {
            let lowerStatus = manga.status.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !lowerStatus.isEmpty || enforceUnknownMetadata {
                let matched = statuses.contains { target in
                    lowerStatus.contains(target.lowercased())
                }
                if !matched { return false }
            }
        }

        let combinedTags = Set((manga.genres + manga.themes).map { $0.lowercased() })

        if !demographics.isEmpty {
            let knownDemographics: Set<String> = ["shounen", "shoujo", "seinen", "josei"]
            let mangaDemos = combinedTags.intersection(knownDemographics)
            if enforceUnknownMetadata || !mangaDemos.isEmpty {
                let wanted = Set(demographics.map(\.rawValue))
                if !(wanted.contains("none") && mangaDemos.isEmpty) && mangaDemos.isDisjoint(with: wanted) {
                    return false
                }
            }
        }

        let authorQuery = authorOrArtist.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !authorQuery.isEmpty {
            let lowerAuthor = manga.author.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let isPlaceholder = lowerAuthor.isEmpty || lowerAuthor == "unknown" || lowerAuthor == manga.sourceName.lowercased()
            if enforceUnknownMetadata || !isPlaceholder {
                if !lowerAuthor.contains(authorQuery) {
                    return false
                }
            }
        }

        if !types.isEmpty {
            let haystack = (manga.genres + manga.themes + [manga.title, manga.synopsis])
                .joined(separator: " ")
                .lowercased()
            if enforceUnknownMetadata || !combinedTags.isEmpty {
                let matchedType = types.contains { t in
                    haystack.contains(t.displayName.lowercased()) ||
                    (t == .manga && !haystack.contains("manhwa") && !haystack.contains("manhua") && !haystack.contains("webtoon"))
                }
                if !matchedType { return false }
            }
        }

        if !includedTags.isEmpty {
            if enforceUnknownMetadata || !combinedTags.isEmpty {
                let lowerIncluded = includedTags.map { $0.lowercased() }
                let pass: Bool
                switch includedTagsMode {
                case .and:
                    pass = lowerIncluded.allSatisfy { tag in
                        combinedTags.contains(where: { $0.contains(tag) || tag.contains($0) })
                    }
                case .or:
                    pass = lowerIncluded.contains { tag in
                        combinedTags.contains(where: { $0.contains(tag) || tag.contains($0) })
                    }
                }
                if !pass { return false }
            }
        }

        if !excludedTags.isEmpty && !combinedTags.isEmpty {
            let lowerExcluded = excludedTags.map { $0.lowercased() }
            let hitExcluded: Bool
            switch excludedTagsMode {
            case .or:
                hitExcluded = lowerExcluded.contains { tag in
                    combinedTags.contains(where: { $0.contains(tag) || tag.contains($0) })
                }
            case .and:
                hitExcluded = lowerExcluded.allSatisfy { tag in
                    combinedTags.contains(where: { $0.contains(tag) || tag.contains($0) })
                }
            }
            if hitExcluded { return false }
        }

        if uploadDate == "Recently Added" {
            if Date().timeIntervalSince(manga.dateAdded) > 10 * 86400 { return false }
        }

        return true
    }
}

public enum SearchFilterCatalog: Sendable {
    public static let statuses: [String] = ["Ongoing", "Completed", "Hiatus", "Cancelled"]

    public static let formatTags: [String] = [
        "4-Koma", "Adaptation", "Anthology", "Award Winning", "Doujinshi",
        "Fan Colored", "Full Color", "Long Strip", "Official Colored",
        "Oneshot", "Self-Published", "User Created", "Web Comic"
    ]

    public static let genres: [String] = [
        "Action", "Adventure", "Boys' Love", "Comedy", "Crime",
        "Drama", "Fantasy", "Girls' Love", "Historical", "Horror",
        "Isekai", "Magical Girls", "Mecha", "Medical", "Mystery",
        "Philosophical", "Psychological", "Romance", "Sci-Fi",
        "Slice of Life", "Sports", "Superhero", "Thriller",
        "Tragedy", "Wuxia"
    ]

    public static let themes: [String] = [
        "Aliens", "Animals", "Cooking", "Crossdressing", "Delinquents",
        "Demons", "Genderswap", "Ghosts", "Gyaru", "Harem", "Mafia",
        "Magic", "Martial Arts", "Military", "Monster Girls", "Monsters",
        "Music", "Ninja", "Office Workers", "Police", "Post-Apocalyptic",
        "Reincarnation", "Reverse Harem", "Samurai", "School Life",
        "Supernatural", "Survival", "Time Travel", "Traditional Games",
        "Vampires", "Video Games", "Villainess", "Virtual Reality",
        "Zombies"
    ]

    public static let contentWarningTags: [String] = [
        "Gore", "Sexual Violence"
    ]

    public static let nsfwTags: [String] = [
        "Ecchi", "Erotica", "Smut", "Adult", "Hentai", "Uncensored",
        "Vanilla", "Yaoi", "Yuri", "Sole Female", "Sole Male", "Group",
        "Threesome", "Big Breasts", "Small Breasts", "Milf", "Femdom",
        "Netorare", "Cheating", "Romance 18+", "Maid", "Bunny Girl",
        "Elf", "Succubus", "Demon Girl", "Swimsuit", "Lingerie",
        "Stockings", "Glasses", "Tomboy", "Dark Skin", "Office Lady",
        "Nurse", "Ahegao", "Exhibitionism", "Voyeurism", "Tankoubon",
        "Artist CG", "Mosaic Censorship"
    ]

    public struct SourceFilterCapabilities: Sendable {
        public let sourceLabel: String
        public let badgeText: String
        public let supportsNativeTags: Bool
        public let supportsNativeAuthor: Bool
        public let supportsNativeYear: Bool
        public let supportsNativeContentRating: Bool
        public let supportsNativeType: Bool
        public let note: String

        public init(
            sourceLabel: String,
            badgeText: String,
            supportsNativeTags: Bool,
            supportsNativeAuthor: Bool,
            supportsNativeYear: Bool,
            supportsNativeContentRating: Bool,
            supportsNativeType: Bool,
            note: String
        ) {
            self.sourceLabel = sourceLabel
            self.badgeText = badgeText
            self.supportsNativeTags = supportsNativeTags
            self.supportsNativeAuthor = supportsNativeAuthor
            self.supportsNativeYear = supportsNativeYear
            self.supportsNativeContentRating = supportsNativeContentRating
            self.supportsNativeType = supportsNativeType
            self.note = note
        }
    }

    public static func capabilities(for source: SourceConfigRecord?) -> SourceFilterCapabilities {
        guard let source else {
            return SourceFilterCapabilities(
                sourceLabel: "All Sources",
                badgeText: "Hybrid Global Filters",
                supportsNativeTags: true,
                supportsNativeAuthor: true,
                supportsNativeYear: true,
                supportsNativeContentRating: true,
                supportsNativeType: true,
                note: "Sends native filters to MangaDex & WeebCentral, then refines results across all sources."
            )
        }
        let rt = source.runtime.uppercased()
        if rt == "MANGADEX" || source.baseUrl.lowercased().contains("mangadex.org") {
            return SourceFilterCapabilities(
                sourceLabel: source.name,
                badgeText: "Full API Filters",
                supportsNativeTags: true,
                supportsNativeAuthor: true,
                supportsNativeYear: true,
                supportsNativeContentRating: true,
                supportsNativeType: true,
                note: "All tags (AND/OR), ratings, status, author, year, type & sort query MangaDex directly."
            )
        }
        if source.id == "src-weebcentral" || source.baseUrl.lowercased().contains("weebcentral.com") {
            return SourceFilterCapabilities(
                sourceLabel: source.name,
                badgeText: "Native Web Filters",
                supportsNativeTags: true,
                supportsNativeAuthor: false,
                supportsNativeYear: false,
                supportsNativeContentRating: true,
                supportsNativeType: true,
                note: "Status, type, include/exclude tags, adult filter & sort query WeebCentral directly; other fields refine results."
            )
        }
        return SourceFilterCapabilities(
            sourceLabel: source.name,
            badgeText: "Smart Local Refinement",
            supportsNativeTags: false,
            supportsNativeAuthor: false,
            supportsNativeYear: false,
            supportsNativeContentRating: false,
            supportsNativeType: false,
            note: "\(source.name) uses keyword search; Genesis refines returned series with your active filters."
        )
    }
}

public struct SourceFilterTagOption: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var value: String
    public var count: Int?
    public var isNSFW: Bool

    public init(
        id: String? = nil,
        name: String,
        value: String? = nil,
        count: Int? = nil,
        isNSFW: Bool = false
    ) {
        let resolvedValue = (value?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? value!.trimmingCharacters(in: .whitespacesAndNewlines)
            : name
        self.id = id ?? "\(resolvedValue.lowercased())::\(name.lowercased())"
        self.name = name
        self.value = resolvedValue
        self.count = count
        self.isNSFW = isNSFW
    }
}

public struct SourceFilterSection: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var subtitle: String
    public var isNSFW: Bool
    public var defaultExpanded: Bool
    public var tags: [SourceFilterTagOption]

    public init(
        id: String,
        title: String,
        subtitle: String = "",
        isNSFW: Bool = false,
        defaultExpanded: Bool = true,
        tags: [SourceFilterTagOption]
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.isNSFW = isNSFW
        self.defaultExpanded = defaultExpanded
        self.tags = tags
    }
}

public struct SourceFilterSchema: Codable, Hashable, Sendable {
    public var sourceId: String
    public var sourceName: String
    public var fetchedAt: Date
    public var statuses: [String]
    public var types: [MangaTypeOption]
    public var supportsDemographics: Bool
    public var supportsContentRating: Bool
    public var supportsAuthor: Bool
    public var supportsYear: Bool
    public var supportsTagLogic: Bool
    public var supportsCustomTagInput: Bool
    public var sections: [SourceFilterSection]

    public init(
        sourceId: String,
        sourceName: String,
        fetchedAt: Date = Date(),
        statuses: [String] = [],
        types: [MangaTypeOption] = [],
        supportsDemographics: Bool = false,
        supportsContentRating: Bool = false,
        supportsAuthor: Bool = false,
        supportsYear: Bool = false,
        supportsTagLogic: Bool = false,
        supportsCustomTagInput: Bool = true,
        sections: [SourceFilterSection] = []
    ) {
        self.sourceId = sourceId
        self.sourceName = sourceName
        self.fetchedAt = fetchedAt
        self.statuses = statuses
        self.types = types
        self.supportsDemographics = supportsDemographics
        self.supportsContentRating = supportsContentRating
        self.supportsAuthor = supportsAuthor
        self.supportsYear = supportsYear
        self.supportsTagLogic = supportsTagLogic
        self.supportsCustomTagInput = supportsCustomTagInput
        self.sections = sections
    }

    public var totalTagCount: Int {
        sections.reduce(0) { $0 + $1.tags.count }
    }

    public var allTagNamesLowercased: Set<String> {
        Set(sections.flatMap(\.tags).map { $0.name.lowercased() })
    }

    public var valueByLowerName: [String: String] {
        var map: [String: String] = [:]
        for section in sections {
            for tag in section.tags {
                let key = tag.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if !key.isEmpty && map[key] == nil {
                    map[key] = tag.value
                }
            }
        }
        return map
    }
}

public struct SourceSearchQuery: Codable, Hashable, Sendable {
    public var query: String
    public var page: Int
    public var sort: SourceFeedSort
    public var includeNSFW: Bool
    public var status: String?
    public var genre: String?
    public var filters: SearchFilterState
    public var tagValueMap: [String: String]

    public init(
        query: String = "",
        page: Int = 1,
        sort: SourceFeedSort = .popular,
        includeNSFW: Bool = false,
        status: String? = nil,
        genre: String? = nil,
        filters: SearchFilterState = SearchFilterState(),
        tagValueMap: [String: String] = [:]
    ) {
        self.query = query
        self.page = max(1, page)
        self.sort = sort
        self.includeNSFW = includeNSFW
        self.status = status
        self.genre = genre
        self.filters = filters
        self.tagValueMap = tagValueMap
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
