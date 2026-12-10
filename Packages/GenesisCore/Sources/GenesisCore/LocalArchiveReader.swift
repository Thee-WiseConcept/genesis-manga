import Foundation
import ZIPFoundation

public enum LocalArchiveError: Error, LocalizedError {
    case unreadableArchive
    case noImagesFound
    case pageOutOfBounds

    public var errorDescription: String? {
        switch self {
        case .unreadableArchive: "Unable to open CBZ/ZIP archive."
        case .noImagesFound: "No supported page images (.jpg, .png, .webp, .heic) found inside this archive."
        case .pageOutOfBounds: "Requested page index is out of bounds."
        }
    }
}

public struct LocalArchiveReader: Sendable {
    private static let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "webp", "gif", "heic"]

    public init() {}

    public func sortedImageEntries(in archiveURL: URL) throws -> [String] {
        let fileURL = archiveURL.isFileURL ? archiveURL : URL(fileURLWithPath: archiveURL.path)
        let archive = try Archive(url: fileURL, accessMode: .read)
        let names = archive.compactMap { entry -> String? in
            guard entry.type == .file else { return nil }
            let path = entry.path
            if path.contains("__MACOSX/") || (path as NSString).lastPathComponent.hasPrefix(".") {
                return nil
            }
            let ext = (path as NSString).pathExtension.lowercased()
            return Self.imageExtensions.contains(ext) ? path : nil
        }
        return names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    public func extractPageData(entryPath: String, from archiveURL: URL) throws -> Data {
        let fileURL = archiveURL.isFileURL ? archiveURL : URL(fileURLWithPath: archiveURL.path)
        let archive = try Archive(url: fileURL, accessMode: .read)
        guard let entry = archive[entryPath] else {
            throw LocalArchiveError.pageOutOfBounds
        }
        var data = Data()
        _ = try archive.extract(entry) { chunk in
            data.append(chunk)
        }
        return data
    }

    /// Copies a user-selected CBZ/ZIP file into the app's Documents/LocalManga directory for offline reading.
    public func copyToLocalLibrary(sourceURL: URL, documentsDirectory: URL) throws -> URL {
        let localDir = documentsDirectory.appendingPathComponent("LocalManga", isDirectory: true)
        try FileManager.default.createDirectory(at: localDir, withIntermediateDirectories: true)
        let dest = localDir.appendingPathComponent(sourceURL.lastPathComponent)
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }
        try FileManager.default.copyItem(at: sourceURL, to: dest)
        return dest
    }
}
