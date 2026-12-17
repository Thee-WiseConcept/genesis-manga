import Foundation
import GenesisCore
import SwiftUI
import UIKit
import Vision
#if canImport(Translation)
@preconcurrency import Translation

private struct UncheckedTranslationBox<Value>: @unchecked Sendable {
    let value: Value
}
#endif

public struct AppleTranslationBatch: Equatable, Sendable {
    public let id: UUID
    public let page: Int
    public let sourceLanguageCode: String
    public let bubbles: [TranslatedTextBubble]

    public init(
        id: UUID = UUID(),
        page: Int,
        sourceLanguageCode: String,
        bubbles: [TranslatedTextBubble]
    ) {
        self.id = id
        self.page = page
        self.sourceLanguageCode = sourceLanguageCode
        self.bubbles = bubbles
    }
}

public enum PageOCRService {
    public static func detectBubbles(
        in image: UIImage,
        sourceLanguage: MangaSourceLanguage,
        isRightToLeft: Bool
    ) async -> [TranslatedTextBubble] {
        guard let cgImage = image.cgImage else { return [] }
        let langCode = sourceLanguage.visionCode

        return await Task.detached(priority: .userInitiated) { () -> [TranslatedTextBubble] in
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = [langCode, "en-US"]

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                return []
            }

            let observations: [OCRTextObservation] = (request.results ?? []).compactMap { result -> OCRTextObservation? in
                guard let candidate = result.topCandidates(1).first else { return nil }
                let box = result.boundingBox
                // Vision boundingBox uses bottom-left origin; flip Y to top-left origin.
                let rect = GenesisCore.NormalizedRect(
                    x: box.origin.x,
                    y: 1.0 - box.origin.y - box.height,
                    width: box.width,
                    height: box.height
                )
                return OCRTextObservation(
                    text: candidate.string,
                    bounds: rect,
                    confidence: candidate.confidence
                )
            }

            let clustered = MangaTextBubbleClusterer.cluster(
                observations: observations,
                isRightToLeft: isRightToLeft
            )

            return clustered.map { bubble in
                let style = PageBackgroundSampler.classifyBackground(in: cgImage, rect: bubble.bounds)
                var updated = bubble
                updated.isUniformBackground = style.isUniform
                updated.fillHex = style.fillHex
                updated.textHex = style.textHex
                return updated
            }
        }.value
    }
}

public enum PageBackgroundSampler {
    public struct Style: Sendable {
        public let isUniform: Bool
        public let fillHex: String
        public let textHex: String
    }

    public static func classifyBackground(in cgImage: CGImage, rect: GenesisCore.NormalizedRect) -> Style {
        let imgW = Double(cgImage.width)
        let imgH = Double(cgImage.height)
        guard imgW > 4, imgH > 4 else {
            return Style(isUniform: true, fillHex: "#FFFFFF", textHex: "#111114")
        }

        let px = max(0, min(Int(imgW) - 1, Int((rect.x * imgW).rounded(.down))))
        let py = max(0, min(Int(imgH) - 1, Int((rect.y * imgH).rounded(.down))))
        let pw = max(4, min(Int(imgW) - px, Int((rect.width * imgW).rounded(.up))))
        let ph = max(4, min(Int(imgH) - py, Int((rect.height * imgH).rounded(.up))))

        let cropRect = CGRect(x: px, y: py, width: pw, height: ph)
        guard let cropped = cgImage.cropping(to: cropRect) else {
            return Style(isUniform: true, fillHex: "#FFFFFF", textHex: "#111114")
        }

        let sampleW = min(64, max(8, pw))
        let sampleH = min(64, max(8, ph))
        var rgba = [UInt8](repeating: 0, count: sampleW * sampleH * 4)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &rgba,
            width: sampleW,
            height: sampleH,
            bitsPerComponent: 8,
            bytesPerRow: sampleW * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return Style(isUniform: true, fillHex: "#FFFFFF", textHex: "#111114")
        }

        ctx.draw(cropped, in: CGRect(x: 0, y: 0, width: sampleW, height: sampleH))

        var samples: [(r: Double, g: Double, b: Double)] = []
        let border = max(1, min(3, min(sampleW, sampleH) / 8))

        for y in 0..<sampleH {
            for x in 0..<sampleW {
                let isPerimeter = x < border || x >= sampleW - border || y < border || y >= sampleH - border
                guard isPerimeter else { continue }
                let idx = (y * sampleW + x) * 4
                let r = Double(rgba[idx]) / 255.0
                let g = Double(rgba[idx + 1]) / 255.0
                let b = Double(rgba[idx + 2]) / 255.0
                samples.append((r, g, b))
            }
        }

        guard !samples.isEmpty else {
            return Style(isUniform: true, fillHex: "#FFFFFF", textHex: "#111114")
        }

        let n = Double(samples.count)
        let meanR = samples.reduce(0) { $0 + $1.r } / n
        let meanG = samples.reduce(0) { $0 + $1.g } / n
        let meanB = samples.reduce(0) { $0 + $1.b } / n

        let variance = samples.reduce(0.0) { acc, s in
            let dr = s.r - meanR
            let dg = s.g - meanG
            let db = s.b - meanB
            return acc + (dr * dr + dg * dg + db * db) / 3.0
        } / n
        let stdDev = sqrt(variance)

        let rInt = max(0, min(255, Int((meanR * 255.0).rounded())))
        let gInt = max(0, min(255, Int((meanG * 255.0).rounded())))
        let bInt = max(0, min(255, Int((meanB * 255.0).rounded())))
        let fillHex = String(format: "#%02X%02X%02X", rInt, gInt, bInt)

        let lum = 0.2126 * meanR + 0.7152 * meanG + 0.0722 * meanB
        let textHex = lum > 0.52 ? "#111114" : "#F5F5F7"
        let isUniform = stdDev < 0.095
        return Style(isUniform: isUniform, fillHex: fillHex, textHex: textHex)
    }
}

public struct AppleTranslationBridgeModifier: ViewModifier {
    public let activeBatch: AppleTranslationBatch?
    public let onComplete: @MainActor @Sendable (Int, [TranslatedTextBubble]) -> Void
    public let onError: @MainActor @Sendable (Int, String) -> Void

    public init(
        activeBatch: AppleTranslationBatch?,
        onComplete: @escaping @MainActor @Sendable (Int, [TranslatedTextBubble]) -> Void,
        onError: @escaping @MainActor @Sendable (Int, String) -> Void
    ) {
        self.activeBatch = activeBatch
        self.onComplete = onComplete
        self.onError = onError
    }

    public func body(content: Content) -> some View {
        #if canImport(Translation)
        let batchSnapshot = activeBatch
        let config: TranslationSession.Configuration? = batchSnapshot.map { batch in
            TranslationSession.Configuration(
                source: Locale.Language(identifier: batch.sourceLanguageCode),
                target: Locale.Language(identifier: "en")
            )
        }

        content.background {
            Color.clear
                .frame(width: 0, height: 0)
                .id(batchSnapshot?.id)
                .translationTask(config) { session in
                    guard let batch = batchSnapshot else { return }
                    guard !batch.bubbles.isEmpty else {
                        await onComplete(batch.page, [])
                        return
                    }
                    let box = UncheckedTranslationBox(value: session)
                    do {
                        let updated = try await Self.runBatch(sessionBox: box, batch: batch)
                        await onComplete(batch.page, updated)
                    } catch {
                        await onError(
                            batch.page,
                            "On-device translation unavailable or language pack needed (\(error.localizedDescription))."
                        )
                    }
                }
        }
        #else
        content
        #endif
    }

    #if canImport(Translation)
    private nonisolated static func runBatch(
        sessionBox: UncheckedTranslationBox<TranslationSession>,
        batch: AppleTranslationBatch
    ) async throws -> [TranslatedTextBubble] {
        let requests = batch.bubbles.enumerated().map { idx, bubble in
            TranslationSession.Request(
                sourceText: bubble.sourceText,
                clientIdentifier: "\(idx)"
            )
        }
        let responses = try await sessionBox.value.translations(from: requests)
        var translatedByIndex: [Int: String] = [:]
        for resp in responses {
            if let idStr = resp.clientIdentifier, let idx = Int(idStr) {
                translatedByIndex[idx] = resp.targetText
            }
        }
        return batch.bubbles.enumerated().map { idx, bubble in
            var copy = bubble
            if let text = translatedByIndex[idx], !text.isEmpty {
                copy.translatedText = text
            } else {
                copy.translatedText = bubble.sourceText
            }
            return copy
        }
    }
    #endif
}
