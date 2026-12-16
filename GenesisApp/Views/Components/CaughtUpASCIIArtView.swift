import GenesisCore
import SwiftUI

public struct CaughtUpASCIIArtView: View {
    public let mangaTitle: String
    public let chapterNumber: Double
    public let initialVariant: Int
    public let accentColor: Color
    public let onBackToManga: () -> Void

    @State private var currentVariant: Int

    public init(
        mangaTitle: String,
        chapterNumber: Double,
        initialVariant: Int,
        accentColor: Color,
        onBackToManga: @escaping () -> Void
    ) {
        self.mangaTitle = mangaTitle
        self.chapterNumber = chapterNumber
        self.initialVariant = initialVariant
        self.accentColor = accentColor
        self.onBackToManga = onBackToManga
        self._currentVariant = State(initialValue: initialVariant)
    }

    private var formattedChapter: String {
        if chapterNumber.rounded() == chapterNumber {
            return "\(Int(chapterNumber))"
        }
        return String(format: "%.1f", chapterNumber)
    }

    public var body: some View {
        let scene = ASCIIArtScene.scene(forVariant: currentVariant)

        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 20) {
                Button {
                    Haptics.lightTap()
                    currentVariant = (currentVariant + 1) % ASCIIArtScene.allCases.count
                } label: {
                    VStack(spacing: 10) {
                        AnimatedASCIIArtView(
                            scene: scene,
                            fontSize: 13.5,
                            color: .white.opacity(0.92),
                            accentColor: accentColor,
                            showGlow: true
                        )

                        Text("\(scene.displayName) · tap to switch")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 18)
                    .background(
                        Color.white.opacity(0.04),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(accentColor.opacity(0.28), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("reader-caughtup-ascii")

                VStack(spacing: 8) {
                    Text("All Caught Up!")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)

                    Text("You finished \(mangaTitle) · Ch. \(formattedChapter)")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.76))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)

                    Text("Swipe back to revisit the last page")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.50))
                }

                Button(action: onBackToManga) {
                    Label("Back to Manga", systemImage: "chevron.left")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .background(.white, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("reader-caughtup-back-btn")
            }
            .padding(24)
        }
    }
}
