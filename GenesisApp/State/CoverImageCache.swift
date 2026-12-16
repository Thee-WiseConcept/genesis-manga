import CryptoKit
import Foundation
import GenesisCore
import UIKit

@MainActor
public final class CoverImageCache {
    public static let shared = CoverImageCache()

    private let memory = NSCache<NSString, UIImage>()
    public var authHeaderProvider: (@MainActor (String) -> [String: String])?

    private init() {
        memory.countLimit = 180
    }

    private var remoteCacheDirectory: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let dir = caches.appendingPathComponent("GenesisCovers", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private var customCoversDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("GenesisCustomCovers", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public func loadImage(for manga: MangaRecord) async -> UIImage? {
        let location = manga.effectiveCoverLocation
        guard !location.isEmpty else { return nil }

        if !location.lowercased().hasPrefix("http") {
            return loadLocalCustomCover(namedOrPath: location)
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
            return loadLocalCustomCover(namedOrPath: clean)
        }

        let cacheKey = cacheFilename(for: clean)
        if let hit = memory.object(forKey: cacheKey as NSString) {
            return hit
        }

        let diskURL = remoteCacheDirectory.appendingPathComponent(cacheKey)
        if let diskData = try? Data(contentsOf: diskURL),
           let diskImg = UIImage(data: diskData) {
            memory.setObject(diskImg, forKey: cacheKey as NSString)
            return diskImg
        }

        guard let url = URL(string: clean) else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 20)
        SourceWebSession.shared.applySessionHeaders(to: &req)

        if let referer, !referer.isEmpty {
            req.setValue(referer, forHTTPHeaderField: "Referer")
        } else if let scheme = url.scheme, let host = url.host {
            req.setValue("\(scheme)://\(host)/", forHTTPHeaderField: "Referer")
        }

        if let sourceId, let headers = authHeaderProvider?(sourceId) {
            for (k, v) in headers {
                req.setValue(v, forHTTPHeaderField: k)
            }
        }

        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let img = UIImage(data: data) else {
            return nil
        }

        memory.setObject(img, forKey: cacheKey as NSString)
        try? data.write(to: diskURL, options: .atomic)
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
        let destURL = customCoversDirectory.appendingPathComponent(filename)
        try jpegData.write(to: destURL, options: .atomic)
        memory.setObject(image, forKey: filename as NSString)
        return filename
    }

    public func deleteCustomCoverIfLocal(_ location: String?) {
        guard let location, !location.isEmpty, !location.lowercased().hasPrefix("http") else { return }
        memory.removeObject(forKey: location as NSString)
        let targetURL = location.hasPrefix("/")
            ? URL(fileURLWithPath: location)
            : customCoversDirectory.appendingPathComponent(location)
        try? FileManager.default.removeItem(at: targetURL)
    }

    public func totalRemoteCoverCacheBytes() -> Int64 {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: remoteCacheDirectory,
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
        let urls = (try? FileManager.default.contentsOfDirectory(at: remoteCacheDirectory, includingPropertiesForKeys: nil)) ?? []
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func loadLocalCustomCover(namedOrPath: String) -> UIImage? {
        if let hit = memory.object(forKey: namedOrPath as NSString) {
            return hit
        }
        let fileURL = namedOrPath.hasPrefix("/")
            ? URL(fileURLWithPath: namedOrPath)
            : customCoversDirectory.appendingPathComponent(namedOrPath)
        guard let data = try? Data(contentsOf: fileURL),
              let img = UIImage(data: data) else {
            return nil
        }
        memory.setObject(img, forKey: namedOrPath as NSString)
        return img
    }

    private func cacheFilename(for urlString: String) -> String {
        let digest = SHA256.hash(data: Data(urlString.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return "\(hex).img"
    }
}
