import GenesisCore
import SwiftUI

public struct RootTabView: View {
    @Environment(AppStore.self) private var store

    private var showNowReadingMiniBar: Bool {
        guard store.detailManga == nil, store.nowReadingManga != nil else { return false }
        switch store.activeTab {
        case .library, .history:
            return true
        case .browse:
            return store.browseSubTab == "search"
        case .home, .settings:
            return false
        }
    }

    public init() {}

    public var body: some View {
        @Bindable var bindableStore = store
        let p = store.palette

        ZStack(alignment: .bottom) {
            p.canvas.ignoresSafeArea()

            // Keep active tab mounted so Search results, filters, and scroll position persist cleanly
            Group {
                switch store.activeTab {
                case .home: HomeView()
                case .library: LibraryView()
                case .browse: BrowseView()
                case .history: HistoryView()
                case .settings: SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .opacity(store.detailManga == nil ? 1 : 0)
            .allowsHitTesting(store.detailManga == nil)
            .accessibilityHidden(store.detailManga != nil)

            if let detail = store.detailManga {
                MangaDetailView(manga: detail)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(p.canvas.ignoresSafeArea())
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                    .zIndex(1)
            }

            // Floating Liquid Glass Chrome (Mini Now-Reading Bar + Capsule Tab Bar)
            VStack(spacing: 10) {
                if showNowReadingMiniBar, let current = store.nowReadingManga {
                    nowReadingBar(current, palette: p)
                }
                liquidGlassTabCapsule(palette: p)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
            .zIndex(2)

            if let toast = store.toastMessage {
                Text(toast)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(Color(hex: "#18181E").opacity(0.94), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
                    .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
                    .padding(.bottom, showNowReadingMiniBar ? 148 : 82)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(3)
            }
        }
        .animation(.spring(duration: 0.28), value: store.detailManga?.id)
        .animation(.easeInOut(duration: 0.2), value: store.toastMessage)
        .tint(p.action)
        .preferredColorScheme(p.colorScheme)
        .fullScreenCover(item: $bindableStore.readerManga) { manga in
            ReaderView(manga: manga)
                .environment(store)
        }
        .sheet(item: $bindableStore.safariItem) { item in
            SafariWebView(url: item.url)
                .ignoresSafeArea()
        }
        .sheet(item: $bindableStore.webVerificationRequest) { req in
            SourceWebViewSheet(request: req)
        }
    }

    private func nowReadingBar(_ manga: MangaRecord, palette p: GenesisPalette) -> some View {
        let pct = Double(max(1, manga.currentPage)) / Double(max(1, manga.totalPages))
        return HStack(spacing: 12) {
            Button {
                store.detailManga = manga
            } label: {
                CoverView(manga: manga, blurred: store.isBlurred(manga), cornerRadius: 8)
                    .frame(width: 34, height: 46)
            }
            .buttonStyle(.plain)

            Button {
                store.openReader(for: manga)
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("\(manga.title) · Ch. \(Int(manga.currentChapterNumber))")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(p.text)
                            .lineLimit(1)
                        Spacer()
                        Text("p.\(manga.currentPage)/\(manga.totalPages)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(p.textMuted)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(p.surface2)
                            Capsule().fill(p.action).frame(width: max(8, geo.size.width * min(1, pct)))
                        }
                    }
                    .frame(height: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                store.openReader(for: manga)
            } label: {
                Image(systemName: "play.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color(hex: "#0B0B0E"))
                    .frame(width: 34, height: 34)
                    .background(Color.white, in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(p.rim, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.32), radius: 16, y: 8)
    }

    private func liquidGlassTabCapsule(palette p: GenesisPalette) -> some View {
        let tabs: [(RootTab, String, String)] = [
            (.home, "house", "house.fill"),
            (.library, "books.vertical", "books.vertical.fill"),
            (.browse, "magnifyingglass", "magnifyingglass"),
            (.history, "clock", "clock.fill"),
            (.settings, "gearshape", "gearshape.fill")
        ]

        return HStack(spacing: 4) {
            ForEach(tabs, id: \.0) { tab, lineIcon, fillIcon in
                let isSelected = store.detailManga == nil && store.activeTab == tab
                Button {
                    Haptics.selection()
                    withAnimation(.spring(duration: 0.25)) {
                        store.detailManga = nil
                        store.activeTab = tab
                    }
                } label: {
                    Image(systemName: isSelected ? fillIcon : lineIcon)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(isSelected ? p.actionText : p.text.opacity(0.78))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(
                            Capsule()
                                .fill(isSelected ? p.text.opacity(0.12) : Color.clear)
                        )
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tab-\(tab.rawValue)")
            }
        }
        .padding(5)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(p.rim, lineWidth: 1))
        .shadow(color: .black.opacity(0.42), radius: 22, y: 10)
    }
}
