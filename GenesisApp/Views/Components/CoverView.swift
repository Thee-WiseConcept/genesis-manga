import GenesisCore
import SwiftUI
import UIKit

public struct CoverView: View {
    public let manga: MangaRecord
    public let blurred: Bool
    public var cornerRadius: CGFloat = GenesisRadius.cover

    @State private var uiImage: UIImage?

    public init(manga: MangaRecord, blurred: Bool, cornerRadius: CGFloat = GenesisRadius.cover) {
        self.manga = manga
        self.blurred = blurred
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        let rendered = uiImage ?? CoverImageCache.shared.cachedImage(for: manga)

        ZStack {
            fallbackArt

            if let rendered {
                Image(uiImage: rendered)
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .clipped()
        .blur(radius: blurred ? 16 : 0)
        .scaleEffect(blurred ? 1.12 : 1.0)
        .overlay {
            if blurred {
                ZStack {
                    Color.black.opacity(0.35)
                    Text("18+")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color(hex: "#D93648"))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
        .task(id: "\(manga.id)|\(manga.effectiveCoverLocation)") {
            if manga.effectiveCoverLocation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                uiImage = nil
                return
            }
            if let cached = CoverImageCache.shared.cachedImage(for: manga) {
                uiImage = cached
                return
            }
            let loaded = await CoverImageCache.shared.loadImage(for: manga)
            if !Task.isCancelled, let loaded {
                uiImage = loaded
            }
        }
    }

    private var fallbackArt: some View {
        let colors = gradientColors(for: manga.coverAssetKey.isEmpty ? manga.title : manga.coverAssetKey)
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay(alignment: .topTrailing) {
                Circle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 64, height: 64)
                    .offset(x: 20, y: -24)
            }
            .overlay(alignment: .bottomLeading) {
                Text(manga.title.prefix(2).uppercased())
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .padding(6)
            }
            .clipped()
    }

    private func gradientColors(for key: String) -> [Color] {
        switch key {
        case "ashen-crown": [Color(hex: "#8A1824"), Color(hex: "#151018")]
        case "tidebound": [Color(hex: "#1E5B63"), Color(hex: "#0A2026")]
        case "neon-ronin": [Color(hex: "#451554"), Color(hex: "#0B1D2C")]
        case "moonlit-cafe": [Color(hex: "#1E3068"), Color(hex: "#121524")]
        case "spring-letter": [Color(hex: "#B55D76"), Color(hex: "#30243C")]
        case "skyforge": [Color(hex: "#D46A28"), Color(hex: "#2D140E")]
        default: [Color(hex: "#3B4268"), Color(hex: "#14161F")]
        }
    }
}
