import Foundation

public enum TrackerProvider: String, CaseIterable, Codable, Sendable, Identifiable {
    case anilist
    case mal

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .anilist: "AniList"
        case .mal: "MyAnimeList"
        }
    }
}

public struct TrackerSearchResult: Codable, Hashable, Sendable, Identifiable {
    public let id: Int
    public let service: TrackerProvider
    public let title: String
    public let chapters: Int?
    public let coverUrl: String
    public let status: String

    public init(
        id: Int,
        service: TrackerProvider,
        title: String,
        chapters: Int? = nil,
        coverUrl: String = "",
        status: String = ""
    ) {
        self.id = id
        self.service = service
        self.title = title
        self.chapters = chapters
        self.coverUrl = coverUrl
        self.status = status
    }
}

public struct TrackerAccountProfile: Codable, Hashable, Sendable {
    public let service: TrackerProvider
    public let username: String
    public let avatarUrl: String

    public init(service: TrackerProvider, username: String, avatarUrl: String = "") {
        self.service = service
        self.username = username
        self.avatarUrl = avatarUrl
    }
}

public struct MALOAuthTokenResponse: Codable, Sendable {
    public let accessToken: String
    public let refreshToken: String
    public let expiresIn: Int

    public init(accessToken: String, refreshToken: String = "", expiresIn: Int = 2_592_000) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresIn = expiresIn
    }
}

public struct TrackerService: Sendable {
    public init() {}

    public func buildAniListProgressMutationPayload(mediaId: Int, chapter: Int, completed: Bool) -> [String: Any] {
        let query = """
        mutation ($mediaId: Int, $progress: Int, $status: MediaListStatus) {
          SaveMediaListEntry(mediaId: $mediaId, progress: $progress, status: $status) {
            id
            progress
            status
          }
        }
        """
        let status = completed ? "COMPLETED" : "CURRENT"
        return [
            "query": query,
            "variables": [
                "mediaId": mediaId,
                "progress": max(0, chapter),
                "status": status
            ] as [String: Any]
        ]
    }

    // MARK: - AniList GraphQL

    public func verifyAniListToken(_ token: String) async throws -> TrackerAccountProfile {
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            throw SourceRuntimeError.invalidResponse("Enter your AniList personal access token.")
        }
        let body: [String: Any] = ["query": "query { Viewer { id name avatar { medium } } }"]
        let root = try await postAniList(body: body, token: clean)
        guard let data = root["data"] as? [String: Any],
              let viewer = data["Viewer"] as? [String: Any],
              let name = viewer["name"] as? String else {
            throw SourceRuntimeError.invalidResponse("AniList token could not be verified.")
        }
        let avatar = ((viewer["avatar"] as? [String: Any])?["medium"] as? String) ?? ""
        return TrackerAccountProfile(service: .anilist, username: name, avatarUrl: avatar)
    }

    public func searchAniList(query: String, token: String?) async throws -> [TrackerSearchResult] {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return [] }
        let gql = """
        query ($search: String) {
          Page(page: 1, perPage: 12) {
            media(search: $search, type: MANGA) {
              id
              title { english romaji }
              chapters
              status
              coverImage { medium }
            }
          }
        }
        """
        let body: [String: Any] = ["query": gql, "variables": ["search": clean]]
        let root = try await postAniList(body: body, token: token)
        let data = root["data"] as? [String: Any]
        let page = data?["Page"] as? [String: Any]
        let list = page?["media"] as? [[String: Any]] ?? []
        return list.compactMap { item in
            guard let id = item["id"] as? Int else { return nil }
            let tMap = item["title"] as? [String: Any]
            let title = (tMap?["english"] as? String) ?? (tMap?["romaji"] as? String) ?? "Manga #\(id)"
            let ch = item["chapters"] as? Int
            let cover = ((item["coverImage"] as? [String: Any])?["medium"] as? String) ?? ""
            let st = (item["status"] as? String) ?? ""
            return TrackerSearchResult(id: id, service: .anilist, title: title, chapters: ch, coverUrl: cover, status: st)
        }
    }

    public func syncAniListProgress(mediaId: Int, chapter: Int, completed: Bool, token: String) async throws {
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            throw SourceRuntimeError.invalidResponse("Connect AniList in Settings -> Tracking first.")
        }
        let body = buildAniListProgressMutationPayload(mediaId: mediaId, chapter: chapter, completed: completed)
        _ = try await postAniList(body: body, token: clean)
    }

    public func fetchAlternateTitles(for title: String) async -> [String] {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return [] }
        let gql = """
        query ($search: String) {
          Page(page: 1, perPage: 3) {
            media(search: $search, type: MANGA) {
              title { english romaji native }
              synonyms
            }
          }
        }
        """
        let body: [String: Any] = ["query": gql, "variables": ["search": clean]]
        guard let root = try? await postAniList(body: body, token: nil),
              let data = root["data"] as? [String: Any],
              let page = data["Page"] as? [String: Any],
              let list = page["media"] as? [[String: Any]] else {
            return []
        }

        let baseNorm = TitleSimilarity.normalize(clean)
        var seenNorms: Set<String> = [baseNorm]
        var alts: [String] = []

        func consider(_ raw: String?) {
            guard let t = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return }
            let norm = TitleSimilarity.normalize(t)
            guard !norm.isEmpty, !seenNorms.contains(norm) else { return }
            seenNorms.insert(norm)
            alts.append(t)
        }

        for entry in list {
            if let tMap = entry["title"] as? [String: Any] {
                consider(tMap["english"] as? String)
                consider(tMap["romaji"] as? String)
            }
            if let syns = entry["synonyms"] as? [String] {
                for s in syns.prefix(2) {
                    consider(s)
                }
            }
            if alts.count >= 3 { break }
        }
        return Array(alts.prefix(3))
    }

    private func postAniList(body: [String: Any], token: String?) async throws -> [String: Any] {
        guard let url = URL(string: "https://graphql.anilist.co") else {
            throw SourceRuntimeError.invalidURL("https://graphql.anilist.co")
        }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token, !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            req.setValue("Bearer \(token.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw SourceRuntimeError.networkFailure("AniList HTTP \(http.statusCode)")
        }
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SourceRuntimeError.invalidResponse("Invalid AniList JSON response")
        }
        return root
    }

    // MARK: - MyAnimeList API v2

    public func verifyMALToken(_ token: String) async throws -> TrackerAccountProfile {
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let url = URL(string: "https://api.myanimelist.net/v2/users/@me") else {
            throw SourceRuntimeError.invalidResponse("Enter your MyAnimeList OAuth token.")
        }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.setValue("Bearer \(clean)", forHTTPHeaderField: "Authorization")
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw SourceRuntimeError.networkFailure("MyAnimeList HTTP \(http.statusCode)")
        }
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let name = root["name"] as? String else {
            throw SourceRuntimeError.invalidResponse("Could not verify MyAnimeList account.")
        }
        return TrackerAccountProfile(service: .mal, username: name, avatarUrl: (root["picture"] as? String) ?? "")
    }

    public func searchMAL(query: String, token: String) async throws -> [TrackerSearchResult] {
        let cleanTok = token.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanQ = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTok.isEmpty else {
            throw SourceRuntimeError.invalidResponse("Connect MyAnimeList in Settings -> Tracking first.")
        }
        guard !cleanQ.isEmpty else { return [] }
        var comps = URLComponents(string: "https://api.myanimelist.net/v2/manga")!
        comps.queryItems = [
            URLQueryItem(name: "q", value: cleanQ),
            URLQueryItem(name: "limit", value: "10"),
            URLQueryItem(name: "fields", value: "num_chapters,status,main_picture")
        ]
        guard let url = comps.url else { return [] }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.setValue("Bearer \(cleanTok)", forHTTPHeaderField: "Authorization")
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw SourceRuntimeError.networkFailure("MyAnimeList HTTP \(http.statusCode)")
        }
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["data"] as? [[String: Any]] else {
            return []
        }
        return list.compactMap { entry in
            guard let node = entry["node"] as? [String: Any],
                  let id = node["id"] as? Int else { return nil }
            let title = (node["title"] as? String) ?? "Manga #\(id)"
            let chapters = node["num_chapters"] as? Int
            let cover = ((node["main_picture"] as? [String: Any])?["medium"] as? String) ?? ""
            let st = (node["status"] as? String) ?? ""
            return TrackerSearchResult(id: id, service: .mal, title: title, chapters: chapters, coverUrl: cover, status: st)
        }
    }

    public func syncMALProgress(mediaId: Int, chapter: Int, completed: Bool, token: String) async throws {
        let cleanTok = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTok.isEmpty,
              let url = URL(string: "https://api.myanimelist.net/v2/manga/\(mediaId)/my_list_status") else {
            throw SourceRuntimeError.invalidResponse("Connect MyAnimeList in Settings -> Tracking first.")
        }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "PATCH"
        req.setValue("Bearer \(cleanTok)", forHTTPHeaderField: "Authorization")
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let status = completed ? "completed" : "reading"
        req.httpBody = "status=\(status)&num_chapters_read=\(max(0, chapter))".data(using: .utf8)
        let (_, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw SourceRuntimeError.networkFailure("MyAnimeList HTTP \(http.statusCode)")
        }
    }

    // MARK: - AniList Cover Art & OAuth / PKCE Helpers

    public func fetchAniListCoverArt(for title: String) async -> [CoverArtOption] {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return [] }
        let gql = """
        query ($search: String) {
          Page(page: 1, perPage: 4) {
            media(search: $search, type: MANGA) {
              id
              title { english romaji }
              coverImage { extraLarge large }
            }
          }
        }
        """
        let body: [String: Any] = ["query": gql, "variables": ["search": clean]]
        guard let root = try? await postAniList(body: body, token: nil),
              let data = root["data"] as? [String: Any],
              let page = data["Page"] as? [String: Any],
              let list = page["media"] as? [[String: Any]] else {
            return []
        }

        return list.compactMap { entry in
            guard let id = entry["id"] as? Int,
                  let coverMap = entry["coverImage"] as? [String: Any],
                  let urlStr = (coverMap["extraLarge"] as? String) ?? (coverMap["large"] as? String),
                  !urlStr.isEmpty else {
                return nil
            }
            let tMap = entry["title"] as? [String: Any]
            let label = (tMap?["english"] as? String) ?? (tMap?["romaji"] as? String) ?? "AniList Cover"
            return CoverArtOption(
                id: "anilist-cover-\(id)",
                imageUrl: urlStr,
                label: "AniList · \(label)",
                referer: "https://anilist.co/"
            )
        }
    }

    public static func buildAniListAuthorizeURL(
        clientId: String,
        redirectURI: String = "genesis://oauth/anilist"
    ) -> URL? {
        let clean = clientId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        var comps = URLComponents(string: "https://anilist.co/api/v2/oauth/authorize")
        comps?.queryItems = [
            URLQueryItem(name: "client_id", value: clean),
            URLQueryItem(name: "response_type", value: "token")
        ]
        _ = redirectURI
        return comps?.url
    }

    public static func parseAniListCallbackToken(from url: URL) -> String? {
        if let fragment = url.fragment, !fragment.isEmpty {
            var fragComps = URLComponents()
            fragComps.query = fragment
            if let token = fragComps.queryItems?.first(where: { $0.name == "access_token" })?.value,
               !token.isEmpty {
                return token
            }
        }
        if let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let token = comps.queryItems?.first(where: { $0.name == "access_token" })?.value,
           !token.isEmpty {
            return token
        }
        return nil
    }

    public static func generatePKCEVerifier() -> String {
        let chars = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        var out = ""
        out.reserveCapacity(64)
        for _ in 0..<64 {
            out.append(chars[Int.random(in: 0..<chars.count)])
        }
        return out
    }

    public static func buildMALAuthorizeURL(
        clientId: String,
        codeChallenge: String,
        redirectURI: String = "genesis://oauth/mal"
    ) -> URL? {
        let clean = clientId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        var comps = URLComponents(string: "https://myanimelist.net/v1/oauth2/authorize")
        comps?.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: clean),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "plain"),
            URLQueryItem(name: "redirect_uri", value: redirectURI)
        ]
        return comps?.url
    }

    public static func parseMALCallbackCode(from url: URL) -> String? {
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let code = comps.queryItems?.first(where: { $0.name == "code" })?.value,
              !code.isEmpty else {
            return nil
        }
        return code
    }

    public func exchangeMALCode(
        clientId: String,
        code: String,
        codeVerifier: String,
        redirectURI: String = "genesis://oauth/mal"
    ) async throws -> MALOAuthTokenResponse {
        guard let url = URL(string: "https://myanimelist.net/v1/oauth2/token") else {
            throw SourceRuntimeError.invalidURL("https://myanimelist.net/v1/oauth2/token")
        }
        var comps = URLComponents()
        comps.queryItems = [
            URLQueryItem(name: "client_id", value: clientId.trimmingCharacters(in: .whitespacesAndNewlines)),
            URLQueryItem(name: "grant_type", value: "authorization_code"),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "code_verifier", value: codeVerifier),
            URLQueryItem(name: "redirect_uri", value: redirectURI)
        ]
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = comps.percentEncodedQuery?.data(using: .utf8)

        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw SourceRuntimeError.networkFailure("MyAnimeList OAuth HTTP \(http.statusCode)")
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let access = json["access_token"] as? String else {
            throw SourceRuntimeError.invalidResponse("Missing access_token from MyAnimeList")
        }
        return MALOAuthTokenResponse(
            accessToken: access,
            refreshToken: (json["refresh_token"] as? String) ?? "",
            expiresIn: (json["expires_in"] as? Int) ?? 2_592_000
        )
    }

    public func refreshMALToken(
        clientId: String,
        refreshToken: String
    ) async throws -> MALOAuthTokenResponse {
        guard let url = URL(string: "https://myanimelist.net/v1/oauth2/token") else {
            throw SourceRuntimeError.invalidURL("https://myanimelist.net/v1/oauth2/token")
        }
        var comps = URLComponents()
        comps.queryItems = [
            URLQueryItem(name: "client_id", value: clientId.trimmingCharacters(in: .whitespacesAndNewlines)),
            URLQueryItem(name: "grant_type", value: "refresh_token"),
            URLQueryItem(name: "refresh_token", value: refreshToken)
        ]
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = comps.percentEncodedQuery?.data(using: .utf8)

        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw SourceRuntimeError.networkFailure("MyAnimeList refresh HTTP \(http.statusCode)")
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let access = json["access_token"] as? String else {
            throw SourceRuntimeError.invalidResponse("Missing refreshed access_token from MyAnimeList")
        }
        return MALOAuthTokenResponse(
            accessToken: access,
            refreshToken: (json["refresh_token"] as? String) ?? refreshToken,
            expiresIn: (json["expires_in"] as? Int) ?? 2_592_000
        )
    }
}
