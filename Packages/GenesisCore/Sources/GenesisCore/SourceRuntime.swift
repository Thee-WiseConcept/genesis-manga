import Foundation
import JavaScriptCore

public enum SourceRuntimeError: Error, LocalizedError, Sendable {
    case unsupportedRuntime(String)
    case invalidURL(String)
    case networkFailure(String)
    case scriptError(String)
    case invalidResponse(String)
    case interactiveVerificationRequired(url: URL, sourceName: String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedRuntime(let msg): msg
        case .invalidURL(let url): "Invalid URL: \(url)"
        case .networkFailure(let msg): "Network error: \(msg)"
        case .scriptError(let msg): "Source script error: \(msg)"
        case .invalidResponse(let msg): "Invalid source response: \(msg)"
        case .interactiveVerificationRequired(_, let sourceName):
            "Site verification required for \(sourceName). Complete the check in WebView, then tap Done."
        }
    }
}

public protocol MangaSourceProvider: Sendable {
    var sourceConfig: SourceConfigRecord { get }
    func fetchFeed(query: SourceSearchQuery) async throws -> [RemoteMangaSummary]
    func fetchChapters(mangaUrl: String, mangaId: String) async throws -> [RemoteChapterSummary]
    func fetchPages(chapterUrl: String, chapterId: String) async throws -> [RemotePage]
    func fetchAvailableCovers(mangaUrl: String, mangaId: String) async -> [CoverArtOption]
    func fetchFilterSchema(forceRefresh: Bool) async -> SourceFilterSchema?
}

public extension MangaSourceProvider {
    func fetchAvailableCovers(mangaUrl: String, mangaId: String) async -> [CoverArtOption] {
        []
    }

    func fetchFilterSchema(forceRefresh: Bool) async -> SourceFilterSchema? {
        nil
    }
}

public actor SourceFilterSchemaCache {
    public static let shared = SourceFilterSchemaCache()
    private let defaultsKey = "genesis.sourceFilterSchemas.v1"
    private let ttl: TimeInterval = 24 * 60 * 60
    private var memory: [String: SourceFilterSchema] = [:]
    private var loadedFromDisk = false

    private func loadDiskIfNeeded() {
        guard !loadedFromDisk else { return }
        loadedFromDisk = true
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode([String: SourceFilterSchema].self, from: data) {
            memory = decoded
        }
    }

    public func get(sourceId: String, forceRefresh: Bool = false) -> SourceFilterSchema? {
        loadDiskIfNeeded()
        guard !forceRefresh, let cached = memory[sourceId] else { return nil }
        if Date().timeIntervalSince(cached.fetchedAt) > ttl {
            return nil
        }
        return cached
    }

    public func save(_ schema: SourceFilterSchema) {
        loadDiskIfNeeded()
        memory[schema.sourceId] = schema
        if let data = try? JSONEncoder().encode(memory) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }
}

// MARK: - Shared Browser Session & Challenge Detection

public final class SourceWebSession: @unchecked Sendable {
    public static let shared = SourceWebSession()

    private let lock = NSLock()
    private let uaKey = "genesis.webSession.userAgent"
    private let defaultUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"

    private init() {}

    public var userAgent: String {
        get {
            lock.lock()
            defer { lock.unlock() }
            if let saved = UserDefaults.standard.string(forKey: uaKey), !saved.isEmpty {
                return saved
            }
            return defaultUserAgent
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            let clean = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty {
                UserDefaults.standard.set(clean, forKey: uaKey)
            }
        }
    }

    public func applySessionHeaders(to request: inout URLRequest) {
        request.httpShouldHandleCookies = true
        if request.value(forHTTPHeaderField: "User-Agent") == nil {
            request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        }
        if request.value(forHTTPHeaderField: "Accept-Language") == nil {
            request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
        }
        if request.value(forHTTPHeaderField: "Cookie") == nil,
           let url = request.url,
           let cookies = HTTPCookieStorage.shared.cookies(for: url),
           !cookies.isEmpty {
            let fields = HTTPCookie.requestHeaderFields(with: cookies)
            for (k, v) in fields {
                request.setValue(v, forHTTPHeaderField: k)
            }
        }
    }

    public static func isInteractiveChallenge(statusCode: Int, headers: [AnyHashable: Any], bodyText: String) -> Bool {
        var normalizedHeaders: [String: String] = [:]
        for (k, v) in headers {
            normalizedHeaders["\(k)".lowercased()] = "\(v)".lowercased()
        }

        if let cfMitigated = normalizedHeaders["cf-mitigated"], cfMitigated.contains("challenge") {
            return true
        }

        guard statusCode == 403 || statusCode == 503 || statusCode == 429 else {
            return false
        }

        let lowerBody = String(bodyText.prefix(16_384)).lowercased()
        let markers = [
            "just a moment",
            "attention required",
            "challenges.cloudflare.com",
            "_cf_chl_opt",
            "cf-browser-verification",
            "cf-challenge",
            "challenge-platform",
            "verify you are human",
            "ddos-guard"
        ]
        if markers.contains(where: { lowerBody.contains($0) }) {
            return true
        }

        if (normalizedHeaders["server"] ?? "").contains("cloudflare"), lowerBody.contains("ray id") {
            return true
        }

        return false
    }
}

// MARK: - HTTP Helper for Sync JS Bridge & Async Swift Providers

private final class SyncHTTPBox: @unchecked Sendable {
    var text: String = ""
    var errorMessage: String?
    var challengeURL: URL?
}

public enum SourceHTTP {
    public static func authHeaders(for config: SourceConfigRecord) -> [String: String] {
        let user = config.authUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = config.authSecret.trimmingCharacters(in: .whitespacesAndNewlines)
        if !user.isEmpty {
            let raw = "\(user):\(secret)"
            let encoded = Data(raw.utf8).base64EncodedString()
            return ["Authorization": "Basic \(encoded)"]
        }
        guard !secret.isEmpty else { return [:] }
        if config.runtime.uppercased().contains("KOMGA") {
            return ["X-API-Key": secret]
        }
        return ["Authorization": "Bearer \(secret)"]
    }

    static func syncRequest(
        urlString: String,
        method: String,
        body: String?,
        headers: [String: String]?,
        onChallenge: ((URL) -> Void)? = nil
    ) -> String {
        guard let url = URL(string: urlString) else { return "" }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = method
        SourceWebSession.shared.applySessionHeaders(to: &req)
        if let headers {
            for (k, v) in headers {
                req.setValue(v, forHTTPHeaderField: k)
            }
        }
        if let body, !body.isEmpty {
            req.httpBody = body.data(using: .utf8)
        }

        let box = SyncHTTPBox()
        let sem = DispatchSemaphore(value: 0)
        URLSession.shared.dataTask(with: req) { data, resp, error in
            if let error {
                box.errorMessage = error.localizedDescription
            } else if let data {
                box.text = String(data: data, encoding: .utf8)
                    ?? String(decoding: data, as: UTF8.self)
            }
            if let http = resp as? HTTPURLResponse,
               SourceWebSession.isInteractiveChallenge(
                   statusCode: http.statusCode,
                   headers: http.allHeaderFields,
                   bodyText: box.text
               ) {
                box.challengeURL = http.url ?? url
            }
            sem.signal()
        }.resume()
        _ = sem.wait(timeout: .now() + 16)
        if let challengeURL = box.challengeURL {
            onChallenge?(challengeURL)
            return ""
        }
        return box.text
    }

    static func asyncData(
        url: URL,
        headers: [String: String] = [:],
        sourceName: String? = nil
    ) async throws -> Data {
        var req = URLRequest(url: url, timeoutInterval: 20)
        if url.host?.lowercased() == "api.mangadex.org" {
            req.setValue("Genesis-iOS/0.2.0", forHTTPHeaderField: "User-Agent")
        } else {
            SourceWebSession.shared.applySessionHeaders(to: &req)
        }
        for (k, v) in headers {
            req.setValue(v, forHTTPHeaderField: k)
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let preview = String(data: data.prefix(16_384), encoding: .utf8) ?? ""
            if SourceWebSession.isInteractiveChallenge(
                statusCode: http.statusCode,
                headers: http.allHeaderFields,
                bodyText: preview
            ) {
                throw SourceRuntimeError.interactiveVerificationRequired(
                    url: http.url ?? url,
                    sourceName: sourceName ?? url.host ?? "Source"
                )
            }
            throw SourceRuntimeError.networkFailure("HTTP \(http.statusCode) from \(url.host ?? url.absoluteString)")
        }
        return data
    }
}

public enum CoverRequestPolicy: Sendable {
    public static func isMangaDexHost(_ host: String?) -> Bool {
        guard let lower = host?.lowercased() else { return false }
        return lower.contains("mangadex.org") || lower.contains("mangadex.network")
    }

    public static func buildRequest(
        url: URL,
        referer: String? = nil,
        authHeaders: [String: String] = [:],
        includeReferer: Bool = true
    ) -> URLRequest {
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.setValue("image/avif,image/webp,image/apng,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")

        if isMangaDexHost(url.host) {
            req.httpShouldHandleCookies = false
            req.setValue("Genesis-iOS/0.2.0", forHTTPHeaderField: "User-Agent")
        } else {
            SourceWebSession.shared.applySessionHeaders(to: &req)
            if includeReferer {
                let cleanRef = referer?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if !cleanRef.isEmpty {
                    req.setValue(cleanRef, forHTTPHeaderField: "Referer")
                } else if let scheme = url.scheme, let host = url.host {
                    req.setValue("\(scheme)://\(host)/", forHTTPHeaderField: "Referer")
                }
            }
        }

        for (k, v) in authHeaders {
            req.setValue(v, forHTTPHeaderField: k)
        }
        return req
    }
}

// MARK: - JavaScriptCore User Source Runtime

public struct JavaScriptSourceProvider: MangaSourceProvider, Sendable {
    public let sourceConfig: SourceConfigRecord

    public init(sourceConfig: SourceConfigRecord) {
        self.sourceConfig = sourceConfig
    }

    public static let starterTemplateJS = """
    // Genesis JS Source Template (works with ANY HTML page or JSON API)
    var source = {
      name: "My Custom Site",
      baseUrl: "https://example.org",
      language: "EN",
      version: "1.0.0",
      isNSFW: false,

      getPopular: function(page) {
        // Return an array of { id, title, url, coverUrl, author, status, genres, isNSFW }
        return this.search("", page);
      },

      getLatest: function(page) {
        return this.search("", page);
      },

      search: function(query, page) {
        var url = this.baseUrl + "/search?q=" + genesis.encodeURIComponent(query || "") + "&page=" + (page || 1);
        var html = genesis.httpGet(url, { "Referer": this.baseUrl + "/" });
        // Example regex capture: <a href="(url)" title="(title)"><img src="(cover)"
        var matches = genesis.matchAll(html, "<a[^>]*href=\\"([^\\"]+)\\"[^>]*title=\\"([^\\"]+)\\"[^>]*>.*?<img[^>]*src=\\"([^\\"]+)\\"");
        return matches.map(function(m) {
          return {
            id: m[1],
            title: genesis.decodeHTML(m[2]),
            url: m[1].indexOf("http") === 0 ? m[1] : (source.baseUrl + m[1]),
            coverUrl: m[3],
            status: "Ongoing",
            genres: []
          };
        });
      },

      getChapters: function(mangaUrl, mangaId) {
        var html = genesis.httpGet(mangaUrl, { "Referer": this.baseUrl + "/" });
        var matches = genesis.matchAll(html, "<a[^>]*class=\\"chapter[^\\"]*\\"[^>]*href=\\"([^\\"]+)\\"[^>]*>(.*?)</a>");
        return matches.map(function(m, idx) {
          var label = genesis.stripTags(m[2]);
          var numMatch = label.match(/([0-9]+(?:\\.[0-9]+)?)/);
          return {
            id: m[1],
            url: m[1].indexOf("http") === 0 ? m[1] : (source.baseUrl + m[1]),
            name: label || ("Chapter " + (idx + 1)),
            chapterNumber: numMatch ? parseFloat(numMatch[1]) : (idx + 1),
            scanlator: source.name
          };
        });
      },

      getPages: function(chapterUrl, chapterId) {
        var html = genesis.httpGet(chapterUrl, { "Referer": this.baseUrl + "/" });
        var matches = genesis.matchAll(html, "<img[^>]*class=\\"page[^\\"]*\\"[^>]*src=\\"([^\\"]+)\\"");
        return matches.map(function(m, idx) {
          return {
            index: idx + 1,
            imageUrl: m[1],
            headers: { "Referer": chapterUrl }
          };
        });
      },

      // Optional: expose this site's live genres/tags directly inside Search Filters
      getFilters: function() {
        return {
          statuses: ["Ongoing", "Completed"],
          types: ["Manga", "Manhwa"],
          supportsCustomTagInput: true,
          sections: [
            {
              id: "genres",
              title: "Site Genres",
              tags: [
                { name: "Action", value: "action" },
                { name: "Fantasy", value: "fantasy" }
              ]
            }
          ]
        };
      }
    };
    """

    public static func inspectMetadata(scriptBody: String) -> (name: String?, baseUrl: String?, language: String?, version: String?, isNSFW: Bool?, accentHex: String?) {
        guard let ctx = JSContext() else { return (nil, nil, nil, nil, nil, nil) }
        registerBridge(in: ctx)
        ctx.evaluateScript(scriptBody)
        guard let src = ctx.objectForKeyedSubscript("source"), !src.isUndefined else {
            return (nil, nil, nil, nil, nil, nil)
        }
        let name = src.objectForKeyedSubscript("name")?.toString()
        let baseUrl = src.objectForKeyedSubscript("baseUrl")?.toString()
        let lang = src.objectForKeyedSubscript("language")?.toString()
        let ver = src.objectForKeyedSubscript("version")?.toString()
        let nsfwVal = src.objectForKeyedSubscript("isNSFW")
        let nsfw = (nsfwVal != nil && !nsfwVal!.isUndefined) ? nsfwVal!.toBool() : nil
        let accent = src.objectForKeyedSubscript("accentHex")?.toString()
        return (
            name == "undefined" ? nil : name,
            baseUrl == "undefined" ? nil : baseUrl,
            lang == "undefined" ? nil : lang,
            ver == "undefined" ? nil : ver,
            nsfw,
            accent == "undefined" ? nil : accent
        )
    }

    public func fetchFeed(query: SourceSearchQuery) async throws -> [RemoteMangaSummary] {
        let script = sourceConfig.scriptBody
        let cfg = sourceConfig
        return try await Task.detached(priority: .userInitiated) {
            let challengeBox = ChallengeCaptureBox()
            let ctx = try Self.makeContext(scriptBody: script, challengeBox: challengeBox)
            guard let sourceObj = ctx.objectForKeyedSubscript("source"), !sourceObj.isUndefined else {
                throw SourceRuntimeError.scriptError("Script must define a top-level `var source = { ... }` object.")
            }

            let trimmed = query.query.trimmingCharacters(in: .whitespacesAndNewlines)
            let includedTagValues = query.filters.includedTags.sorted().map {
                query.tagValueMap[$0.lowercased()] ?? $0
            }
            let excludedTagValues = query.filters.excludedTags.sorted().map {
                query.tagValueMap[$0.lowercased()] ?? $0
            }
            var jsFilters: [String: Any] = [
                "sortBy": query.filters.sortBy.rawValue,
                "includeNSFW": query.includeNSFW,
                "statuses": Array(query.filters.statuses),
                "demographics": query.filters.demographics.map(\.displayName),
                "types": query.filters.types.map(\.displayName),
                "includedTags": Array(query.filters.includedTags),
                "excludedTags": Array(query.filters.excludedTags),
                "includedTagValues": includedTagValues,
                "excludedTagValues": excludedTagValues,
                "includedTagsMode": query.filters.includedTagsMode.rawValue.uppercased(),
                "excludedTagsMode": query.filters.excludedTagsMode.rawValue.uppercased(),
                "author": query.filters.authorOrArtist
            ]
            if let yf = query.filters.yearFrom { jsFilters["yearFrom"] = yf }
            if let yt = query.filters.yearTo { jsFilters["yearTo"] = yt }

            let effectiveFeedSort = query.filters.sortBy == .popular ? query.sort : query.filters.sortBy.feedSort
            let resultValue: JSValue?
            if !trimmed.isEmpty {
                resultValue = try Self.callMethod("search", on: sourceObj, args: [trimmed, query.page, jsFilters], in: ctx, challengeBox: challengeBox, sourceName: cfg.name)
            } else if effectiveFeedSort == .latest, let fn = sourceObj.objectForKeyedSubscript("getLatest"), !fn.isUndefined {
                resultValue = try Self.callMethod("getLatest", on: sourceObj, args: [query.page, jsFilters], in: ctx, challengeBox: challengeBox, sourceName: cfg.name)
            } else {
                resultValue = try Self.callMethod("getPopular", on: sourceObj, args: [query.page, jsFilters], in: ctx, challengeBox: challengeBox, sourceName: cfg.name)
            }

            guard let rawArray = resultValue?.toObject() as? [[String: Any]] else {
                return []
            }

            return rawArray.compactMap { item -> RemoteMangaSummary? in
                guard let title = (item["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !title.isEmpty else { return nil }
                let rawURL = (item["url"] as? String) ?? ""
                let rawID = (item["id"] as? String) ?? (rawURL.isEmpty ? title : rawURL)
                let genres = (item["genres"] as? [String]) ?? []
                let themes = (item["themes"] as? [String]) ?? []
                let isNSFW = (item["isNSFW"] as? Bool) ?? cfg.isNSFW
                if !query.includeNSFW && isNSFW { return nil }

                let lastChapter: Double?
                if let lc = item["lastChapter"] as? Double {
                    lastChapter = lc
                } else if let lcNum = item["lastChapter"] as? NSNumber {
                    lastChapter = lcNum.doubleValue
                } else if let lcStr = item["lastChapter"] as? String {
                    lastChapter = Double(lcStr.trimmingCharacters(in: .whitespacesAndNewlines))
                } else {
                    lastChapter = nil
                }

                return RemoteMangaSummary(
                    id: rawID,
                    sourceId: cfg.id,
                    sourceName: cfg.name,
                    url: rawURL.isEmpty ? rawID : rawURL,
                    siteUrl: (item["siteUrl"] as? String) ?? (rawURL.hasPrefix("http") ? rawURL : cfg.baseUrl),
                    title: title,
                    author: (item["author"] as? String) ?? "Unknown",
                    synopsis: (item["synopsis"] as? String) ?? "",
                    genres: genres,
                    themes: themes,
                    status: (item["status"] as? String) ?? "Ongoing",
                    coverUrl: (item["coverUrl"] as? String) ?? "",
                    isNSFW: isNSFW,
                    referer: item["referer"] as? String,
                    lastChapterNumber: lastChapter
                )
            }
        }.value
    }

    public func fetchFilterSchema(forceRefresh: Bool = false) async -> SourceFilterSchema? {
        if let cached = await SourceFilterSchemaCache.shared.get(sourceId: sourceConfig.id, forceRefresh: forceRefresh) {
            return cached
        }
        let script = sourceConfig.scriptBody
        let cfg = sourceConfig
        let parsed: SourceFilterSchema? = await Task.detached(priority: .userInitiated) {
            let challengeBox = ChallengeCaptureBox()
            guard let ctx = try? Self.makeContext(scriptBody: script, challengeBox: challengeBox),
                  let sourceObj = ctx.objectForKeyedSubscript("source"),
                  !sourceObj.isUndefined,
                  let fn = sourceObj.objectForKeyedSubscript("getFilters"),
                  !fn.isUndefined else {
                return nil
            }
            guard let result = try? Self.callMethod("getFilters", on: sourceObj, args: [], in: ctx, challengeBox: challengeBox, sourceName: cfg.name),
                  let raw = result.toObject() as? [String: Any] else {
                return nil
            }
            return Self.parseFilterSchemaObject(raw, sourceId: cfg.id, sourceName: cfg.name)
        }.value

        if let parsed, parsed.totalTagCount > 0 || !parsed.statuses.isEmpty || !parsed.types.isEmpty {
            await SourceFilterSchemaCache.shared.save(parsed)
        }
        return parsed
    }

    public static func parseFilterSchemaObject(_ raw: [String: Any], sourceId: String, sourceName: String) -> SourceFilterSchema? {
        func parseTagsArray(_ array: [Any]?, defaultNSFW: Bool = false) -> [SourceFilterTagOption] {
            guard let array else { return [] }
            var out: [SourceFilterTagOption] = []
            var seen: Set<String> = []
            for item in array {
                if let str = item as? String {
                    let clean = str.trimmingCharacters(in: .whitespacesAndNewlines)
                    let key = clean.lowercased()
                    if !clean.isEmpty && !seen.contains(key) {
                        seen.insert(key)
                        out.append(SourceFilterTagOption(name: clean, value: clean, isNSFW: defaultNSFW))
                    }
                } else if let dict = item as? [String: Any],
                          let rawName = dict["name"] as? String {
                    let clean = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
                    let val = ((dict["value"] as? String) ?? (dict["id"] as? String) ?? clean)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    let key = clean.lowercased()
                    if !clean.isEmpty && !seen.contains(key) {
                        seen.insert(key)
                        let count = (dict["count"] as? Int) ?? (dict["count"] as? NSNumber)?.intValue
                        let isNSFW = (dict["isNSFW"] as? Bool) ?? defaultNSFW
                        out.append(SourceFilterTagOption(
                            id: dict["id"] as? String,
                            name: clean,
                            value: val.isEmpty ? clean : val,
                            count: count,
                            isNSFW: isNSFW
                        ))
                    }
                }
            }
            return out
        }

        var sections: [SourceFilterSection] = []
        if let rawSections = raw["sections"] as? [[String: Any]] {
            for (idx, sec) in rawSections.enumerated() {
                let title = ((sec["title"] as? String) ?? "Tags").trimmingCharacters(in: .whitespacesAndNewlines)
                let secId = ((sec["id"] as? String) ?? "\(sourceId)-sec-\(idx)").trimmingCharacters(in: .whitespacesAndNewlines)
                let isNSFW = (sec["isNSFW"] as? Bool) ?? false
                let subtitle = (sec["subtitle"] as? String) ?? (isNSFW ? "Source 18+ tags" : "Tap once = + Include · Tap twice = − Exclude")
                let defaultExpanded = (sec["defaultExpanded"] as? Bool) ?? (idx < 2)
                let tags = parseTagsArray(sec["tags"] as? [Any], defaultNSFW: isNSFW)
                if !tags.isEmpty {
                    sections.append(SourceFilterSection(
                        id: secId,
                        title: title.isEmpty ? "Tags" : title,
                        subtitle: subtitle,
                        isNSFW: isNSFW,
                        defaultExpanded: defaultExpanded,
                        tags: tags
                    ))
                }
            }
        }

        let shorthandMappings: [(key: String, id: String, title: String, isNSFW: Bool, expanded: Bool)] = [
            ("genres", "\(sourceId)-genres", "Genres", false, true),
            ("themes", "\(sourceId)-themes", "Themes", false, false),
            ("formats", "\(sourceId)-formats", "Format", false, false),
            ("tags", "\(sourceId)-tags", "\(sourceName) Tags", false, true),
            ("nsfwTags", "\(sourceId)-nsfw", "18+ / Adult Tags", true, true)
        ]
        for spec in shorthandMappings {
            let tags = parseTagsArray(raw[spec.key] as? [Any], defaultNSFW: spec.isNSFW)
            if !tags.isEmpty && !sections.contains(where: { $0.id == spec.id }) {
                sections.append(SourceFilterSection(
                    id: spec.id,
                    title: spec.title,
                    subtitle: spec.isNSFW ? "Source 18+ tags · visible while 18+ mode is enabled" : "Tap once = + Include · Tap twice = − Exclude",
                    isNSFW: spec.isNSFW,
                    defaultExpanded: spec.expanded,
                    tags: tags
                ))
            }
        }

        let statuses = ((raw["statuses"] as? [String]) ?? [])
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let rawTypes = (raw["types"] as? [String]) ?? []
        let types: [MangaTypeOption] = rawTypes.compactMap { str in
            let lower = str.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return MangaTypeOption.allCases.first {
                $0.rawValue.lowercased() == lower || $0.displayName.lowercased() == lower
            }
        }

        guard !sections.isEmpty || !statuses.isEmpty || !types.isEmpty else { return nil }

        return SourceFilterSchema(
            sourceId: sourceId,
            sourceName: sourceName,
            fetchedAt: Date(),
            statuses: statuses,
            types: types,
            supportsDemographics: (raw["supportsDemographics"] as? Bool) ?? false,
            supportsContentRating: (raw["supportsContentRating"] as? Bool) ?? false,
            supportsAuthor: (raw["supportsAuthor"] as? Bool) ?? false,
            supportsYear: (raw["supportsYear"] as? Bool) ?? false,
            supportsTagLogic: (raw["supportsTagLogic"] as? Bool) ?? false,
            supportsCustomTagInput: (raw["supportsCustomTagInput"] as? Bool) ?? true,
            sections: sections
        )
    }

    public func fetchChapters(mangaUrl: String, mangaId: String) async throws -> [RemoteChapterSummary] {
        let script = sourceConfig.scriptBody
        let cfg = sourceConfig
        return try await Task.detached(priority: .userInitiated) {
            let challengeBox = ChallengeCaptureBox()
            let ctx = try Self.makeContext(scriptBody: script, challengeBox: challengeBox)
            guard let sourceObj = ctx.objectForKeyedSubscript("source"), !sourceObj.isUndefined else {
                throw SourceRuntimeError.scriptError("Missing `source` object.")
            }

            let result = try Self.callMethod("getChapters", on: sourceObj, args: [mangaUrl, mangaId], in: ctx, challengeBox: challengeBox, sourceName: cfg.name)
            guard let rawArray = result?.toObject() as? [[String: Any]] else {
                return []
            }

            return rawArray.enumerated().map { idx, item in
                let name = (item["name"] as? String) ?? (item["title"] as? String) ?? "Chapter \(idx + 1)"
                let url = (item["url"] as? String) ?? ""
                let id = (item["id"] as? String) ?? (url.isEmpty ? "\(mangaId)-ch-\(idx + 1)" : url)
                let num: Double
                if let d = item["chapterNumber"] as? Double {
                    num = d
                } else if let n = item["chapterNumber"] as? NSNumber {
                    num = n.doubleValue
                } else {
                    num = Double(rawArray.count - idx)
                }

                return RemoteChapterSummary(
                    id: id,
                    url: url,
                    name: name,
                    chapterNumber: num,
                    scanlator: (item["scanlator"] as? String) ?? cfg.name,
                    uploadedAt: Date(),
                    pageCount: (item["pageCount"] as? Int) ?? 24
                )
            }
        }.value
    }

    public func fetchFilterSchema(forceRefresh: Bool = false) async -> SourceFilterSchema? {
        if let cached = await SourceFilterSchemaCache.shared.get(sourceId: sourceConfig.id, forceRefresh: forceRefresh) {
            return cached
        }
        let script = sourceConfig.scriptBody
        let cfg = sourceConfig
        let parsed: SourceFilterSchema? = await Task.detached(priority: .userInitiated) {
            let challengeBox = ChallengeCaptureBox()
            guard let ctx = try? Self.makeContext(scriptBody: script, challengeBox: challengeBox),
                  let sourceObj = ctx.objectForKeyedSubscript("source"),
                  !sourceObj.isUndefined,
                  let fn = sourceObj.objectForKeyedSubscript("getFilters"),
                  !fn.isUndefined else {
                return nil
            }
            guard let result = try? Self.callMethod("getFilters", on: sourceObj, args: [], in: ctx, challengeBox: challengeBox, sourceName: cfg.name),
                  let raw = result.toObject() as? [String: Any] else {
                return nil
            }
            return Self.parseFilterSchemaObject(raw, sourceId: cfg.id, sourceName: cfg.name)
        }.value

        if let parsed, parsed.totalTagCount > 0 || !parsed.statuses.isEmpty || !parsed.types.isEmpty {
            await SourceFilterSchemaCache.shared.save(parsed)
        }
        return parsed
    }

    public static func parseFilterSchemaObject(_ raw: [String: Any], sourceId: String, sourceName: String) -> SourceFilterSchema? {
        func parseTagsArray(_ array: [Any]?, defaultNSFW: Bool = false) -> [SourceFilterTagOption] {
            guard let array else { return [] }
            var out: [SourceFilterTagOption] = []
            var seen: Set<String> = []
            for item in array {
                if let str = item as? String {
                    let clean = str.trimmingCharacters(in: .whitespacesAndNewlines)
                    let key = clean.lowercased()
                    if !clean.isEmpty && !seen.contains(key) {
                        seen.insert(key)
                        out.append(SourceFilterTagOption(name: clean, value: clean, isNSFW: defaultNSFW))
                    }
                } else if let dict = item as? [String: Any],
                          let rawName = dict["name"] as? String {
                    let clean = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
                    let val = ((dict["value"] as? String) ?? (dict["id"] as? String) ?? clean)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    let key = clean.lowercased()
                    if !clean.isEmpty && !seen.contains(key) {
                        seen.insert(key)
                        let count = (dict["count"] as? Int) ?? (dict["count"] as? NSNumber)?.intValue
                        let isNSFW = (dict["isNSFW"] as? Bool) ?? defaultNSFW
                        out.append(SourceFilterTagOption(
                            id: dict["id"] as? String,
                            name: clean,
                            value: val.isEmpty ? clean : val,
                            count: count,
                            isNSFW: isNSFW
                        ))
                    }
                }
            }
            return out
        }

        var sections: [SourceFilterSection] = []
        if let rawSections = raw["sections"] as? [[String: Any]] {
            for (idx, sec) in rawSections.enumerated() {
                let title = ((sec["title"] as? String) ?? "Tags").trimmingCharacters(in: .whitespacesAndNewlines)
                let secId = ((sec["id"] as? String) ?? "\(sourceId)-sec-\(idx)").trimmingCharacters(in: .whitespacesAndNewlines)
                let isNSFW = (sec["isNSFW"] as? Bool) ?? false
                let subtitle = (sec["subtitle"] as? String) ?? (isNSFW ? "Source 18+ tags" : "Tap once = + Include · Tap twice = − Exclude")
                let defaultExpanded = (sec["defaultExpanded"] as? Bool) ?? (idx < 2)
                let tags = parseTagsArray(sec["tags"] as? [Any], defaultNSFW: isNSFW)
                if !tags.isEmpty {
                    sections.append(SourceFilterSection(
                        id: secId,
                        title: title.isEmpty ? "Tags" : title,
                        subtitle: subtitle,
                        isNSFW: isNSFW,
                        defaultExpanded: defaultExpanded,
                        tags: tags
                    ))
                }
            }
        }

        let shorthandMappings: [(key: String, id: String, title: String, isNSFW: Bool, expanded: Bool)] = [
            ("genres", "\(sourceId)-genres", "Genres", false, true),
            ("themes", "\(sourceId)-themes", "Themes", false, false),
            ("formats", "\(sourceId)-formats", "Format", false, false),
            ("tags", "\(sourceId)-tags", "\(sourceName) Tags", false, true),
            ("nsfwTags", "\(sourceId)-nsfw", "18+ / Adult Tags", true, true)
        ]
        for spec in shorthandMappings {
            let tags = parseTagsArray(raw[spec.key] as? [Any], defaultNSFW: spec.isNSFW)
            if !tags.isEmpty && !sections.contains(where: { $0.id == spec.id }) {
                sections.append(SourceFilterSection(
                    id: spec.id,
                    title: spec.title,
                    subtitle: spec.isNSFW ? "Source 18+ tags · visible while 18+ mode is enabled" : "Tap once = + Include · Tap twice = − Exclude",
                    isNSFW: spec.isNSFW,
                    defaultExpanded: spec.expanded,
                    tags: tags
                ))
            }
        }

        let statuses = ((raw["statuses"] as? [String]) ?? [])
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let rawTypes = (raw["types"] as? [String]) ?? []
        let types: [MangaTypeOption] = rawTypes.compactMap { str in
            let lower = str.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return MangaTypeOption.allCases.first {
                $0.rawValue.lowercased() == lower || $0.displayName.lowercased() == lower
            }
        }

        guard !sections.isEmpty || !statuses.isEmpty || !types.isEmpty else { return nil }

        return SourceFilterSchema(
            sourceId: sourceId,
            sourceName: sourceName,
            fetchedAt: Date(),
            statuses: statuses,
            types: types,
            supportsDemographics: (raw["supportsDemographics"] as? Bool) ?? false,
            supportsContentRating: (raw["supportsContentRating"] as? Bool) ?? false,
            supportsAuthor: (raw["supportsAuthor"] as? Bool) ?? false,
            supportsYear: (raw["supportsYear"] as? Bool) ?? false,
            supportsTagLogic: (raw["supportsTagLogic"] as? Bool) ?? false,
            supportsCustomTagInput: (raw["supportsCustomTagInput"] as? Bool) ?? true,
            sections: sections
        )
    }

    public func fetchPages(chapterUrl: String, chapterId: String) async throws -> [RemotePage] {
        let script = sourceConfig.scriptBody
        let cfg = sourceConfig
        return try await Task.detached(priority: .userInitiated) {
            let challengeBox = ChallengeCaptureBox()
            let ctx = try Self.makeContext(scriptBody: script, challengeBox: challengeBox)
            guard let sourceObj = ctx.objectForKeyedSubscript("source"), !sourceObj.isUndefined else {
                throw SourceRuntimeError.scriptError("Missing `source` object.")
            }

            let result = try Self.callMethod("getPages", on: sourceObj, args: [chapterUrl, chapterId], in: ctx, challengeBox: challengeBox, sourceName: cfg.name)
            if let urls = result?.toObject() as? [String] {
                let ref = chapterUrl.hasPrefix("http") ? chapterUrl : cfg.baseUrl
                return urls.enumerated().map { idx, u in
                    RemotePage(index: idx + 1, imageUrl: u, headers: ref.isEmpty ? [:] : ["Referer": ref])
                }
            }

            guard let rawArray = result?.toObject() as? [[String: Any]] else {
                return []
            }

            return rawArray.enumerated().compactMap { idx, item in
                guard let imageUrl = (item["imageUrl"] as? String) ?? (item["url"] as? String),
                      !imageUrl.isEmpty else { return nil }
                let headers = (item["headers"] as? [String: String]) ?? (cfg.baseUrl.isEmpty ? [:] : ["Referer": cfg.baseUrl])
                let pageIdx = (item["index"] as? Int) ?? (idx + 1)
                return RemotePage(index: pageIdx, imageUrl: imageUrl, headers: headers)
            }
        }.value
    }

    public func fetchAvailableCovers(mangaUrl: String, mangaId: String) async -> [CoverArtOption] {
        let script = sourceConfig.scriptBody
        let cfg = sourceConfig
        return (try? await Task.detached(priority: .userInitiated) {
            let challengeBox = ChallengeCaptureBox()
            let ctx = try Self.makeContext(scriptBody: script, challengeBox: challengeBox)
            guard let sourceObj = ctx.objectForKeyedSubscript("source"),
                  !sourceObj.isUndefined,
                  let fn = sourceObj.objectForKeyedSubscript("getCovers"),
                  !fn.isUndefined else {
                return [CoverArtOption]()
            }
            let result = try Self.callMethod("getCovers", on: sourceObj, args: [mangaUrl, mangaId], in: ctx, challengeBox: challengeBox, sourceName: cfg.name)
            if let urls = result?.toObject() as? [String] {
                return urls.enumerated().compactMap { idx, u -> CoverArtOption? in
                    let clean = u.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !clean.isEmpty else { return nil }
                    return CoverArtOption(
                        id: "js-cover-\(idx)",
                        imageUrl: clean,
                        label: "Cover #\(idx + 1)",
                        referer: cfg.baseUrl
                    )
                }
            }
            if let dicts = result?.toObject() as? [[String: Any]] {
                return dicts.enumerated().compactMap { idx, item -> CoverArtOption? in
                    let rawUrl = (item["imageUrl"] as? String) ?? (item["url"] as? String) ?? ""
                    let clean = rawUrl.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !clean.isEmpty else { return nil }
                    let label = (item["label"] as? String) ?? (item["volume"] as? String) ?? "Cover #\(idx + 1)"
                    let ref = (item["referer"] as? String) ?? cfg.baseUrl
                    return CoverArtOption(
                        id: "js-cover-\(idx)-\(clean.hashValue)",
                        imageUrl: clean,
                        label: label,
                        referer: ref
                    )
                }
            }
            return [CoverArtOption]()
        }.value) ?? []
    }

    // MARK: - Bridge Setup

    private final class ChallengeCaptureBox: @unchecked Sendable {
        private let lock = NSLock()
        private var _url: URL?

        var url: URL? {
            get {
                lock.lock()
                defer { lock.unlock() }
                return _url
            }
            set {
                lock.lock()
                defer { lock.unlock() }
                if _url == nil {
                    _url = newValue
                }
            }
        }
    }

    private static func makeContext(scriptBody: String, challengeBox: ChallengeCaptureBox? = nil) throws -> JSContext {
        guard !scriptBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SourceRuntimeError.scriptError("This source does not have a JS script attached yet.")
        }
        guard let ctx = JSContext() else {
            throw SourceRuntimeError.scriptError("Unable to initialize JavaScriptCore runtime.")
        }
        var capturedError: String?
        ctx.exceptionHandler = { _, exception in
            capturedError = exception?.toString() ?? "Unknown JavaScript error"
        }
        registerBridge(in: ctx, challengeBox: challengeBox)
        ctx.evaluateScript(scriptBody)
        if let capturedError {
            throw SourceRuntimeError.scriptError(capturedError)
        }
        return ctx
    }

    private static func callMethod(
        _ name: String,
        on object: JSValue,
        args: [Any],
        in ctx: JSContext,
        challengeBox: ChallengeCaptureBox? = nil,
        sourceName: String = "Source"
    ) throws -> JSValue? {
        var capturedError: String?
        ctx.exceptionHandler = { _, exception in
            capturedError = exception?.toString() ?? "JavaScript execution error"
        }
        let val = object.invokeMethod(name, withArguments: args)
        if let challengeURL = challengeBox?.url {
            throw SourceRuntimeError.interactiveVerificationRequired(url: challengeURL, sourceName: sourceName)
        }
        if let capturedError {
            throw SourceRuntimeError.scriptError(capturedError)
        }
        return val
    }

    private static func registerBridge(in ctx: JSContext, challengeBox: ChallengeCaptureBox? = nil) {
        let bridge = JSValue(newObjectIn: ctx)

        let httpGet: @convention(block) (String, [String: String]?) -> String = { url, headers in
            SourceHTTP.syncRequest(urlString: url, method: "GET", body: nil, headers: headers) { challengeURL in
                challengeBox?.url = challengeURL
            }
        }
        let httpPost: @convention(block) (String, String, [String: String]?) -> String = { url, body, headers in
            SourceHTTP.syncRequest(urlString: url, method: "POST", body: body, headers: headers) { challengeURL in
                challengeBox?.url = challengeURL
            }
        }
        let matchAll: @convention(block) (String, String) -> [[String]] = { text, pattern in
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else {
                return []
            }
            let nsText = text as NSString
            let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsText.length))
            return matches.map { match in
                (0..<match.numberOfRanges).map { idx in
                    let r = match.range(at: idx)
                    return r.location == NSNotFound ? "" : nsText.substring(with: r)
                }
            }
        }
        let stripTags: @convention(block) (String) -> String = { html in
            var s = html.replacingOccurrences(of: "<script[\\s\\S]*?</script>", with: " ", options: .regularExpression)
            s = s.replacingOccurrences(of: "<style[\\s\\S]*?</style>", with: " ", options: .regularExpression)
            s = s.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            s = decodeEntities(s)
            return s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let decodeHTML: @convention(block) (String) -> String = { text in
            decodeEntities(text)
        }
        let encodeComp: @convention(block) (String) -> String = { text in
            text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? text
        }
        let logBlock: @convention(block) (String) -> Void = { msg in
            print("[GenesisJS] \(msg)")
        }

        bridge?.setObject(httpGet, forKeyedSubscript: "httpGet" as NSString)
        bridge?.setObject(httpPost, forKeyedSubscript: "httpPost" as NSString)
        bridge?.setObject(matchAll, forKeyedSubscript: "matchAll" as NSString)
        bridge?.setObject(stripTags, forKeyedSubscript: "stripTags" as NSString)
        bridge?.setObject(decodeHTML, forKeyedSubscript: "decodeHTML" as NSString)
        bridge?.setObject(encodeComp, forKeyedSubscript: "encodeURIComponent" as NSString)
        bridge?.setObject(logBlock, forKeyedSubscript: "log" as NSString)

        ctx.setObject(bridge, forKeyedSubscript: "genesis" as NSString)
    }

    private static func decodeEntities(_ text: String) -> String {
        text.replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
    }
}

// MARK: - Official MangaDex v5 REST API Provider

private actor MangaDexTagCache {
    static let shared = MangaDexTagCache()
    private var tagUUIDByLowerName: [String: String] = [:]
    private var cachedSchema: SourceFilterSchema?

    func loadTagsIfNeeded(apiBase: String, sourceName: String, sourceId: String = "src-mangadex", forceRefresh: Bool = false) async -> [String: String] {
        if !forceRefresh && !tagUUIDByLowerName.isEmpty {
            return tagUUIDByLowerName
        }
        guard let url = URL(string: "\(apiBase)/manga/tag"),
              let data = try? await SourceHTTP.asyncData(url: url, sourceName: sourceName) else {
            return tagUUIDByLowerName
        }
        let parsed = MangaDexSourceProvider.parseTagSchemaResponse(data, sourceId: sourceId, sourceName: sourceName)
        if !parsed.tagMap.isEmpty {
            tagUUIDByLowerName = parsed.tagMap
        }
        if let schema = parsed.schema {
            cachedSchema = schema
            await SourceFilterSchemaCache.shared.save(schema)
        }
        return tagUUIDByLowerName
    }

    func loadSchema(apiBase: String, sourceId: String, sourceName: String, forceRefresh: Bool) async -> SourceFilterSchema? {
        if !forceRefresh {
            if let mem = cachedSchema {
                return mem
            }
            if let disk = await SourceFilterSchemaCache.shared.get(sourceId: sourceId, forceRefresh: false) {
                cachedSchema = disk
                return disk
            }
        }
        _ = await loadTagsIfNeeded(apiBase: apiBase, sourceName: sourceName, sourceId: sourceId, forceRefresh: true)
        return cachedSchema
    }
}

public struct MangaDexSourceProvider: MangaSourceProvider, Sendable {
    public let sourceConfig: SourceConfigRecord
    private let apiBase = "https://api.mangadex.org"

    public init(sourceConfig: SourceConfigRecord) {
        self.sourceConfig = sourceConfig
    }

    public static func parseTagSchemaResponse(
        _ data: Data,
        sourceId: String,
        sourceName: String
    ) -> (tagMap: [String: String], schema: SourceFilterSchema?) {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["data"] as? [[String: Any]] else {
            return ([:], nil)
        }
        var map: [String: String] = [:]
        var grouped: [String: [SourceFilterTagOption]] = [:]

        for entry in list {
            guard let id = entry["id"] as? String,
                  let attrs = entry["attributes"] as? [String: Any],
                  let nameMap = attrs["name"] as? [String: String] else { continue }
            for val in nameMap.values {
                let norm = val.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if !norm.isEmpty && map[norm] == nil {
                    map[norm] = id
                }
            }
            let englishName = (nameMap["en"] ?? nameMap.values.first ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !englishName.isEmpty else { continue }
            let group = ((attrs["group"] as? String) ?? "genre").lowercased()
            let option = SourceFilterTagOption(id: id, name: englishName, value: id, isNSFW: false)
            grouped[group, default: []].append(option)
        }

        let specs: [(group: String, id: String, title: String, subtitle: String, expanded: Bool)] = [
            ("genre", "md-genre", "Genres", "Live from MangaDex · tap once = + Include · twice = − Exclude", true),
            ("theme", "md-theme", "Themes", "Live from MangaDex · tap once = + Include · twice = − Exclude", true),
            ("format", "md-format", "Format", "MangaDex format tags · tap to Include/Exclude", false),
            ("content", "md-content", "Content Warnings", "Tap once = + Include · twice = − Exclude", true)
        ]

        var sections: [SourceFilterSection] = []
        for spec in specs {
            let sorted = (grouped[spec.group] ?? []).sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            if !sorted.isEmpty {
                sections.append(SourceFilterSection(
                    id: spec.id,
                    title: spec.title,
                    subtitle: spec.subtitle,
                    isNSFW: false,
                    defaultExpanded: spec.expanded,
                    tags: sorted
                ))
            }
        }

        let schema: SourceFilterSchema? = sections.isEmpty
            ? nil
            : SourceFilterSchema(
                sourceId: sourceId,
                sourceName: sourceName,
                fetchedAt: Date(),
                statuses: SearchFilterCatalog.statuses,
                types: MangaTypeOption.allCases,
                supportsDemographics: true,
                supportsContentRating: true,
                supportsAuthor: true,
                supportsYear: true,
                supportsTagLogic: true,
                supportsCustomTagInput: false,
                sections: sections
            )
        return (map, schema)
    }

    public func fetchFilterSchema(forceRefresh: Bool = false) async -> SourceFilterSchema? {
        await MangaDexTagCache.shared.loadSchema(
            apiBase: apiBase,
            sourceId: sourceConfig.id,
            sourceName: sourceConfig.name,
            forceRefresh: forceRefresh
        )
    }

    public static func buildFeedQueryItems(
        query: SourceSearchQuery,
        tagUUIDByName: [String: String] = [:],
        authorUUIDs: [String] = []
    ) -> [URLQueryItem] {
        var items: [URLQueryItem] = [
            URLQueryItem(name: "limit", value: "25"),
            URLQueryItem(name: "offset", value: "\((max(1, query.page) - 1) * 25)"),
            URLQueryItem(name: "includes[]", value: "cover_art"),
            URLQueryItem(name: "includes[]", value: "author"),
            URLQueryItem(name: "hasAvailableChapters", value: "true")
        ]

        let filters = query.filters
        let trimmed = query.query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            items.append(URLQueryItem(name: "title", value: trimmed))
        }

        let sortOption: SearchSortOption
        if filters.sortBy == .popular && query.sort == .latest {
            sortOption = .latest
        } else if filters.sortBy == .popular && !trimmed.isEmpty {
            sortOption = .relevance
        } else {
            sortOption = filters.sortBy
        }

        switch sortOption {
        case .popular:
            items.append(URLQueryItem(name: "order[followedCount]", value: "desc"))
        case .latest:
            items.append(URLQueryItem(name: "order[latestUploadedChapter]", value: "desc"))
        case .relevance:
            items.append(URLQueryItem(name: "order[relevance]", value: "desc"))
        case .rating:
            items.append(URLQueryItem(name: "order[rating]", value: "desc"))
        case .recentlyAdded:
            items.append(URLQueryItem(name: "order[createdAt]", value: "desc"))
        case .yearDesc:
            items.append(URLQueryItem(name: "order[year]", value: "desc"))
        case .yearAsc:
            items.append(URLQueryItem(name: "order[year]", value: "asc"))
        case .titleAsc:
            items.append(URLQueryItem(name: "order[title]", value: "asc"))
        }

        if !filters.contentRatings.isEmpty {
            let validRatings = filters.contentRatings.filter { query.includeNSFW || !$0.isNSFW }
            if validRatings.isEmpty {
                items.append(URLQueryItem(name: "contentRating[]", value: "safe"))
                items.append(URLQueryItem(name: "contentRating[]", value: "suggestive"))
            } else {
                for r in validRatings.sorted(by: { $0.rawValue < $1.rawValue }) {
                    items.append(URLQueryItem(name: "contentRating[]", value: r.rawValue))
                }
            }
        } else {
            items.append(URLQueryItem(name: "contentRating[]", value: "safe"))
            items.append(URLQueryItem(name: "contentRating[]", value: "suggestive"))
            if query.includeNSFW {
                items.append(URLQueryItem(name: "contentRating[]", value: "erotica"))
                items.append(URLQueryItem(name: "contentRating[]", value: "pornographic"))
            }
        }

        if !filters.statuses.isEmpty {
            for st in filters.statuses.sorted() {
                items.append(URLQueryItem(name: "status[]", value: st.lowercased()))
            }
        } else if let st = query.status, st != "Any" {
            items.append(URLQueryItem(name: "status[]", value: st.lowercased()))
        }

        if !filters.demographics.isEmpty {
            for demo in filters.demographics.sorted(by: { $0.rawValue < $1.rawValue }) {
                items.append(URLQueryItem(name: "publicationDemographic[]", value: demo.rawValue))
            }
        }

        if !filters.types.isEmpty {
            var langs: Set<String> = []
            for t in filters.types {
                switch t {
                case .manga: langs.insert("ja")
                case .manhwa: langs.insert("ko")
                case .manhua:
                    langs.insert("zh")
                    langs.insert("zh-hk")
                case .webtoon:
                    langs.insert("ko")
                case .oneShot, .doujinshi:
                    break
                }
            }
            for lang in langs.sorted() {
                items.append(URLQueryItem(name: "originalLanguage[]", value: lang))
            }
        }

        if let yf = filters.yearFrom, let yt = filters.yearTo, yf == yt {
            items.append(URLQueryItem(name: "year", value: "\(yf)"))
        }

        for aId in authorUUIDs {
            items.append(URLQueryItem(name: "authors[]", value: aId))
        }

        var includeUUIDs: [String] = []
        for tag in filters.includedTags.sorted() {
            if let uuid = tagUUIDByName[tag.lowercased()] {
                includeUUIDs.append(uuid)
            }
        }
        if !filters.includedTags.isEmpty && includeUUIDs.isEmpty,
           let gFallback = query.genre, !gFallback.isEmpty,
           let uuid = tagUUIDByName[gFallback.lowercased()] {
            includeUUIDs.append(uuid)
        } else if filters.includedTags.isEmpty,
                  let gFallback = query.genre, !gFallback.isEmpty,
                  let uuid = tagUUIDByName[gFallback.lowercased()] {
            includeUUIDs.append(uuid)
        }

        for typeOpt in filters.types {
            if typeOpt == .oneShot, let uuid = tagUUIDByName["oneshot"] {
                includeUUIDs.append(uuid)
            } else if typeOpt == .doujinshi, let uuid = tagUUIDByName["doujinshi"] {
                includeUUIDs.append(uuid)
            } else if typeOpt == .webtoon, let uuid = tagUUIDByName["long strip"] {
                includeUUIDs.append(uuid)
            }
        }

        if !includeUUIDs.isEmpty {
            for uuid in Set(includeUUIDs).sorted() {
                items.append(URLQueryItem(name: "includedTags[]", value: uuid))
            }
            items.append(URLQueryItem(name: "includedTagsMode", value: filters.includedTagsMode.rawValue.uppercased()))
        }

        var excludeUUIDs: [String] = []
        for tag in filters.excludedTags.sorted() {
            if let uuid = tagUUIDByName[tag.lowercased()] {
                excludeUUIDs.append(uuid)
            }
        }
        if !excludeUUIDs.isEmpty {
            for uuid in Set(excludeUUIDs).sorted() {
                items.append(URLQueryItem(name: "excludedTags[]", value: uuid))
            }
            items.append(URLQueryItem(name: "excludedTagsMode", value: filters.excludedTagsMode.rawValue.uppercased()))
        }

        if filters.uploadDate == "Today" || filters.uploadDate == "Last 7 days" {
            let days = filters.uploadDate == "Today" ? -1 : -7
            if let since = Calendar.current.date(byAdding: .day, value: days, to: Date()) {
                let df = DateFormatter()
                df.locale = Locale(identifier: "en_US_POSIX")
                df.timeZone = TimeZone(secondsFromGMT: 0)
                df.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
                items.append(URLQueryItem(name: "updatedAtSince", value: df.string(from: since)))
            }
        }

        return items
    }

    private func resolveAuthorUUIDs(name: String) async -> [String] {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty,
              var comps = URLComponents(string: "\(apiBase)/author") else {
            return []
        }
        comps.queryItems = [
            URLQueryItem(name: "name", value: clean),
            URLQueryItem(name: "limit", value: "5")
        ]
        guard let url = comps.url,
              let data = try? await SourceHTTP.asyncData(url: url, sourceName: sourceConfig.name),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["data"] as? [[String: Any]] else {
            return []
        }
        return list.compactMap { $0["id"] as? String }
    }

    public func fetchFeed(query: SourceSearchQuery) async throws -> [RemoteMangaSummary] {
        let needsTags = !query.filters.includedTags.isEmpty
            || !query.filters.excludedTags.isEmpty
            || !(query.genre?.isEmpty ?? true)
            || query.filters.types.contains(.oneShot)
            || query.filters.types.contains(.doujinshi)
            || query.filters.types.contains(.webtoon)

        let tagMap = needsTags
            ? await MangaDexTagCache.shared.loadTagsIfNeeded(apiBase: apiBase, sourceName: sourceConfig.name)
            : [:]
        let authorIds = !query.filters.authorOrArtist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? await resolveAuthorUUIDs(name: query.filters.authorOrArtist)
            : []

        var comps = URLComponents(string: "\(apiBase)/manga")!
        comps.queryItems = Self.buildFeedQueryItems(
            query: query,
            tagUUIDByName: tagMap,
            authorUUIDs: authorIds
        )
        guard let url = comps.url else { throw SourceRuntimeError.invalidURL(apiBase) }

        let data = try await SourceHTTP.asyncData(url: url, sourceName: sourceConfig.name)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["data"] as? [[String: Any]] else {
            throw SourceRuntimeError.invalidResponse("Unexpected MangaDex response")
        }

        let yearFrom = query.filters.yearFrom
        let yearTo = query.filters.yearTo

        return list.compactMap { entry -> RemoteMangaSummary? in
            guard let id = entry["id"] as? String,
                  let attrs = entry["attributes"] as? [String: Any] else { return nil }

            if yearFrom != nil || yearTo != nil, let entryYear = attrs["year"] as? Int {
                if let yf = yearFrom, entryYear < yf { return nil }
                if let yt = yearTo, entryYear > yt { return nil }
            }

            let titleMap = attrs["title"] as? [String: String] ?? [:]
            let altTitles = (attrs["altTitles"] as? [[String: String]]) ?? []
            let title = titleMap["en"]
                ?? titleMap.values.first
                ?? altTitles.compactMap({ $0["en"] }).first
                ?? "Untitled"

            let descMap = attrs["description"] as? [String: String] ?? [:]
            let synopsis = descMap["en"] ?? descMap.values.first ?? ""

            let statusRaw = (attrs["status"] as? String) ?? "ongoing"
            let rating = (attrs["contentRating"] as? String) ?? "safe"
            let isNSFW = (rating == "erotica" || rating == "pornographic")

            var genres: [String] = []
            var themes: [String] = []
            if let demoRaw = attrs["publicationDemographic"] as? String {
                let cleanDemo = demoRaw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if !cleanDemo.isEmpty && cleanDemo != "none" {
                    let capDemo = cleanDemo.prefix(1).uppercased() + cleanDemo.dropFirst()
                    if !genres.contains(where: { $0.caseInsensitiveCompare(capDemo) == .orderedSame }) {
                        genres.append(capDemo)
                    }
                }
            }
            if let tags = attrs["tags"] as? [[String: Any]] {
                for tag in tags {
                    if let tAttrs = tag["attributes"] as? [String: Any],
                       let nameMap = tAttrs["name"] as? [String: String],
                       let label = nameMap["en"] ?? nameMap.values.first {
                        let group = (tAttrs["group"] as? String) ?? "genre"
                        if group == "theme" {
                            themes.append(label)
                        } else {
                            genres.append(label)
                        }
                    }
                }
            }

            let rels = (entry["relationships"] as? [[String: Any]]) ?? []
            var author = "Unknown"
            var coverFile = ""
            for rel in rels {
                let type = rel["type"] as? String
                let rAttrs = rel["attributes"] as? [String: Any]
                if type == "author", let name = rAttrs?["name"] as? String {
                    author = name
                } else if type == "cover_art", let fileName = rAttrs?["fileName"] as? String {
                    coverFile = fileName
                }
            }
            let coverUrl = coverFile.isEmpty ? "" : "https://uploads.mangadex.org/covers/\(id)/\(coverFile).256.jpg"
            let lastChapter = (attrs["lastChapter"] as? String).flatMap { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) }

            return RemoteMangaSummary(
                id: id,
                sourceId: sourceConfig.id,
                sourceName: sourceConfig.name,
                url: id,
                siteUrl: "https://mangadex.org/title/\(id)",
                title: title,
                author: author,
                synopsis: synopsis,
                genres: genres,
                themes: themes,
                status: statusRaw.capitalized,
                coverUrl: coverUrl,
                isNSFW: isNSFW,
                referer: "https://mangadex.org/",
                lastChapterNumber: lastChapter
            )
        }
    }

    public func fetchChapters(mangaUrl: String, mangaId: String) async throws -> [RemoteChapterSummary] {
        let uuid = Self.extractUUID(mangaId: mangaId, mangaUrl: mangaUrl)
        let limit = 500
        let maxPages = 10
        var offset = 0
        var allChapters: [RemoteChapterSummary] = []
        var seenIds: Set<String> = []

        for _ in 0..<maxPages {
            var comps = URLComponents(string: "\(apiBase)/manga/\(uuid)/feed")!
            comps.queryItems = [
                URLQueryItem(name: "limit", value: "\(limit)"),
                URLQueryItem(name: "offset", value: "\(offset)"),
                URLQueryItem(name: "translatedLanguage[]", value: "en"),
                URLQueryItem(name: "includes[]", value: "scanlation_group"),
                URLQueryItem(name: "order[chapter]", value: "desc"),
                URLQueryItem(name: "contentRating[]", value: "safe"),
                URLQueryItem(name: "contentRating[]", value: "suggestive"),
                URLQueryItem(name: "contentRating[]", value: "erotica"),
                URLQueryItem(name: "contentRating[]", value: "pornographic")
            ]
            guard let url = comps.url else { throw SourceRuntimeError.invalidURL(apiBase) }

            let data = try await SourceHTTP.asyncData(url: url, sourceName: sourceConfig.name)
            let parsed = Self.parseChapterFeedPage(
                data: data,
                seenIds: &seenIds,
                fallbackStart: max(1, 5000 - offset)
            )
            allChapters.append(contentsOf: parsed.chapters)

            if parsed.rawCount == 0 || offset + parsed.rawCount >= parsed.total || parsed.rawCount < limit {
                break
            }
            offset += parsed.rawCount
        }
        return allChapters
    }

    public static func parseChapterFeedPage(
        data: Data,
        seenIds: inout Set<String>,
        fallbackStart: Int = 500
    ) -> (chapters: [RemoteChapterSummary], rawCount: Int, total: Int) {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["data"] as? [[String: Any]] else {
            return ([], 0, 0)
        }

        let total = (root["total"] as? Int) ?? list.count
        let iso = ISO8601DateFormatter()
        var out: [RemoteChapterSummary] = []
        var fallbackCounter = fallbackStart

        for ch in list {
            guard let id = ch["id"] as? String,
                  let attrs = ch["attributes"] as? [String: Any] else { continue }
            guard !seenIds.contains(id) else {
                fallbackCounter -= 1
                continue
            }
            seenIds.insert(id)

            let rawCh = (attrs["chapter"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let chStr = (rawCh?.isEmpty == false) ? rawCh! : "1"
            let num = Double(chStr) ?? Double(fallbackCounter)
            fallbackCounter -= 1
            let titlePart = (attrs["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let baseLabel = rawCh == nil ? "Oneshot" : "Ch. \(chStr)"
            let name = titlePart.isEmpty ? baseLabel : "\(baseLabel) — \(titlePart)"
            let pages = (attrs["pages"] as? Int) ?? 0
            if pages == 0 { continue }

            let rels = (ch["relationships"] as? [[String: Any]]) ?? []
            let groupName = rels.first(where: { ($0["type"] as? String) == "scanlation_group" })
                .flatMap { ($0["attributes"] as? [String: Any])?["name"] as? String }
                ?? "MangaDex"
            let published = (attrs["publishAt"] as? String).flatMap { iso.date(from: $0) } ?? Date()

            out.append(
                RemoteChapterSummary(
                    id: id,
                    url: id,
                    name: name,
                    chapterNumber: num,
                    scanlator: groupName,
                    uploadedAt: published,
                    pageCount: pages
                )
            )
        }
        return (out, list.count, total)
    }

    public func fetchAvailableCovers(mangaUrl: String, mangaId: String) async -> [CoverArtOption] {
        let uuid = Self.extractUUID(mangaId: mangaId, mangaUrl: mangaUrl)
        guard uuid.count >= 32 && uuid.contains("-") else { return [] }
        var comps = URLComponents(string: "\(apiBase)/cover")!
        comps.queryItems = [
            URLQueryItem(name: "manga[]", value: uuid),
            URLQueryItem(name: "limit", value: "40"),
            URLQueryItem(name: "order[volume]", value: "asc")
        ]
        guard let url = comps.url,
              let data = try? await SourceHTTP.asyncData(url: url, sourceName: sourceConfig.name),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["data"] as? [[String: Any]] else {
            return []
        }

        return list.enumerated().compactMap { idx, entry in
            guard let id = entry["id"] as? String,
                  let attrs = entry["attributes"] as? [String: Any],
                  let fileName = attrs["fileName"] as? String,
                  !fileName.isEmpty else { return nil }
            let vol = (attrs["volume"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let label = vol.isEmpty ? "Cover #\(idx + 1)" : "Vol. \(vol)"
            return CoverArtOption(
                id: id,
                imageUrl: "https://uploads.mangadex.org/covers/\(uuid)/\(fileName).512.jpg",
                label: label,
                referer: "https://mangadex.org/"
            )
        }
    }

    public func fetchPages(chapterUrl: String, chapterId: String) async throws -> [RemotePage] {
        let chUUID = Self.extractUUID(mangaId: chapterId, mangaUrl: chapterUrl)
        guard let url = URL(string: "\(apiBase)/at-home/server/\(chUUID)") else {
            throw SourceRuntimeError.invalidURL(chUUID)
        }
        let data = try await SourceHTTP.asyncData(url: url, sourceName: sourceConfig.name)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let baseUrl = root["baseUrl"] as? String,
              let chapter = root["chapter"] as? [String: Any],
              let hash = chapter["hash"] as? String else {
            throw SourceRuntimeError.invalidResponse("Missing MangaDex @Home chapter data")
        }

        let files = (chapter["data"] as? [String]) ?? (chapter["dataSaver"] as? [String]) ?? []
        let folder = (chapter["data"] as? [String]) != nil ? "data" : "data-saver"
        return files.enumerated().map { idx, file in
            RemotePage(
                index: idx + 1,
                imageUrl: "\(baseUrl)/\(folder)/\(hash)/\(file)",
                headers: ["Referer": "https://mangadex.org/"]
            )
        }
    }

    private static func extractUUID(mangaId: String, mangaUrl: String) -> String {
        let cleaned = mangaId.components(separatedBy: "::").last ?? mangaId
        if cleaned.count >= 32 && cleaned.contains("-") {
            return cleaned
        }
        return mangaUrl.split(separator: "/").last.map(String.init) ?? cleaned
    }
}

// MARK: - OPDS Atom Feed Provider (Self-Hosted Komga / Kavita / Libraries)

public struct OPDSSourceProvider: MangaSourceProvider, Sendable {
    public let sourceConfig: SourceConfigRecord

    public init(sourceConfig: SourceConfigRecord) {
        self.sourceConfig = sourceConfig
    }

    public func fetchFeed(query: SourceSearchQuery) async throws -> [RemoteMangaSummary] {
        guard let url = URL(string: sourceConfig.baseUrl) else {
            throw SourceRuntimeError.invalidURL(sourceConfig.baseUrl)
        }
        let data = try await SourceHTTP.asyncData(
            url: url,
            headers: SourceHTTP.authHeaders(for: sourceConfig),
            sourceName: sourceConfig.name
        )
        let xml = String(data: data, encoding: .utf8) ?? ""
        let entries = matches(in: xml, pattern: "<entry>([\\s\\S]*?)</entry>")
        let q = query.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return entries.enumerated().compactMap { idx, entryBody -> RemoteMangaSummary? in
            let block = entryBody.count > 1 ? entryBody[1] : ""
            let title = firstTag("title", in: block) ?? "Catalog Item \(idx + 1)"
            if !q.isEmpty && !title.lowercased().contains(q) { return nil }
            let id = firstTag("id", in: block) ?? "\(sourceConfig.id)-\(idx)"
            let summary = firstTag("summary", in: block) ?? ""
            let href = firstAttribute("href", matching: "rel=[\"'][^\"']*acquisition|subsection", in: block)
                ?? firstAttribute("href", matching: "<link", in: block)
                ?? sourceConfig.baseUrl
            let cover = firstAttribute("href", matching: "http://opds-spec.org/image", in: block) ?? ""

            return RemoteMangaSummary(
                id: id,
                sourceId: sourceConfig.id,
                sourceName: sourceConfig.name,
                url: resolve(href, base: sourceConfig.baseUrl),
                siteUrl: resolve(href, base: sourceConfig.baseUrl),
                title: title,
                author: firstTag("name", in: block) ?? "OPDS",
                synopsis: summary,
                coverUrl: cover.isEmpty ? "" : resolve(cover, base: sourceConfig.baseUrl)
            )
        }
    }

    public func fetchChapters(mangaUrl: String, mangaId: String) async throws -> [RemoteChapterSummary] {
        []
    }

    public func fetchPages(chapterUrl: String, chapterId: String) async throws -> [RemotePage] {
        []
    }

    private func matches(in text: String, pattern: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { m in
            (0..<m.numberOfRanges).map { i in
                let r = m.range(at: i)
                return r.location == NSNotFound ? "" : ns.substring(with: r)
            }
        }
    }

    private func firstTag(_ tag: String, in xml: String) -> String? {
        let hits = matches(in: xml, pattern: "<\(tag)[^>]*>([\\s\\S]*?)</\(tag)>")
        return hits.first?[safe: 1]?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func firstAttribute(_ attr: String, matching hint: String, in xml: String) -> String? {
        let links = matches(in: xml, pattern: "<link[^>]*>")
        for link in links {
            let raw = link[0]
            if raw.contains(hint) {
                let vals = matches(in: raw, pattern: "\(attr)=[\"']([^\"']+)[\"']")
                if let hit = vals.first?[safe: 1] { return hit }
            }
        }
        return nil
    }

    private func resolve(_ href: String, base: String) -> String {
        if href.hasPrefix("http") { return href }
        guard let baseURL = URL(string: base), let resolved = URL(string: href, relativeTo: baseURL) else {
            return href
        }
        return resolved.absoluteString
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

// MARK: - Self-Hosted Komga REST API Provider

public struct KomgaSourceProvider: MangaSourceProvider, Sendable {
    public let sourceConfig: SourceConfigRecord

    public init(sourceConfig: SourceConfigRecord) {
        self.sourceConfig = sourceConfig
    }

    private var cleanBase: String {
        var b = sourceConfig.baseUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        while b.hasSuffix("/") { b.removeLast() }
        if let range = b.range(of: "/opds/", options: .caseInsensitive) {
            b = String(b[..<range.lowerBound])
        }
        return b
    }

    public func fetchFeed(query: SourceSearchQuery) async throws -> [RemoteMangaSummary] {
        guard var comps = URLComponents(string: "\(cleanBase)/api/v1/series") else {
            throw SourceRuntimeError.invalidURL(sourceConfig.baseUrl)
        }
        var items: [URLQueryItem] = [
            URLQueryItem(name: "page", value: "\(max(0, query.page - 1))"),
            URLQueryItem(name: "size", value: "25")
        ]
        let trimmed = query.query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            items.append(URLQueryItem(name: "search", value: trimmed))
        }
        if query.sort == .latest {
            items.append(URLQueryItem(name: "sort", value: "lastModified,desc"))
        } else {
            items.append(URLQueryItem(name: "sort", value: "metadata.titleSort,asc"))
        }
        if !query.filters.includedTags.isEmpty {
            for tag in query.filters.includedTags.sorted() {
                let resolved = query.tagValueMap[tag.lowercased()] ?? tag
                items.append(URLQueryItem(name: "tag", value: resolved))
            }
        }
        comps.queryItems = items
        guard let url = comps.url else { throw SourceRuntimeError.invalidURL(sourceConfig.baseUrl) }

        let data = try await SourceHTTP.asyncData(
            url: url,
            headers: SourceHTTP.authHeaders(for: sourceConfig),
            sourceName: sourceConfig.name
        )
        return Self.parseSeriesResponse(data, sourceConfig: sourceConfig)
    }

    public func fetchFilterSchema(forceRefresh: Bool = false) async -> SourceFilterSchema? {
        if let cached = await SourceFilterSchemaCache.shared.get(sourceId: sourceConfig.id, forceRefresh: forceRefresh) {
            return cached
        }
        let headers = SourceHTTP.authHeaders(for: sourceConfig)
        async let genresData = try? SourceHTTP.asyncData(url: URL(string: "\(cleanBase)/api/v1/genres")!, headers: headers, sourceName: sourceConfig.name)
        async let tagsData = try? SourceHTTP.asyncData(url: URL(string: "\(cleanBase)/api/v1/tags")!, headers: headers, sourceName: sourceConfig.name)
        let gData = await genresData
        let tData = await tagsData
        guard let schema = Self.parseFilterArrays(genresData: gData, tagsData: tData, sourceId: sourceConfig.id, sourceName: sourceConfig.name) else {
            return nil
        }
        await SourceFilterSchemaCache.shared.save(schema)
        return schema
    }

    public static func parseFilterArrays(
        genresData: Data?,
        tagsData: Data?,
        sourceId: String,
        sourceName: String
    ) -> SourceFilterSchema? {
        func decodeStrings(_ data: Data?) -> [SourceFilterTagOption] {
            guard let data,
                  let arr = try? JSONSerialization.jsonObject(with: data) as? [String] else { return [] }
            var seen: Set<String> = []
            return arr.compactMap { raw in
                let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                let key = clean.lowercased()
                guard !clean.isEmpty, !seen.contains(key) else { return nil }
                seen.insert(key)
                return SourceFilterTagOption(name: clean, value: clean, isNSFW: false)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }

        var sections: [SourceFilterSection] = []
        let genres = decodeStrings(genresData)
        if !genres.isEmpty {
            sections.append(SourceFilterSection(
                id: "\(sourceId)-komga-genres",
                title: "Server Genres",
                subtitle: "Live from Komga · tap to Include/Exclude",
                isNSFW: false,
                defaultExpanded: true,
                tags: genres
            ))
        }
        let tags = decodeStrings(tagsData)
        if !tags.isEmpty {
            sections.append(SourceFilterSection(
                id: "\(sourceId)-komga-tags",
                title: "Server Tags",
                subtitle: "Live from Komga · tap to Include/Exclude",
                isNSFW: false,
                defaultExpanded: genres.isEmpty,
                tags: tags
            ))
        }
        guard !sections.isEmpty else { return nil }
        return SourceFilterSchema(
            sourceId: sourceId,
            sourceName: sourceName,
            fetchedAt: Date(),
            statuses: ["Ongoing", "Completed", "Hiatus", "Abandoned"],
            types: [],
            supportsDemographics: false,
            supportsContentRating: false,
            supportsAuthor: false,
            supportsYear: false,
            supportsTagLogic: false,
            supportsCustomTagInput: true,
            sections: sections
        )
    }

    public func fetchChapters(mangaUrl: String, mangaId: String) async throws -> [RemoteChapterSummary] {
        let seriesId = Self.extractID(mangaId: mangaId, mangaUrl: mangaUrl)
        guard var comps = URLComponents(string: "\(cleanBase)/api/v1/series/\(seriesId)/books") else {
            throw SourceRuntimeError.invalidURL(mangaUrl)
        }
        comps.queryItems = [
            URLQueryItem(name: "size", value: "500"),
            URLQueryItem(name: "sort", value: "metadata.numberSort,desc")
        ]
        guard let url = comps.url else { throw SourceRuntimeError.invalidURL(mangaUrl) }

        let data = try await SourceHTTP.asyncData(
            url: url,
            headers: SourceHTTP.authHeaders(for: sourceConfig),
            sourceName: sourceConfig.name
        )
        return Self.parseBooksResponse(data)
    }

    public func fetchPages(chapterUrl: String, chapterId: String) async throws -> [RemotePage] {
        let bookId = Self.extractID(mangaId: chapterId, mangaUrl: chapterUrl)
        guard let url = URL(string: "\(cleanBase)/api/v1/books/\(bookId)/pages") else {
            throw SourceRuntimeError.invalidURL(chapterUrl)
        }
        let data = try await SourceHTTP.asyncData(
            url: url,
            headers: SourceHTTP.authHeaders(for: sourceConfig),
            sourceName: sourceConfig.name
        )
        return Self.parsePagesResponse(data, bookId: bookId, sourceConfig: sourceConfig)
    }

    public func fetchAvailableCovers(mangaUrl: String, mangaId: String) async -> [CoverArtOption] {
        guard let books = try? await fetchChapters(mangaUrl: mangaUrl, mangaId: mangaId) else {
            return []
        }
        return books.prefix(30).map { book in
            CoverArtOption(
                id: "komga-book-\(book.id)",
                imageUrl: "\(cleanBase)/api/v1/books/\(book.url)/thumbnail",
                label: book.name,
                referer: cleanBase
            )
        }
    }

    public static func parseSeriesResponse(_ data: Data, sourceConfig: SourceConfigRecord) -> [RemoteMangaSummary] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = root["content"] as? [[String: Any]] else {
            return []
        }
        var base = sourceConfig.baseUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }

        return content.compactMap { entry in
            guard let id = entry["id"] as? String else { return nil }
            let meta = (entry["metadata"] as? [String: Any]) ?? [:]
            let title = (meta["title"] as? String) ?? (entry["name"] as? String) ?? id
            let summary = (meta["summary"] as? String) ?? ""
            let statusRaw = (meta["status"] as? String) ?? "ONGOING"
            let genres = (meta["genres"] as? [String]) ?? []
            let booksCount = (entry["booksCount"] as? Int) ?? 0
            let ageRating = (meta["ageRating"] as? Int) ?? 0

            return RemoteMangaSummary(
                id: id,
                sourceId: sourceConfig.id,
                sourceName: sourceConfig.name,
                url: id,
                siteUrl: "\(base)/series/\(id)",
                title: title,
                author: (meta["publisher"] as? String) ?? "Komga",
                synopsis: summary,
                genres: genres,
                themes: (meta["tags"] as? [String]) ?? [],
                status: statusRaw.capitalized,
                coverUrl: "\(base)/api/v1/series/\(id)/thumbnail",
                isNSFW: ageRating >= 18,
                referer: base,
                lastChapterNumber: booksCount > 0 ? Double(booksCount) : nil
            )
        }
    }

    public static func parseBooksResponse(_ data: Data) -> [RemoteChapterSummary] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = root["content"] as? [[String: Any]] else {
            return []
        }
        let iso = ISO8601DateFormatter()
        return content.enumerated().compactMap { idx, entry in
            guard let id = entry["id"] as? String else { return nil }
            let meta = (entry["metadata"] as? [String: Any]) ?? [:]
            let media = (entry["media"] as? [String: Any]) ?? [:]
            let numSort = (meta["numberSort"] as? Double) ?? Double(content.count - idx)
            let title = (meta["title"] as? String) ?? (entry["name"] as? String) ?? "Book \(idx + 1)"
            let pagesCount = max(1, (media["pagesCount"] as? Int) ?? 1)
            let published = (meta["releaseDate"] as? String).flatMap { iso.date(from: $0) } ?? Date()

            return RemoteChapterSummary(
                id: id,
                url: id,
                name: title,
                chapterNumber: numSort,
                scanlator: "Komga",
                uploadedAt: published,
                pageCount: pagesCount
            )
        }
    }

    public static func parsePagesResponse(
        _ data: Data,
        bookId: String,
        sourceConfig: SourceConfigRecord
    ) -> [RemotePage] {
        guard let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        var base = sourceConfig.baseUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        let headers = SourceHTTP.authHeaders(for: sourceConfig)

        return list.enumerated().map { idx, page in
            let num = (page["number"] as? Int) ?? (idx + 1)
            return RemotePage(
                index: num,
                imageUrl: "\(base)/api/v1/books/\(bookId)/pages/\(num)",
                headers: headers
            )
        }
    }

    private static func extractID(mangaId: String, mangaUrl: String) -> String {
        if !mangaUrl.isEmpty && !mangaUrl.contains("/") {
            return mangaUrl
        }
        let cleaned = mangaId.components(separatedBy: "::").last ?? mangaId
        return cleaned.split(separator: "/").last.map(String.init) ?? cleaned
    }
}

// MARK: - Self-Hosted Suwayomi (Tachidesk) REST API Provider

public struct SuwayomiSourceProvider: MangaSourceProvider, Sendable {
    public let sourceConfig: SourceConfigRecord

    public init(sourceConfig: SourceConfigRecord) {
        self.sourceConfig = sourceConfig
    }

    private var cleanBase: String {
        var b = sourceConfig.baseUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        while b.hasSuffix("/") { b.removeLast() }
        return b
    }

    public func fetchFeed(query: SourceSearchQuery) async throws -> [RemoteMangaSummary] {
        let headers = SourceHTTP.authHeaders(for: sourceConfig)
        let candidatePaths = [
            "\(cleanBase)/api/v1/category/0",
            "\(cleanBase)/api/v1/manga/list"
        ]
        var listData: Data?
        for path in candidatePaths {
            if let url = URL(string: path),
               let d = try? await SourceHTTP.asyncData(url: url, headers: headers, sourceName: sourceConfig.name) {
                listData = d
                break
            }
        }
        guard let data = listData else {
            throw SourceRuntimeError.networkFailure("Could not reach Suwayomi at \(cleanBase)")
        }
        let all = Self.parseMangaListResponse(data, sourceConfig: sourceConfig)
        let q = query.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return all }
        return all.filter { $0.title.lowercased().contains(q) || $0.author.lowercased().contains(q) }
    }

    public func fetchChapters(mangaUrl: String, mangaId: String) async throws -> [RemoteChapterSummary] {
        let id = Self.extractMangaId(mangaId: mangaId, mangaUrl: mangaUrl)
        guard let url = URL(string: "\(cleanBase)/api/v1/manga/\(id)/chapters?onlineFetch=false") else {
            throw SourceRuntimeError.invalidURL(mangaUrl)
        }
        let data = try await SourceHTTP.asyncData(
            url: url,
            headers: SourceHTTP.authHeaders(for: sourceConfig),
            sourceName: sourceConfig.name
        )
        return Self.parseChaptersResponse(data, mangaId: id)
    }

    public func fetchPages(chapterUrl: String, chapterId: String) async throws -> [RemotePage] {
        let parts = chapterUrl.components(separatedBy: "::")
        let mangaId: String
        let chIndex: String
        var pageCount: Int
        if parts.count >= 2 {
            mangaId = parts[0]
            chIndex = parts[1]
            pageCount = parts.count >= 3 ? (Int(parts[2]) ?? 0) : 0
        } else {
            let tail = chapterId.components(separatedBy: "::")
            mangaId = tail.first ?? "0"
            chIndex = tail.last ?? chapterUrl
            pageCount = 0
        }

        let headers = SourceHTTP.authHeaders(for: sourceConfig)
        if pageCount <= 0,
           let metaURL = URL(string: "\(cleanBase)/api/v1/manga/\(mangaId)/chapter/\(chIndex)"),
           let data = try? await SourceHTTP.asyncData(url: metaURL, headers: headers, sourceName: sourceConfig.name),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            pageCount = (obj["pageCount"] as? Int) ?? 0
        }
        guard pageCount > 0 else { return [] }

        return (0..<pageCount).map { idx in
            RemotePage(
                index: idx + 1,
                imageUrl: "\(cleanBase)/api/v1/manga/\(mangaId)/chapter/\(chIndex)/page/\(idx)",
                headers: headers
            )
        }
    }

    public static func parseMangaListResponse(_ data: Data, sourceConfig: SourceConfigRecord) -> [RemoteMangaSummary] {
        guard let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        var base = sourceConfig.baseUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }

        return list.compactMap { item in
            let idVal = (item["id"] as? Int).map(String.init) ?? (item["id"] as? String)
            guard let id = idVal, let title = item["title"] as? String else { return nil }
            let rawThumb = (item["thumbnailUrl"] as? String) ?? "/api/v1/manga/\(id)/thumbnail"
            let coverUrl = rawThumb.hasPrefix("http") ? rawThumb : "\(base)\(rawThumb.hasPrefix("/") ? "" : "/")\(rawThumb)"
            let genres = (item["genre"] as? [String]) ?? []

            return RemoteMangaSummary(
                id: id,
                sourceId: sourceConfig.id,
                sourceName: sourceConfig.name,
                url: id,
                siteUrl: "\(base)/manga/\(id)",
                title: title,
                author: (item["author"] as? String) ?? "Suwayomi",
                synopsis: (item["description"] as? String) ?? "",
                genres: genres,
                status: ((item["status"] as? String) ?? "Ongoing").capitalized,
                coverUrl: coverUrl,
                isNSFW: false,
                referer: base
            )
        }
    }

    public static func parseChaptersResponse(_ data: Data, mangaId: String) -> [RemoteChapterSummary] {
        guard let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return list.enumerated().map { idx, ch in
            let indexInt = (ch["index"] as? Int) ?? (idx + 1)
            let num = (ch["chapterNumber"] as? Double) ?? Double(indexInt)
            let name = (ch["name"] as? String) ?? "Chapter \(indexInt)"
            let pages = max(0, (ch["pageCount"] as? Int) ?? 0)
            let uploadMs = (ch["uploadDate"] as? Double) ?? (ch["uploadDate"] as? Int).map(Double.init) ?? 0
            let date = uploadMs > 0 ? Date(timeIntervalSince1970: uploadMs / 1000.0) : Date()

            return RemoteChapterSummary(
                id: "\(mangaId)-\(indexInt)",
                url: "\(mangaId)::\(indexInt)::\(pages)",
                name: name,
                chapterNumber: num,
                scanlator: (ch["scanlator"] as? String) ?? "Suwayomi",
                uploadedAt: date,
                pageCount: max(1, pages)
            )
        }
    }

    private static func extractMangaId(mangaId: String, mangaUrl: String) -> String {
        if !mangaUrl.isEmpty && !mangaUrl.contains("/") {
            return mangaUrl
        }
        let tail = mangaId.components(separatedBy: "::").last ?? mangaId
        return tail.split(separator: "/").last.map(String.init) ?? tail
    }
}

// MARK: - Unified Source Engine

public struct SourceEngine: Sendable {
    public init() {}

    public func canFetchLive(source: SourceConfigRecord) -> Bool {
        if !source.scriptBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return true
        }
        let rt = source.runtime.uppercased()
        if rt == "MANGADEX" || source.baseUrl.lowercased().contains("mangadex.org") {
            return true
        }
        if (rt == "OPDS" || rt == "KOMGA" || rt == "KOMGA API" || rt == "SUWAYOMI") && !source.baseUrl.contains(".example") {
            return true
        }
        return false
    }

    public func fetchFilterSchema(for source: SourceConfigRecord, forceRefresh: Bool = false) async -> SourceFilterSchema? {
        guard canFetchLive(source: source),
              let prov = try? provider(for: source) else {
            return nil
        }
        return await prov.fetchFilterSchema(forceRefresh: forceRefresh)
    }

    public func provider(for source: SourceConfigRecord) throws -> any MangaSourceProvider {
        if !source.scriptBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return JavaScriptSourceProvider(sourceConfig: source)
        }
        let rt = source.runtime.uppercased()
        if rt == "MANGADEX" || source.baseUrl.lowercased().contains("mangadex.org") {
            return MangaDexSourceProvider(sourceConfig: source)
        }
        if rt == "KOMGA" || rt == "KOMGA API" {
            return KomgaSourceProvider(sourceConfig: source)
        }
        if rt == "SUWAYOMI" {
            return SuwayomiSourceProvider(sourceConfig: source)
        }
        if rt == "OPDS" {
            return OPDSSourceProvider(sourceConfig: source)
        }
        throw SourceRuntimeError.unsupportedRuntime(
            "\"\(source.name)\" needs a custom JavaScript plugin (.js) or repo index before it can stream live chapters."
        )
    }

    public func fetchRepoIndex(from url: URL) async throws -> RepoIndexManifest {
        let data = try await SourceHTTP.asyncData(url: url)
        return try JSONDecoder().decode(RepoIndexManifest.self, from: data)
    }

    public func checkSourceHealth(source: SourceConfigRecord) async -> SourceHealthReport {
        guard canFetchLive(source: source) else {
            return SourceHealthReport(
                sourceId: source.id,
                sourceName: source.name,
                state: .untested,
                detail: "Needs JS script or repo"
            )
        }
        let start = Date()
        do {
            let prov = try provider(for: source)
            let items = try await prov.fetchFeed(
                query: SourceSearchQuery(
                    query: "",
                    page: 1,
                    sort: .popular,
                    includeNSFW: true
                )
            )
            let ms = max(1, Int(Date().timeIntervalSince(start) * 1000))
            if items.isEmpty {
                return SourceHealthReport(
                    sourceId: source.id,
                    sourceName: source.name,
                    state: .failing,
                    itemCount: 0,
                    latencyMs: ms,
                    detail: "0 titles returned"
                )
            }
            return SourceHealthReport(
                sourceId: source.id,
                sourceName: source.name,
                state: .healthy,
                itemCount: items.count,
                latencyMs: ms,
                detail: "\(items.count) titles · \(ms)ms"
            )
        } catch let err as SourceRuntimeError {
            let ms = max(1, Int(Date().timeIntervalSince(start) * 1000))
            switch err {
            case .interactiveVerificationRequired:
                return SourceHealthReport(
                    sourceId: source.id,
                    sourceName: source.name,
                    state: .needsWebView,
                    latencyMs: ms,
                    detail: "Needs WebView check"
                )
            default:
                return SourceHealthReport(
                    sourceId: source.id,
                    sourceName: source.name,
                    state: .failing,
                    latencyMs: ms,
                    detail: err.localizedDescription
                )
            }
        } catch {
            let ms = max(1, Int(Date().timeIntervalSince(start) * 1000))
            return SourceHealthReport(
                sourceId: source.id,
                sourceName: source.name,
                state: .failing,
                latencyMs: ms,
                detail: error.localizedDescription
            )
        }
    }

    @discardableResult
    public func installSourcesFromRepo(url: URL, into db: DatabaseManager) async throws -> [SourceConfigRecord] {
        let manifest = try await fetchRepoIndex(from: url)
        var installed: [SourceConfigRecord] = []

        for entry in manifest.sources {
            var script = ""
            if !entry.scriptUrl.isEmpty,
               let scriptURL = URL(string: entry.scriptUrl, relativeTo: url)?.absoluteURL {
                if let scriptData = try? await SourceHTTP.asyncData(url: scriptURL) {
                    script = String(data: scriptData, encoding: .utf8) ?? ""
                }
            }
            let record = SourceConfigRecord(
                id: entry.id,
                name: entry.name,
                repoName: manifest.name,
                language: entry.language,
                version: entry.version,
                runtime: script.isEmpty ? entry.runtime : "GenesisJS",
                baseUrl: entry.baseUrl,
                isNSFW: entry.isNSFW,
                isMain: false,
                isInstalled: true,
                accentHex: entry.accentHex,
                repoUrl: url.absoluteString,
                scriptUrl: entry.scriptUrl,
                scriptBody: script
            )
            try db.upsertSource(record)
            installed.append(record)
        }
        return installed
    }

    public func checkForUpdates(sources: [SourceConfigRecord]) async -> [SourceUpdateCandidate] {
        var updates: [SourceUpdateCandidate] = []
        let builtInById = Dictionary(uniqueKeysWithValues: BuiltInSources.all.map { ($0.id, $0) })

        // Cache manifests per unique repoUrl so we fetch each index.json once
        var repoCache: [String: RepoIndexManifest] = [:]
        let repoURLs = Set(sources.map(\.repoUrl).filter { !$0.isEmpty })
        for rUrlStr in repoURLs {
            if let rUrl = URL(string: rUrlStr), let manifest = try? await fetchRepoIndex(from: rUrl) {
                repoCache[rUrlStr] = manifest
            }
        }

        for src in sources where src.isInstalled {
            // 1. Check built-in catalog updates
            if let builtIn = builtInById[src.id] {
                if builtIn.version != src.version || builtIn.scriptBody != src.scriptBody {
                    updates.append(
                        SourceUpdateCandidate(
                            sourceId: src.id,
                            sourceName: src.name,
                            currentVersion: src.version,
                            latestVersion: builtIn.version,
                            newScriptBody: builtIn.scriptBody,
                            newScriptUrl: builtIn.scriptUrl,
                            newBaseUrl: builtIn.baseUrl,
                            reason: "Built-in definition updated"
                        )
                    )
                    continue
                }
            }

            // 2. Check remote repo index.json updates
            if !src.repoUrl.isEmpty,
               let manifest = repoCache[src.repoUrl],
               let repoURL = URL(string: src.repoUrl),
               let entry = manifest.sources.first(where: { $0.id == src.id }) {
                if entry.version != src.version {
                    var script = src.scriptBody
                    if !entry.scriptUrl.isEmpty,
                       let sURL = URL(string: entry.scriptUrl, relativeTo: repoURL)?.absoluteURL,
                       let data = try? await SourceHTTP.asyncData(url: sURL),
                       let fetched = String(data: data, encoding: .utf8), !fetched.isEmpty {
                        script = fetched
                    }
                    updates.append(
                        SourceUpdateCandidate(
                            sourceId: src.id,
                            sourceName: src.name,
                            currentVersion: src.version,
                            latestVersion: entry.version,
                            newScriptBody: script,
                            newScriptUrl: entry.scriptUrl,
                            newBaseUrl: entry.baseUrl,
                            reason: "\(manifest.name) v\(entry.version)"
                        )
                    )
                    continue
                }
            }

            // 3. Check standalone .js scriptUrl updates
            if src.repoUrl.isEmpty,
               !src.scriptUrl.isEmpty,
               let sURL = URL(string: src.scriptUrl),
               let data = try? await SourceHTTP.asyncData(url: sURL),
               let fetched = String(data: data, encoding: .utf8), !fetched.isEmpty {
                let meta = JavaScriptSourceProvider.inspectMetadata(scriptBody: fetched)
                let newVer = meta.version ?? src.version
                if fetched != src.scriptBody || newVer != src.version {
                    updates.append(
                        SourceUpdateCandidate(
                            sourceId: src.id,
                            sourceName: src.name,
                            currentVersion: src.version,
                            latestVersion: newVer == src.version ? "\(src.version)+" : newVer,
                            newScriptBody: fetched,
                            newScriptUrl: src.scriptUrl,
                            newBaseUrl: meta.baseUrl ?? src.baseUrl,
                            reason: "Remote script changed"
                        )
                    )
                }
            }
        }
        return updates
    }

    @discardableResult
    public func applyUpdates(_ updates: [SourceUpdateCandidate], into db: DatabaseManager) throws -> Int {
        var applied = 0
        for item in updates {
            try db.updateSourceInPlace(
                id: item.sourceId,
                version: item.latestVersion,
                scriptBody: item.newScriptBody,
                scriptUrl: item.newScriptUrl,
                baseUrl: item.newBaseUrl
            )
            applied += 1
        }
        return applied
    }

    @discardableResult
    public func installJSPlugin(
        name: String,
        baseUrl: String,
        scriptBody: String,
        scriptUrl: String = "",
        isNSFW: Bool = false,
        into db: DatabaseManager
    ) throws -> SourceConfigRecord {
        let meta = JavaScriptSourceProvider.inspectMetadata(scriptBody: scriptBody)
        let resolvedName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (meta.name ?? "Custom JS Source")
            : name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedBase = baseUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (meta.baseUrl ?? "")
            : baseUrl.trimmingCharacters(in: .whitespacesAndNewlines)

        return try db.addSource(
            name: resolvedName,
            repoURL: resolvedBase,
            runtime: "GenesisJS",
            language: meta.language ?? "EN",
            isNSFW: meta.isNSFW ?? isNSFW,
            scriptUrl: scriptUrl,
            scriptBody: scriptBody
        )
    }
}
