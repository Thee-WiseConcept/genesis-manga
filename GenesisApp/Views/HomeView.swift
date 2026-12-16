import GenesisCore
import SwiftUI

public struct HomeView: View {
    @Environment(AppStore.self) private var store

    public init() {}

    public var body: some View {
        let p = store.palette
        let hero = store.nowReadingManga ?? store.visibleManga.first
        let continueList = store.libraryManga.filter { $0.readChapters < max(1, $0.totalChapters) }
        let updatesList = store.libraryManga.filter { $0.unreadCount > 0 }
        let staleList = store.libraryManga.filter {
            guard let last = $0.lastReadAt else { return false }
            return Date().timeIntervalSince(last) > 30 * 86400
        }

        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                if let hero {
                    posterHeroCard(hero, palette: p)
                } else {
                    emptyHomeHero(palette: p)
                }

                VStack(alignment: .leading, spacing: 18) {
                    if !updatesList.isEmpty {
                        newDropsCard(Array(updatesList.prefix(2)), palette: p)
                    }

                    activityBento(palette: p)

                    if !continueList.isEmpty {
                        shelfSection(title: "Continue Reading", items: continueList, showDropBadge: false, palette: p)
                    }

                    if !updatesList.isEmpty {
                        shelfSection(title: "Updates", items: updatesList, showDropBadge: true, palette: p)
                    }

                    if !staleList.isEmpty {
                        shelfSection(title: "Haven't Read in a While", items: staleList, showDropBadge: false, palette: p)
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 108)
        }
        .ignoresSafeArea(edges: .top)
    }

    private func emptyHomeHero(palette p: GenesisPalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Welcome to Genesis")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(p.text)
                    Text(Date.now.formatted(date: .complete, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(p.textMuted)
                }
                Spacer()
            }
            .padding(.top, 56)

            VStack(alignment: .leading, spacing: 12) {
                Text("Your library is empty")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(p.text)
                Text("Connect a manga source, import a .cbz archive, or restore a Tachimanga/Eclipse backup to get started.")
                    .font(.footnote)
                    .foregroundStyle(p.textMuted)

                HStack(spacing: 10) {
                    Button {
                        Haptics.selection()
                        store.browseSubTab = "sources"
                        store.activeTab = .browse
                    } label: {
                        Label("Add Sources", systemImage: "globe")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(p.onAction)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(p.action, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        Haptics.selection()
                        store.activeTab = .settings
                    } label: {
                        Label("Import Backup", systemImage: "square.and.arrow.down")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(p.text)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(p.surface2, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(p.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
        }
        .padding(.horizontal, 16)
    }

    private func posterHeroCard(_ hero: MangaRecord, palette p: GenesisPalette) -> some View {
        ZStack(alignment: .bottom) {
            CoverView(manga: hero, blurred: store.isBlurred(hero), cornerRadius: 0)
                .frame(height: 390)
                .frame(maxWidth: .infinity)
                .clipped()
                .overlay(
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.55),
                            Color.black.opacity(0.15),
                            p.canvas
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Late night read?")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(.white)
                        Text(Date.now.formatted(date: .complete, time: .omitted))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.78))
                    }
                    Spacer()
                    Button {
                        store.activeTab = .library
                    } label: {
                        Image(systemName: "bell.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 56)

                Spacer(minLength: 10)

                // Glass Resume Card
                HStack(spacing: 14) {
                    CoverView(manga: hero, blurred: store.isBlurred(hero), cornerRadius: 10)
                        .frame(width: 66, height: 96)
                        .onTapGesture { store.detailManga = hero }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(hero.author.uppercased())
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.72))
                        Text(hero.title)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("Ch. \(Int(hero.currentChapterNumber)) · Page \(hero.currentPage) / \(hero.totalPages)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.82))

                        GeometryReader { geo in
                            let pct = Double(max(1, hero.currentPage)) / Double(max(1, hero.totalPages))
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.22))
                                Capsule().fill(p.action).frame(width: max(10, geo.size.width * min(1, pct)))
                            }
                        }
                        .frame(height: 5)
                        .padding(.top, 4)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { store.detailManga = hero }

                    Button {
                        store.openReader(for: hero)
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.callout.weight(.bold))
                            .foregroundStyle(Color(hex: "#0B0B0E"))
                            .frame(width: 44, height: 44)
                            .background(Color.white, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(14)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                )
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
    }

    private func newDropsCard(_ drops: [MangaRecord], palette p: GenesisPalette) -> some View {
        VStack(spacing: 8) {
            ForEach(drops) { item in
                Button {
                    store.openReader(for: item)
                } label: {
                    HStack(spacing: 12) {
                        CoverView(manga: item, blurred: store.isBlurred(item), cornerRadius: 8)
                            .frame(width: 40, height: 54)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(p.text)
                            Text("Ch. \(item.totalChapters) · \(item.sourceName)")
                                .font(.caption)
                                .foregroundStyle(p.textMuted)
                        }
                        Spacer()
                        Text("\(item.unreadCount) new")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(p.actionText)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(p.actionSoft, in: Capsule())
                            .overlay(Capsule().strokeBorder(p.action, lineWidth: 1))
                    }
                    .padding(10)
                    .background(p.surface2, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(p.surface, in: RoundedRectangle(cornerRadius: GenesisRadius.bento, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: GenesisRadius.bento, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
    }

    private func activityBento(palette p: GenesisPalette) -> some View {
        let activeDays = Set(store.sessions.map(\.localDay)).count
        let cells = (0..<65).map { idx in
            store.sessions.isEmpty ? 0 : (idx * 7 + store.sessions.count) % 5
        }

        return HStack(spacing: 10) {
            Button {
                Haptics.selection()
                store.activeTab = .history
            } label: {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 13), spacing: 3) {
                    ForEach(0..<cells.count, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(p.heatColor(level: cells[i]))
                            .frame(height: 9)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                Haptics.selection()
                store.activeTab = .history
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                        .font(.title3)
                        .foregroundStyle(p.actionText)
                        .frame(width: 34, height: 34)
                        .background(p.actionSoft, in: Circle())
                    Text("\(activeDays)")
                        .font(.system(size: 26, weight: .bold).monospacedDigit())
                        .foregroundStyle(p.text)
                }
                .padding(14)
                .frame(width: 118)
                .frame(maxHeight: .infinity)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .frame(height: 76)
    }

    private func shelfSection(title: String, items: [MangaRecord], showDropBadge: Bool, palette p: GenesisPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(p.text)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(items) { item in
                        Button {
                            store.detailManga = item
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack(alignment: .topTrailing) {
                                    CoverView(manga: item, blurred: store.isBlurred(item))
                                        .frame(width: 112, height: 168)
                                    if showDropBadge && item.unreadCount > 0 {
                                        Text("+\(item.unreadCount)")
                                            .font(.caption2.weight(.bold).monospacedDigit())
                                            .foregroundStyle(p.onAction)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(p.action, in: Capsule())
                                            .padding(6)
                                    }
                                }
                                Text(item.title)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(p.text)
                                    .lineLimit(1)
                                    .blur(radius: store.isBlurred(item) ? 5 : 0)
                                Text("Ch. \(Int(item.currentChapterNumber)) / \(item.totalChapters)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(p.textMuted)
                            }
                            .frame(width: 112, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
