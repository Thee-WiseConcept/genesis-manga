import CryptoKit
import Foundation
import GenesisCore
import ImageIO
import UIKit

@MainActor
public final class CoverImageCache {
    public static let shared = CoverImageCache()

    private let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 220
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }()

    public var authHeaderProvider: (@MainActor (String) -> [String: String])?
    private let backend = CoverImageBackend()

    private init() {}

    public func cachedImage(for manga: MangaRecord) -> UIImage? {
        let location = manga.effectiveCoverLocation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !location.isEmpty else { return nil }
        let key = location.lowercased().hasPrefix("http")
            ? Self.cacheFilename(for: location)
            : location
        return memory.object(forKey: key as NSString)
    }

    public func loadImage(for manga: MangaRecord) async -> UIImage? {
        let location = manga.effectiveCoverLocation
        guard !location.isEmpty else { return nil }

        if !location.lowercased().hasPrefix("http") {
            return await loadLocalCustomCoverAsync(namedOrPath: location)
        }

        let referer = manga.siteUrl.isEmpty ? nil : manga.siteUrl
        return await loadImage(urlString: location, referer: referer, sourceId: manga.sourceId)
    }

    public func loadImage(
        urlString: String,
        referer: String? = nil,
        sourceId: String? = nil
    ) async -> UIImage? {
        let clean = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }

        if !clean.lowercased().hasPrefix("http") {
            return await loadLocalCustomCoverAsync(namedOrPath: clean)
        }

        let cacheKey = Self.cacheFilename(for: clean)
        if let hit = memory.object(forKey: cacheKey as NSString) {
            return hit
        }

        let authHeaders = sourceId.flatMap { authHeaderProvider?($0) } ?? [:]
        guard let img = await backend.loadRemote(
            urlString: clean,
            cacheKey: cacheKey,
            referer: referer,
            authHeaders: authHeaders
        ) else {
            return nil
        }

        memory.setObject(img, forKey: cacheKey as NSString, cost: Self.pixelCost(for: img))
        return img
    }

    public func saveCustomCoverData(_ data: Data, mangaId: String) throws -> String {
        guard let image = UIImage(data: data) else {
            throw SourceRuntimeError.invalidResponse("Selected file is not a supported image.")
        }
        let jpegData = image.jpegData(compressionQuality: 0.88) ?? data
        let safePrefix = mangaId
            .replacingOccurrences(of: ":", with: "_")
            .replacingOccurrences(of: "/", with: "_")
        let filename = "\(safePrefix)-\(UUID().uuidString.prefix(8)).jpg"
        let destURL = Self.customCoversDirectory().appendingPathComponent(filename)
        try jpegData.write(to: destURL, options: .atomic)
        memory.setObject(image, forKey: filename as NSString, cost: Self.pixelCost(for: image))
        return filename
    }

    public func deleteCustomCoverIfLocal(_ location: String?) {
        guard let location, !location.isEmpty, !location.lowercased().hasPrefix("http") else { return }
        memory.removeObject(forKey: location as NSString)
        let targetURL = location.hasPrefix("/")
            ? URL(fileURLWithPath: location)
            : Self.customCoversDirectory().appendingPathComponent(location)
        try? FileManager.default.removeItem(at: targetURL)
    }

    public func totalRemoteCoverCacheBytes() -> Int64 {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: Self.remoteCacheDirectory(),
            includingPropertiesForKeys: [.fileSizeKey]
        )) ?? []
        var total: Int64 = 0
        for url in urls {
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            total += Int64(size)
        }
        return total
    }

    public func clearRemoteDiskCache() {
        memory.removeAllObjects()
        let dir = Self.remoteCacheDirectory()
        let urls = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func loadLocalCustomCoverAsync(namedOrPath: String) async -> UIImage? {
        if let hit = memory.object(forKey: namedOrPath as NSString) {
            return hit
        }
        guard let img = await backend.loadLocal(namedOrPath: namedOrPath) else {
            return nil
        }
        memory.setObject(img, forKey: namedOrPath as NSString, cost: Self.pixelCost(for: img))
        return img
    }

    nonisolated static func remoteCacheDirectory() -> URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let dir = caches.appendingPathComponent("GenesisCovers", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    nonisolated static func customCoversDirectory() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("GenesisCustomCovers", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    nonisolated static func cacheFilename(for urlString: String) -> String {
        let digest = SHA256.hash(data: Data(urlString.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return "\(hex).img"
    }

    private static func pixelCost(for image: UIImage) -> Int {
        let w = max(1, Int(image.size.width * image.scale))
        let h = max(1, Int(image.size.height * image.scale))
        return w * h * 4
    }
}

private actor CoverImageBackend {
    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.httpMaximumConnectionsPerHost = 4
        cfg.timeoutIntervalForRequest = 15
        cfg.urlCache = nil
        return URLSession(configuration: cfg)
    }()

    private var inFlight: [String: Task<UIImage?, Never>] = [:]
    private let maxConcurrentFetches = 4
    private var activeFetches = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func loadLocal(namedOrPath: String) async -> UIImage? {
        let fileURL = namedOrPath.hasPrefix("/")
            ? URL(fileURLWithPath: namedOrPath)
            : CoverImageCache.customCoversDirectory().appendingPathComponent(namedOrPath)
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return Self.decodeDownsampled(data: data, maxPixelSize: 560)
    }

    func loadRemote(
        urlString: String,
        cacheKey: String,
        referer: String?,
        authHeaders: [String: String]
    ) async -> UIImage? {
        if let existing = inFlight[cacheKey] {
            return await existing.value
        }

        let task = Task<UIImage?, Never> {
            await self.performRemoteLoad(
                urlString: urlString,
                cacheKey: cacheKey,
                referer: referer,
                authHeaders: authHeaders
            )
        }
        inFlight[cacheKey] = task
        let image = await task.value
        inFlight.removeValue(forKey: cacheKey)
        return image
    }

    private func performRemoteLoad(
        urlString: String,
        cacheKey: String,
        referer: String?,
        authHeaders: [String: String]
    ) async -> UIImage? {
        let diskURL = CoverImageCache.remoteCacheDirectory().appendingPathComponent(cacheKey)
        if let diskData = try? Data(contentsOf: diskURL),
           let diskImg = Self.decodeDownsampled(data: diskData, maxPixelSize: 560) {
            return diskImg
        }

        guard let url = URL(string: urlString) else { return nil }

        await acquireSlot()
        defer { releaseSlot() }

        let primaryReq = CoverRequestPolicy.buildRequest(
            url: url,
            referer: referer,
            authHeaders: authHeaders,
            includeReferer: true
        )

        var fetchOutcome = await executeFetch(primaryReq)

        if let status = fetchOutcome.statusCode,
           (status == 403 || status == 404),
           !CoverRequestPolicy.isMangaDexHost(url.host) {
            let noRefReq = CoverRequestPolicy.buildRequest(
                url: url,
                referer: referer,
                authHeaders: authHeaders,
                includeReferer: false
            )
            fetchOutcome = await executeFetch(noRefReq)
        } else if fetchOutcome.statusCode == 429 {
            try? await Task.sleep(for: .milliseconds(450))
            fetchOutcome = await executeFetch(primaryReq)
        }

        guard let data = fetchOutcome.data,
              let img = Self.decodeDownsampled(data: data, maxPixelSize: 560) else {
            return nil
        }

        try? data.write(to: diskURL, options: .atomic)
        return img
    }

    private func executeFetch(_ request: URLRequest) async -> (data: Data?, statusCode: Int?) {
        guard let (data, resp) = try? await session.data(for: request),
              let http = resp as? HTTPURLResponse else {
            return (nil, nil)
        }
        if (200...299).contains(http.statusCode), !data.isEmpty {
            return (data, http.statusCode)
        }
        return (nil, http.statusCode)
    }

    private func acquireSlot() async {
        if activeFetches < maxConcurrentFetches {
            activeFetches += 1
            return
        }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    private func releaseSlot() {
        if !waiters.isEmpty {
            let next = waiters.removeFirst()
            next.resume()
        } else {
            activeFetches = max(0, activeFetches - 1)
        }
    }

    private static func decodeDownsampled(data: Data, maxPixelSize: CGFloat) -> UIImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        if let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) {
            let thumbOptions: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
            ]
            if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) {
                return UIImage(cgImage: cgImage)
            }
        }
        return UIImage(data: data)
    }
}
