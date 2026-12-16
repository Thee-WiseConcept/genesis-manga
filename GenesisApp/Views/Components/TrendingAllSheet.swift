import GenesisCore
import SwiftUI

public struct TrendingAllSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    public init() {}

    public var body: some View {
        let p = store.palette
        let isOfflineFallback = store.homeTrendingManga.isEmpty
        let items: [MangaRecord] = isOfflineFallback
            ? store.visibleManga.filter { !$0.isNSFW }
            : store.homeTrendingManga
        let sourceTitle = store.homeTrendingSourceName.isEmpty
            ? "Live Sources"
            : store.homeTrendingSourceName

        NavigationStack {
            ZStack {
                p.canvas.ignoresSafeArea()

                if store.isLoadingHomeTrending && items.isEmpty {
                    ProgressView("Loading trending from \(sourceTitle)...")
                        .tint(p.action)
                        .foregroundStyle(p.textMuted)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: isOfflineFallback ? "wifi.slash" : "flame.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(p.actionText)
                                Text(
                                    isOfflineFallback
                                        ? "Offline preview · Tap Switch to refresh live sources"
                                        : "Source: \(sourceTitle) · \(items.count) titles"
                                )
                                .font(.caption.weight(.medium))
                                .foregroundStyle(p.textMuted)
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(p.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(p.cardRim, lineWidth: 1)
                            )

                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                trendingRow(item: item, rank: index + 1, palette: p)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                    .accessibilityIdentifier("trending-all-list")
                }
            }
            .tint(p.action)
            .preferredColorScheme(p.colorScheme)
            .navigationTitle("Trending · \(sourceTitle)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Haptics.selection()
                        Task { await store.loadHomeTrendingIfNeeded(force: true) }
                    } label: {
                        Label("Switch", systemImage: "arrow.triangle.2.circlepath")
                            .font(.subheadline.weight(.semibold))
                    }
                    .disabled(store.isLoadingHomeTrending)
                    .accessibilityIdentifier("trending-switch-source-btn")
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func trendingRow(item: MangaRecord, rank: Int, palette p: GenesisPalette) -> some View {
        let blurred = store.isBlurred(item)

        return HStack(spacing: 12) {
            rankBadge(rank: rank, palette: p)

            Button {
                Haptics.selection()
                dismiss()
                store.openRemoteManga(item)
            } label: {
                CoverView(manga: item, blurred: blurred, cornerRadius: 9)
                    .frame(width: 56, height: 82)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                ExpandableMangaTitle(
                    title: item.title,
                    font: .subheadline.weight(.bold),
                    color: p.text,
                    accentColor: p.actionText,
                    collapsedLines: 2,
                    maxLength: 34,
                    blurred: blurred
                )

                HStack(spacing: 6) {
                    Text("\(item.status) · \(item.sourceName)")
                        .font(.caption)
                        .foregroundStyle(p.textMuted)
                        .lineLimit(1)

                    if let progressStatus = store.readingStatus(for: item) {
                        ReadingStatusBadgeView(status: progressStatus, compact: true)
                    }
                }

                if !item.genres.isEmpty {
                    Text(item.genres.prefix(3).joined(separator: " · "))
                        .font(.caption2)
                        .foregroundStyle(p.textSubtle)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            Button {
                Haptics.selection()
                dismiss()
                store.openRemoteManga(item)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(p.textMuted)
                    .frame(width: 30, height: 30)
                    .background(p.surface2, in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(11)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(rankBorderColor(rank: rank, palette: p), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func rankBadge(rank: Int, palette p: GenesisPalette) -> some View {
        switch rank {
        case 1:
            Text("#1")
                .font(.caption.weight(.black).monospacedDigit())
                .foregroundStyle(Color(hex: "#1A1200"))
                .frame(width: 32, height: 26)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "#FFD54F"), Color(hex: "#F59E0B")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Capsule()
                )
        case 2:
            Text("#2")
                .font(.caption.weight(.black).monospacedDigit())
                .foregroundStyle(Color(hex: "#111827"))
                .frame(width: 32, height: 26)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "#E5E7EB"), Color(hex: "#9CA3AF")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Capsule()
                )
        case 3:
            Text("#3")
                .font(.caption.weight(.black).monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: 32, height: 26)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "#FDBA74"), Color(hex: "#C2410C")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Capsule()
                )
        default:
            Text("#\(rank)")
                .font(.caption2.weight(.bold).monospacedDigit())
                .foregroundStyle(p.textMuted)
                .frame(width: 32, height: 26)
                .background(p.surface2, in: Capsule())
        }
    }

    private func rankBorderColor(rank: Int, palette p: GenesisPalette) -> Color {
        switch rank {
        case 1: Color(hex: "#FFD54F").opacity(0.45)
        case 2: Color(hex: "#CBD5E1").opacity(0.32)
        case 3: Color(hex: "#FB923C").opacity(0.32)
        default: p.cardRim
        }
    }
}
