import GenesisCore
import SwiftUI

public struct HomeView: View {
    @Environment(AppStore.self) private var store
    @State private var showUpdatesSheet = false

    public init() {}

    private static let dayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd"
        return df
    }()

    private static let monthFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "MMM"
        return df
    }()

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
                        shelfSection(
                            title: "Continue Reading",
                            countLabel: "\(continueList.count) active",
                            items: continueList,
                            showDropBadge: false,
                            palette: p
                        )
                    }

                    if !updatesList.isEmpty {
                        shelfSection(
                            title: "Updates",
                            countLabel: "\(updatesList.count) \(updatesList.count == 1 ? "title" : "titles")",
                            items: updatesList,
                            showDropBadge: true,
                            palette: p
                        )
                    }

                    trendingSection(palette: p)

                    if !staleList.isEmpty {
                        shelfSection(
                            title: "Haven't Read in a While",
                            countLabel: "\(staleList.count) \(staleList.count == 1 ? "title" : "titles")",
                            items: staleList,
                            showDropBadge: false,
                            palette: p
                        )
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 108)
        }
        .ignoresSafeArea(edges: .top)
        .task {
            await store.loadHomeTrendingIfNeeded()
            if store.autoCheckLibraryUpdates {
                await store.checkLibraryUpdates()
            }
        }
        .sheet(isPresented: $showUpdatesSheet) {
            UpdatesFeedSheet()
        }
    }

    private func emptyHomeHero(palette p: GenesisPalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(HomeGreeting.message())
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
                        Text(HomeGreeting.message())
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(.white)
                        Text(Date.now.formatted(date: .complete, time: .omitted))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.78))
                    }
                    Spacer()
                    Button {
                        showUpdatesSheet = true
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "bell.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                                .background(.ultraThinMaterial, in: Circle())
                            if !store.recentChapterDrops.isEmpty {
                                Circle()
                                    .fill(p.action)
                                    .frame(width: 9, height: 9)
                                    .offset(x: -1, y: 1)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home-updates-btn")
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

    // MARK: - Activity Heatmap & Consecutive Reading Streak

    private func secondsByLocalDay() -> [String: Int] {
        var map: [String: Int] = [:]
        for session in store.sessions {
            map[session.localDay, default: 0] += max(0, session.activeSeconds)
        }
        return map
    }

    private func currentStreakDays(secondsByDay: [String: Int]) -> Int {
        let cal = Calendar(identifier: .gregorian)
        let today = cal.startOfDay(for: Date())
        let todayKey = Self.dayFormatter.string(from: today)
        let yesterday = cal.date(byAdding: .day, value: -1, to: today) ?? today
        let yesterdayKey = Self.dayFormatter.string(from: yesterday)

        var cursor: Date
        if (secondsByDay[todayKey] ?? 0) > 0 {
            cursor = today
        } else if (secondsByDay[yesterdayKey] ?? 0) > 0 {
            cursor = yesterday
        } else {
            return 0
        }

        var streak = 0
        for _ in 0..<3650 {
            let key = Self.dayFormatter.string(from: cursor)
            if (secondsByDay[key] ?? 0) > 0 {
                streak += 1
                guard let prev = cal.date(byAdding: .day, value: -1, to: cursor) else { break }
                cursor = prev
            } else {
                break
            }
        }
        return streak
    }

    private func heatLevel(forSeconds sec: Int) -> Int {
        if sec <= 0 { return 0 }
        if sec < 600 { return 1 }
        if sec < 1800 { return 2 }
        if sec < 3600 { return 3 }
        return 4
    }

    private func activityBento(palette p: GenesisPalette) -> some View {
        let weekCount = 14
        let secondsMap = secondsByLocalDay()
        let streak = currentStreakDays(secondsByDay: secondsMap)

        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2 // Monday

        let today = cal.startOfDay(for: Date())
        let weekday = cal.component(.weekday, from: today) // 1=Sun, 2=Mon...7=Sat
        let daysSinceMonday = (weekday + 5) % 7
        let thisMonday = cal.date(byAdding: .day, value: -daysSinceMonday, to: today) ?? today
        let startMonday = cal.date(byAdding: .weekOfYear, value: -(weekCount - 1), to: thisMonday) ?? thisMonday

        let weekMondays: [Date] = (0..<weekCount).compactMap {
            cal.date(byAdding: .weekOfYear, value: $0, to: startMonday)
        }

        var monthLabels: [String] = []
        var lastMonth = -1
        for monday in weekMondays {
            let monthNum = cal.component(.month, from: monday)
            if monthNum != lastMonth {
                monthLabels.append(Self.monthFormatter.string(from: monday))
                lastMonth = monthNum
            }
        }

        return HStack(spacing: 10) {
            Button {
                Haptics.selection()
                store.activeTab = .history
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .top, spacing: 6) {
                        VStack(spacing: 2) {
                            ForEach(0..<7, id: \.self) { row in
                                let label = row == 0 ? "M" : (row == 2 ? "W" : (row == 4 ? "F" : ""))
                                Text(label)
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundStyle(p.textSubtle)
                                    .frame(width: 10, height: 8)
                            }
                        }

                        HStack(spacing: 3) {
                            ForEach(0..<weekMondays.count, id: \.self) { wIdx in
                                VStack(spacing: 2) {
                                    ForEach(0..<7, id: \.self) { dIdx in
                                        let cellDate = cal.date(byAdding: .day, value: dIdx, to: weekMondays[wIdx]) ?? weekMondays[wIdx]
                                        let isFuture = cellDate > today
                                        let dayKey = Self.dayFormatter.string(from: cellDate)
                                        let level = isFuture ? 0 : heatLevel(forSeconds: secondsMap[dayKey] ?? 0)
                                        RoundedRectangle(cornerRadius: 2.2, style: .continuous)
                                            .fill(p.heatColor(level: level).opacity(isFuture ? 0.35 : 1.0))
                                            .frame(width: 8, height: 8)
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    HStack {
                        ForEach(Array(monthLabels.enumerated()), id: \.offset) { idx, mLabel in
                            Text(mLabel)
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(p.textSubtle)
                            if idx < monthLabels.count - 1 {
                                Spacer(minLength: 4)
                            }
                        }
                    }
                    .padding(.leading, 16)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                Haptics.selection()
                store.activeTab = .history
            } label: {
                VStack(spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: "flame.fill")
                            .font(.title3)
                            .foregroundStyle(p.actionText)
                            .frame(width: 34, height: 34)
                            .background(p.actionSoft, in: Circle())
                        Text("\(streak)")
                            .font(.system(size: 26, weight: .bold).monospacedDigit())
                            .foregroundStyle(p.text)
                    }
                    Text("day streak")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(p.textMuted)
                }
                .padding(12)
                .frame(width: 112)
                .frame(maxHeight: .infinity)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .frame(height: 102)
    }

    private func trendingSection(palette p: GenesisPalette) -> some View {
        let sourceTitle = store.homeTrendingSourceName.isEmpty ? "Live Sources" : store.homeTrendingSourceName
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Trending on \(sourceTitle)")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(p.text)
                Spacer()
                if store.isLoadingHomeTrending {
                    ProgressView().scaleEffect(0.75)
                } else {
                    Text("\(store.homeTrendingManga.count) titles")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(p.textMuted)
                    Button {
                        Task { await store.loadHomeTrendingIfNeeded(force: true) }
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(p.actionText)
                            .padding(6)
                            .background(p.surface2, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            }

            if store.homeTrendingManga.isEmpty && !store.isLoadingHomeTrending {
                HStack {
                    Text("Pull trending titles from \(sourceTitle)")
                        .font(.caption)
                        .foregroundStyle(p.textMuted)
                    Spacer()
                    Button("Refresh") {
                        Task { await store.loadHomeTrendingIfNeeded(force: true) }
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(p.actionText)
                }
                .padding(12)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(store.homeTrendingManga) { item in
                            Button {
                                store.openRemoteManga(item)
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    CoverView(manga: item, blurred: store.isBlurred(item))
                                        .frame(width: 112, height: 168)
                                    Text(item.title)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(p.text)
                                        .lineLimit(1)
                                        .blur(radius: store.isBlurred(item) ? 5 : 0)
                                    Text(item.status)
                                        .font(.caption2)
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

    private func shelfSection(
        title: String,
        countLabel: String,
        items: [MangaRecord],
        showDropBadge: Bool,
        palette p: GenesisPalette
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(p.text)
                Spacer()
                Text(countLabel)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(p.textMuted)
            }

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
