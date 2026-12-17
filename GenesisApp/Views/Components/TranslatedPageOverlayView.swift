import GenesisCore
import SwiftUI
import UIKit

public struct TranslatedPageOverlayView: View {
    public let bubbles: [TranslatedTextBubble]
    public let mode: MangaTranslationMode
    public let palette: GenesisPalette
    @Binding public var selectedBubbleId: String?

    public init(
        bubbles: [TranslatedTextBubble],
        mode: MangaTranslationMode,
        palette: GenesisPalette,
        selectedBubbleId: Binding<String?>
    ) {
        self.bubbles = bubbles
        self.mode = mode
        self.palette = palette
        self._selectedBubbleId = selectedBubbleId
    }

    public var body: some View {
        if mode != .off && !bubbles.isEmpty {
            GeometryReader { geo in
                ZStack {
                    ForEach(bubbles) { bubble in
                        bubbleView(bubble, canvasSize: geo.size)
                    }

                    if let selectedId = selectedBubbleId,
                       let active = bubbles.first(where: { $0.id == selectedId }) {
                        VStack {
                            Spacer()
                            inspectorCard(active)
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
    }

    @ViewBuilder
    private func bubbleView(_ bubble: TranslatedTextBubble, canvasSize: CGSize) -> some View {
        let bx = bubble.bounds.x * canvasSize.width
        let by = bubble.bounds.y * canvasSize.height
        let bw = max(36, bubble.bounds.width * canvasSize.width)
        let bh = max(24, bubble.bounds.height * canvasSize.height)
        let isSelected = selectedBubbleId == bubble.id
        let displayText = bubble.translatedText.isEmpty ? bubble.sourceText : bubble.translatedText

        switch mode {
        case .off:
            EmptyView()

        case .overlay:
            Button {
                Haptics.selection()
                withAnimation(.easeInOut(duration: 0.16)) {
                    selectedBubbleId = isSelected ? nil : bubble.id
                }
            } label: {
                if bubble.isUniformBackground {
                    let fillColor = Color(hex: bubble.fillHex)
                    let fontColor = Color(hex: bubble.textHex)
                    let baseFontSize = max(8.0, min(14.0, bh * 0.22))
                    Text(displayText)
                        .font(.system(size: baseFontSize, weight: .bold))
                        .foregroundStyle(fontColor)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.32)
                        .lineSpacing(1)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 3)
                        .frame(width: bw, height: bh, alignment: .center)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(fillColor.opacity(0.96))
                                .shadow(color: fillColor.opacity(0.85), radius: 3)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isSelected ? palette.action : Color.clear, lineWidth: 1.5)
                        )
                } else {
                    Text(displayText)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.45)
                        .lineLimit(3)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .frame(maxWidth: max(bw * 1.15, 96))
                        .background(
                            Capsule()
                                .fill(Color.black.opacity(0.78))
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(isSelected ? palette.action : Color.white.opacity(0.24), lineWidth: 1)
                        )
                }
            }
            .buttonStyle(.plain)
            .position(x: bx + bw * 0.5, y: by + bh * 0.5)

        case .tapToTranslate:
            Button {
                Haptics.selection()
                withAnimation(.easeInOut(duration: 0.16)) {
                    selectedBubbleId = isSelected ? nil : bubble.id
                }
            } label: {
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isSelected ? palette.action.opacity(0.16) : Color.clear)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(
                                    isSelected ? palette.action : palette.action.opacity(0.42),
                                    style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])
                                )
                        )
                        .frame(width: bw, height: bh)

                    Circle()
                        .fill(palette.action)
                        .frame(width: 9, height: 9)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1))
                        .offset(x: 3, y: -3)
                }
            }
            .buttonStyle(.plain)
            .position(x: bx + bw * 0.5, y: by + bh * 0.5)
        }
    }

    private func inspectorCard(_ bubble: TranslatedTextBubble) -> some View {
        let translated = bubble.translatedText.isEmpty ? bubble.sourceText : bubble.translatedText
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Label("Bubble Translation", systemImage: "character.bubble.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(palette.actionText)
                Spacer()
                Button {
                    UIPasteboard.general.string = translated
                    Haptics.lightTap()
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.textMuted)
                }
                Button {
                    withAnimation { selectedBubbleId = nil }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(palette.textMuted)
                }
            }

            Text(translated)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.text)

            if !bubble.sourceText.isEmpty && bubble.sourceText != translated {
                Text(bubble.sourceText)
                    .font(.caption2)
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(2)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface.opacity(0.96), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(palette.cardRim, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
    }
}
