import Foundation

public struct OfflineDownloadManager: Sendable {
    public init() {}

    public func sanitizedSegment(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let str = String(cleaned).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        if str.isEmpty { return "item" }
        return String(str.prefix(64))
    }

    public func relativeFolderPath(mangaId: String, chapterId: String) -> String {
        "OfflineChapters/\(sanitizedSegment(mangaId))/\(sanitizedSegment(chapterId))"
    }

    public func downloadChapter(
        mangaId: String,
        chapterId: String,
        sourceName: String,
        pages: [RemotePage],
        documentsDirectory: URL,
        onProgress: @escaping @Sendable (Int, Int) -> Void
    ) async throws -> String {
        guard !pages.isEmpty else {
            throw SourceRuntimeError.invalidResponse("No pages returned for offline download.")
        }

        let relPath = relativeFolderPath(mangaId: mangaId, chapterId: chapterId)
        let folderURL = documentsDirectory.appendingPathComponent(relPath, isDirectory: true)
        if FileManager.default.fileExists(atPath: folderURL.path) {
            try FileManager.default.removeItem(at: folderURL)
        }
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)

        var savedCount = 0
        for (idx, page) in pages.enumerated() {
            guard let url = URL(string: page.imageUrl) else { continue }
            var req = URLRequest(url: url, timeoutInterval: 25)
            SourceWebSession.shared.applySessionHeaders(to: &req)
            req.setValue("image/webp,image/png,image/jpeg,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")
            for (k, v) in page.headers {
                req.setValue(v, forHTTPHeaderField: k)
            }

            let (data, resp) = try await URLSession.shared.data(for: req)
            if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                let preview = String(data: data.prefix(8192), encoding: .utf8) ?? ""
                if SourceWebSession.isInteractiveChallenge(
                    statusCode: http.statusCode,
                    headers: http.allHeaderFields,
                    bodyText: preview
                ) {
                    throw SourceRuntimeError.interactiveVerificationRequired(
                        url: http.url ?? url,
                        sourceName: sourceName
                    )
                }
                continue
            }
            guard !data.isEmpty else { continue }

            let fileURL = folderURL.appendingPathComponent(String(format: "%04d.img", idx + 1))
            try data.write(to: fileURL, options: .atomic)
            savedCount += 1
            onProgress(idx + 1, pages.count)
        }

        guard savedCount > 0 else {
            try? FileManager.default.removeItem(at: folderURL)
            throw SourceRuntimeError.networkFailure("Unable to download chapter images.")
        }
        return relPath
    }

    public func downloadedPageURLs(relativeFolderPath: String, documentsDirectory: URL) -> [URL] {
        guard !relativeFolderPath.isEmpty else { return [] }
        let folderURL = documentsDirectory.appendingPathComponent(relativeFolderPath, isDirectory: true)
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return urls.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    public func deleteDownloadedChapter(relativeFolderPath: String, documentsDirectory: URL) throws {
        guard !relativeFolderPath.isEmpty else { return }
        let folderURL = documentsDirectory.appendingPathComponent(relativeFolderPath, isDirectory: true)
        if FileManager.default.fileExists(atPath: folderURL.path) {
            try FileManager.default.removeItem(at: folderURL)
        }
    }
}
