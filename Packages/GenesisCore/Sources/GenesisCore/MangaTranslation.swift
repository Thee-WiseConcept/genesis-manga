import Foundation

public enum MangaTranslationMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case off
    case overlay
    case tapToTranslate

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .off: "Off"
        case .overlay: "Auto-Typeset Overlay"
        case .tapToTranslate: "Tap to Translate"
        }
    }

    public var shortLabel: String {
        switch self {
        case .off: "Off"
        case .overlay: "Overlay"
        case .tapToTranslate: "Tap"
        }
    }
}

public enum MangaTranslationEngine: String, CaseIterable, Codable, Sendable, Identifiable {
    case appleOnDevice
    case claudeAPI
    case geminiAPI
    case openAICompatible

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .appleOnDevice: "Apple On-Device (Free)"
        case .claudeAPI: "Claude API (Anthropic)"
        case .geminiAPI: "Gemini API (BYO Key)"
        case .openAICompatible: "OpenAI / Local PC (Ollama, LM Studio)"
        }
    }

    public var shortLabel: String {
        switch self {
        case .appleOnDevice: "Apple"
        case .claudeAPI: "Claude"
        case .geminiAPI: "Gemini"
        case .openAICompatible: "OpenAI/Local"
        }
    }

    public var defaultModel: String {
        switch self {
        case .appleOnDevice: ""
        case .claudeAPI: "claude-haiku-4-5"
        case .geminiAPI: "gemini-2.5-flash"
        case .openAICompatible: "gpt-4o-mini"
        }
    }

    public var usesRemoteConfiguration: Bool {
        self != .appleOnDevice
    }

    public var requiresAPIKey: Bool {
        self == .claudeAPI || self == .geminiAPI
    }
}

public enum MangaSourceLanguage: String, CaseIterable, Codable, Sendable, Identifiable {
    case japanese
    case korean
    case chineseSimplified
    case chineseTraditional

    public var id: String { rawValue }

    public var languageCode: String {
        switch self {
        case .japanese: "ja"
        case .korean: "ko"
        case .chineseSimplified: "zh-Hans"
        case .chineseTraditional: "zh-Hant"
        }
    }

    public var visionCode: String {
        switch self {
        case .japanese: "ja-JP"
        case .korean: "ko-KR"
        case .chineseSimplified: "zh-Hans"
        case .chineseTraditional: "zh-Hant"
        }
    }

    public var displayName: String {
        switch self {
        case .japanese: "Japanese"
        case .korean: "Korean"
        case .chineseSimplified: "Chinese (Simplified)"
        case .chineseTraditional: "Chinese (Traditional)"
        }
    }
}

/// Normalized rectangle in top-left origin space (0...1 along width and height).
public struct NormalizedRect: Codable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = max(0, min(1, x))
        self.y = max(0, min(1, y))
        self.width = max(0, min(1 - self.x, width))
        self.height = max(0, min(1 - self.y, height))
    }

    public var minX: Double { x }
    public var minY: Double { y }
    public var maxX: Double { min(1, x + width) }
    public var maxY: Double { min(1, y + height) }
    public var midX: Double { x + width * 0.5 }
    public var midY: Double { y + height * 0.5 }

    public func expanded(by margin: Double) -> NormalizedRect {
        let nx = max(0, x - margin)
        let ny = max(0, y - margin)
        let nMaxX = min(1, maxX + margin)
        let nMaxY = min(1, maxY + margin)
        return NormalizedRect(x: nx, y: ny, width: max(0, nMaxX - nx), height: max(0, nMaxY - ny))
    }

    public func intersects(_ other: NormalizedRect) -> Bool {
        minX < other.maxX && maxX > other.minX && minY < other.maxY && maxY > other.minY
    }

    public func union(_ other: NormalizedRect) -> NormalizedRect {
        let nx = min(minX, other.minX)
        let ny = min(minY, other.minY)
        let nMaxX = max(maxX, other.maxX)
        let nMaxY = max(maxY, other.maxY)
        return NormalizedRect(x: nx, y: ny, width: max(0, nMaxX - nx), height: max(0, nMaxY - ny))
    }

    public func distance(to other: NormalizedRect) -> Double {
        let dx = max(0, max(minX - other.maxX, other.minX - maxX))
        let dy = max(0, max(minY - other.maxY, other.minY - maxY))
        return sqrt(dx * dx + dy * dy)
    }
}

public struct OCRTextObservation: Codable, Hashable, Sendable {
    public var text: String
    public var bounds: NormalizedRect
    public var confidence: Float

    public init(text: String, bounds: NormalizedRect, confidence: Float = 1.0) {
        self.text = text
        self.bounds = bounds
        self.confidence = confidence
    }
}

public struct TranslatedTextBubble: Identifiable, Codable, Hashable, Sendable {
    public var id: String
    public var bounds: NormalizedRect
    public var sourceText: String
    public var translatedText: String
    public var isUniformBackground: Bool
    public var fillHex: String
    public var textHex: String

    public init(
        id: String = UUID().uuidString,
        bounds: NormalizedRect,
        sourceText: String,
        translatedText: String = "",
        isUniformBackground: Bool = true,
        fillHex: String = "#FFFFFF",
        textHex: String = "#111114"
    ) {
        self.id = id
        self.bounds = bounds
        self.sourceText = sourceText
        self.translatedText = translatedText
        self.isUniformBackground = isUniformBackground
        self.fillHex = fillHex
        self.textHex = textHex
    }
}

public enum MangaTextBubbleClusterer {
    private static let ignoredPunctuation: Set<Character> = Set(".,!?:;-—~`'\"()[]{}|/\\*+=")

    public static func cluster(
        observations: [OCRTextObservation],
        isRightToLeft: Bool = true
    ) -> [TranslatedTextBubble] {
        let cleanObs = observations.compactMap { obs -> OCRTextObservation? in
            guard obs.confidence >= 0.25 else { return nil }
            let trimmed = obs.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            if trimmed.count == 1, let ch = trimmed.first, ignoredPunctuation.contains(ch) {
                return nil
            }
            guard obs.bounds.width > 0.002 && obs.bounds.height > 0.002 else { return nil }
            return OCRTextObservation(text: trimmed, bounds: obs.bounds, confidence: obs.confidence)
        }

        guard !cleanObs.isEmpty else { return [] }

        var groups: [[OCRTextObservation]] = cleanObs.map { [$0] }
        var groupBounds: [NormalizedRect] = cleanObs.map(\.bounds)

        var merged = true
        while merged {
            merged = false
            var i = 0
            while i < groups.count {
                var j = i + 1
                while j < groups.count {
                    if shouldMerge(groupBounds[i], groupBounds[j]) {
                        groups[i].append(contentsOf: groups[j])
                        groupBounds[i] = groupBounds[i].union(groupBounds[j])
                        groups.remove(at: j)
                        groupBounds.remove(at: j)
                        merged = true
                    } else {
                        j += 1
                    }
                }
                i += 1
            }
        }

        var bubbles: [TranslatedTextBubble] = []
        for (idx, members) in groups.enumerated() {
            let box = groupBounds[idx]
            let predominantlyVertical = members.contains { $0.bounds.height > $0.bounds.width * 1.25 }
                || box.height > box.width * 1.2

            let orderedMembers: [OCRTextObservation]
            if predominantlyVertical {
                orderedMembers = members.sorted { a, b in
                    if abs(a.bounds.midX - b.bounds.midX) > 0.02 {
                        return a.bounds.midX > b.bounds.midX
                    }
                    return a.bounds.minY < b.bounds.minY
                }
            } else {
                orderedMembers = members.sorted { a, b in
                    if abs(a.bounds.midY - b.bounds.midY) > 0.018 {
                        return a.bounds.minY < b.bounds.minY
                    }
                    return a.bounds.minX < b.bounds.minX
                }
            }

            let joined = orderedMembers.map(\.text).joined(separator: " ")
            bubbles.append(
                TranslatedTextBubble(
                    id: "bubble-\(idx)-\(Int((box.x * 1000).rounded()))-\(Int((box.y * 1000).rounded()))",
                    bounds: box.expanded(by: 0.008),
                    sourceText: joined,
                    translatedText: ""
                )
            )
        }

        // Sort bubbles in manga reading order: vertical row bands top-to-bottom, then RTL/LTR.
        return bubbles.sorted { a, b in
            let rowA = Int((a.bounds.midY / 0.12).rounded(.down))
            let rowB = Int((b.bounds.midY / 0.12).rounded(.down))
            if rowA != rowB {
                return rowA < rowB
            }
            return isRightToLeft ? (a.bounds.midX > b.bounds.midX) : (a.bounds.midX < b.bounds.midX)
        }
    }

    private static func shouldMerge(_ a: NormalizedRect, _ b: NormalizedRect) -> Bool {
        if a.intersects(b) { return true }

        let dx = max(0, max(a.minX - b.maxX, b.minX - a.maxX))
        let dy = max(0, max(a.minY - b.maxY, b.minY - a.maxY))

        let vOverlap = min(a.maxY, b.maxY) - max(a.minY, b.minY) > -max(0.012, min(a.height, b.height) * 0.2)
        let hOverlap = min(a.maxX, b.maxX) - max(a.minX, b.minX) > -max(0.012, min(a.width, b.width) * 0.2)

        // Vertical Japanese columns sitting side by side inside one bubble
        if vOverlap {
            let maxColGap = max(0.032, min(a.width, b.width) * 1.1)
            if dx <= maxColGap { return true }
        }

        // Horizontal speech lines stacked inside one bubble
        if hOverlap {
            let maxLineGap = max(0.028, min(a.height, b.height) * 1.1)
            if dy <= maxLineGap { return true }
        }

        return false
    }
}

public enum AIMangaTranslatorError: Error, LocalizedError, Sendable {
    case missingAPIKey
    case invalidEndpoint(String)
    case httpError(Int, String)
    case unexpectedResponse(String)

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "Add your API key in Reader Settings before using AI translation."
        case .invalidEndpoint(let url):
            "Invalid AI endpoint URL: \(url)"
        case .httpError(let code, let body):
            "Translation API error (\(code)): \(body.prefix(140))"
        case .unexpectedResponse(let msg):
            "Unexpected translation response: \(msg)"
        }
    }
}

public enum AIMangaTranslatorClient {
    public static func translateBubbles(
        _ bubbles: [TranslatedTextBubble],
        sourceLanguage: MangaSourceLanguage,
        engine: MangaTranslationEngine,
        apiKey: String,
        endpoint: String = "https://api.openai.com/v1",
        model: String = "gemini-2.5-flash"
    ) async throws -> [TranslatedTextBubble] {
        guard !bubbles.isEmpty else { return [] }
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if engine.requiresAPIKey && trimmedKey.isEmpty {
            throw AIMangaTranslatorError.missingAPIKey
        }

        let payloadEntries: [[String: Any]] = bubbles.enumerated().map { idx, b in
            ["id": idx, "text": b.sourceText]
        }
        let payloadData = try JSONSerialization.data(withJSONObject: payloadEntries, options: [.sortedKeys])
        let payloadJSON = String(data: payloadData, encoding: .utf8) ?? "[]"

        let prompt = """
        You are an expert manga/manhwa/manhua translator. Translate each \(sourceLanguage.displayName) speech bubble into natural, concise English dialogue that fits inside a comic speech bubble. Preserve tone, speaker attitude, and ellipses/exclamation punctuation.
        Return ONLY a valid JSON array with matching ids and translations: [{"id":0,"translation":"..."}]. Do not add commentary.

        Bubbles:
        \(payloadJSON)
        """

        let rawModelText: String
        switch engine {
        case .claudeAPI:
            rawModelText = try await callAnthropic(prompt: prompt, apiKey: trimmedKey, model: model)
        case .geminiAPI:
            rawModelText = try await callGemini(prompt: prompt, apiKey: trimmedKey, model: model)
        case .openAICompatible:
            rawModelText = try await callOpenAICompatible(prompt: prompt, apiKey: trimmedKey, endpoint: endpoint, model: model)
        case .appleOnDevice:
            return bubbles
        }

        let translations = parseBatchResponseJSON(rawModelText, count: bubbles.count)
        guard !translations.isEmpty else {
            throw AIMangaTranslatorError.unexpectedResponse("Could not parse translated JSON bubbles.")
        }

        return bubbles.enumerated().map { idx, bubble in
            var copy = bubble
            if let translated = translations[idx], !translated.isEmpty {
                copy.translatedText = translated
            }
            return copy
        }
    }

    public static func parseBatchResponseJSON(_ rawText: String, count: Int) -> [Int: String] {
        var cleaned = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            let lines = cleaned.components(separatedBy: .newlines)
            let stripped = lines.dropFirst().reversed().drop(while: { $0.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("```") }).reversed()
            cleaned = stripped.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        }

        if let firstBracket = cleaned.firstIndex(of: "["),
           let lastBracket = cleaned.lastIndex(of: "]"),
           firstBracket <= lastBracket {
            cleaned = String(cleaned[firstBracket...lastBracket])
        }

        guard let data = cleaned.data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return [:]
        }

        var map: [Int: String] = [:]
        for item in arr {
            let idVal: Int?
            if let i = item["id"] as? Int {
                idVal = i
            } else if let n = item["id"] as? NSNumber {
                idVal = n.intValue
            } else if let s = item["id"] as? String {
                idVal = Int(s.trimmingCharacters(in: .whitespacesAndNewlines))
            } else {
                idVal = nil
            }

            guard let id = idVal, id >= 0 && id < max(1, count) else { continue }
            let rawTranslated = (item["translation"] as? String)
                ?? (item["english"] as? String)
                ?? (item["text"] as? String)
                ?? ""
            let cleanTranslated = rawTranslated.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleanTranslated.isEmpty {
                map[id] = cleanTranslated
            }
        }
        return map
    }

    private static func callGemini(prompt: String, apiKey: String, model: String) async throws -> String {
        let safeModel = model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "gemini-2.5-flash"
            : model.trimmingCharacters(in: .whitespacesAndNewlines)
        let encodedKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? apiKey
        let urlString = "https://generativelanguage.googleapis.com/v1beta/models/\(safeModel):generateContent?key=\(encodedKey)"
        guard let url = URL(string: urlString) else {
            throw AIMangaTranslatorError.invalidEndpoint(urlString)
        }

        var req = URLRequest(url: url, timeoutInterval: 45)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "contents": [
                ["parts": [["text": prompt]]]
            ],
            "generationConfig": [
                "temperature": 0.25,
                "responseMimeType": "application/json"
            ]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(code) else {
            let errText = String(data: data, encoding: .utf8) ?? ""
            throw AIMangaTranslatorError.httpError(code, errText)
        }

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let text = parts.first?["text"] as? String else {
            throw AIMangaTranslatorError.unexpectedResponse("Gemini returned no text candidate.")
        }
        return text
    }

    public static func extractAnthropicText(from data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = root["content"] as? [[String: Any]] else {
            return nil
        }
        let texts = content.compactMap { block -> String? in
            if let type = block["type"] as? String, type != "text" { return nil }
            return block["text"] as? String
        }
        let joined = texts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return joined.isEmpty ? nil : joined
    }

    private static func callAnthropic(prompt: String, apiKey: String, model: String) async throws -> String {
        let safeModel = model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "claude-haiku-4-5"
            : model.trimmingCharacters(in: .whitespacesAndNewlines)
        let urlString = "https://api.anthropic.com/v1/messages"
        guard let url = URL(string: urlString) else {
            throw AIMangaTranslatorError.invalidEndpoint(urlString)
        }

        var req = URLRequest(url: url, timeoutInterval: 45)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        let body: [String: Any] = [
            "model": safeModel,
            "max_tokens": 2048,
            "temperature": 0.25,
            "system": "Respond only with a JSON array of translated manga bubbles.",
            "messages": [
                ["role": "user", "content": prompt]
            ]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(code) else {
            let errText = String(data: data, encoding: .utf8) ?? ""
            throw AIMangaTranslatorError.httpError(code, errText)
        }

        guard let text = extractAnthropicText(from: data) else {
            throw AIMangaTranslatorError.unexpectedResponse("Claude returned no text content.")
        }
        return text
    }

    private static func callOpenAICompatible(
        prompt: String,
        apiKey: String,
        endpoint: String,
        model: String
    ) async throws -> String {
        var base = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        if base.isEmpty { base = "https://api.openai.com/v1" }
        while base.hasSuffix("/") { base.removeLast() }
        let fullURLString = base.hasSuffix("/chat/completions") ? base : "\(base)/chat/completions"
        guard let url = URL(string: fullURLString) else {
            throw AIMangaTranslatorError.invalidEndpoint(fullURLString)
        }

        let resolvedModel = model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "gpt-4o-mini"
            : model.trimmingCharacters(in: .whitespacesAndNewlines)

        var req = URLRequest(url: url, timeoutInterval: 45)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty {
            req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }

        let body: [String: Any] = [
            "model": resolvedModel,
            "temperature": 0.25,
            "messages": [
                ["role": "system", "content": "Respond only with a JSON array of translated manga bubbles."],
                ["role": "user", "content": prompt]
            ]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(code) else {
            let errText = String(data: data, encoding: .utf8) ?? ""
            throw AIMangaTranslatorError.httpError(code, errText)
        }

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = root["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw AIMangaTranslatorError.unexpectedResponse("OpenAI-compatible endpoint returned no message content.")
        }
        return content
    }
}
