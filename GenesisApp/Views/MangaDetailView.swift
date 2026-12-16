import GenesisCore
import SwiftUI

public struct MangaDetailView: View {
    @Environment(AppStore.self) private var store
    public let manga: MangaRecord

    @State private var synopsisExpanded = false
    @State private var selectedTeam = "auto"
    @State private var sortDescending = true
    @State private var filterUnreadOnly = false
    @State private var filterBookmarkedOnly = false
    @State private var showTeamSheet = false
    @State private var showCategorySheet = false
    @State private var addingToLibraryMode = false
    @State private var isSelectingChapters = false
    @State private var selectedChapterIds: Set<String> = []
    @State private var showMigrationSheet = false
    @State private var showTrackerSheet = false
    @State private var showCoverPickerSheet = false

    public init(manga: MangaRecord) {
        self.manga = manga
        let pref = manga.preferredScanlator.trimmingCharacters(in: .whitespacesAndNewlines)
        if pref.isEmpty || pref.caseInsensitiveCompare("auto") == .orderedSame {
            self._selectedTeam = State(initialValue: "auto")
        } else if pref.caseInsensitiveCompare("all") == .orderedSame {
            self._selectedTeam = State(initialValue: "all")
        } else {
            self._selectedTeam = State(initialValue: pref)
        }
    }

    private var teamOptions: [String] {
        let fetched = Set(store.chapters(for: manga.id).map(\.scanlator))
        return ["auto", "all"] + fetched.sorted()
    }

    private var displayedChapters: [ChapterRecord] {
        var list = store.chapters(for: manga.id)
        let teamKey = selectedTeam.lowercased()
        if teamKey != "auto" && teamKey != "all" {
            let filtered = list.filter { $0.scanlator.caseInsensitiveCompare(selectedTeam) == .orderedSame }
            if !filtered.isEmpty {
                list = filtered
            }
        }
        if filterUnreadOnly {
            list = list.filter { !$0.isRead }
        }
        if filterBookmarkedOnly {
            list = list.filter(\.isBookmarked)
        }
        return sortDescending ? list : list.reversed()
    }

    public var body: some View {
        let p = store.palette
        let blurred = store.isBlurred(manga)
        let activeTeamLabel = selectedTeam == "auto"
            ? (store.autoBestScanlation ? "Auto · Best Available" : "Manual")
            : (selectedTeam == "all" ? "All Teams" : selectedTeam)

        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                // Top Back & Actions Bar
                HStack(spacing: 8) {
                    Button {
                        store.detailManga = nil
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(p.text)
                            .frame(width: 38, height: 38)
                            .background(p.surface2, in: Circle())
                    }
                    .accessibilityIdentifier("detail-back-btn")

                    Text(manga.sourceName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(p.textMuted)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(p.surface2, in: Capsule())
                        .lineLimit(1)
                        .accessibilityIdentifier("detail-source-badge")

                    Spacer()

                    if manga.isNSFW && store.nsfwMode == .blur {
                        Button(blurred ? "Peek 18+" : "Re-blur") {
                            store.togglePeek(manga.id)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(p.text)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(p.surface2, in: Capsule())
                    }

                    Button {
                        let fallback = store.sources.first(where: { $0.id == manga.sourceId })?.baseUrl ?? ""
                        let target = manga.siteUrl.isEmpty ? fallback : manga.siteUrl
                        store.openSourceWebView(urlString: target, sourceName: manga.sourceName)
                    } label: {
                        Image(systemName: "safari")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(p.text)
                            .frame(width: 38, height: 38)
                            .background(p.surface2, in: Circle())
                    }
                    .accessibilityIdentifier("detail-open-browser-btn")

                    let allChs = store.chapters(for: manga.id)
                    let unreadChs = allChs.filter { !$0.isRead && !$0.isDownloaded }.sorted { $0.chapterNumber < $1.chapterNumber }
                    let downloadedCount = allChs.filter(\.isDownloaded).count
                    Menu {
                        if store.isLiveManga(manga) {
                            Button {
                                isSelectingChapters = true
                                selectedChapterIds = []
                            } label: {
                                Label("Select Chapters", systemImage: "checklist")
                            }
                            Divider()
                            Button {
                                let batch = Array(unreadChs.prefix(5))
                                Task { await store.downloadChapters(batch, for: manga) }
                            } label: {
                                Label("Download Next 5 Unread", systemImage: "arrow.down.circle")
                            }
                            .disabled(unreadChs.isEmpty)

                            Button {
                                Task { await store.downloadChapters(unreadChs, for: manga) }
                            } label: {
                                Label("Download All Unread (\(unreadChs.count))", systemImage: "arrow.down.to.line.circle")
                            }
                            .disabled(unreadChs.isEmpty)

                            if downloadedCount > 0 {
                                Divider()
                                Button(role: .destructive) {
                                    store.removeAllDownloads(for: manga)
                                } label: {
                                    Label("Delete All Downloads (\(downloadedCount))", systemImage: "trash")
                                }
                            }
                        } else {
                            Text("Offline downloads are available for live source manga.")
                        }
                    } label: {
                        Image(systemName: downloadedCount > 0 ? "arrow.down.circle.fill" : "arrow.down.circle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(downloadedCount > 0 ? Color.green : p.text)
                            .frame(width: 38, height: 38)
                            .background(p.surface2, in: Circle())
                    }
                    .accessibilityIdentifier("detail-download-menu-btn")

                    Menu {
                        Button {
                            showTeamSheet = true
                        } label: {
                            Label("Chapter Filters & Team", systemImage: "line.3.horizontal.decrease")
                        }
                        Button {
                            showCoverPickerSheet = true
                        } label: {
                            Label("Change Cover Art", systemImage: "photo.on.rectangle.angled")
                        }
                        .accessibilityIdentifier("detail-change-cover-btn")
                        Button {
                            showMigrationSheet = true
                        } label: {
                            Label("Migrate to Another Source", systemImage: "arrow.left.arrow.right")
                        }
                        .accessibilityIdentifier("detail-migrate-btn")
                        Button {
                            showTrackerSheet = true
                        } label: {
                            Label("Track on AniList / MAL", systemImage: "checklist")
                        }
                        .accessibilityIdentifier("detail-tracker-btn")
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.headline)
                            .foregroundStyle(p.text)
                            .frame(width: 38, height: 38)
                            .background(p.surface2, in: Circle())
                    }
                    .accessibilityIdentifier("detail-more-menu")
                }
                .padding(.top, 8)

                // Hero Poster + Metadata
                HStack(alignment: .top, spacing: 14) {
                    ZStack(alignment: .bottomTrailing) {
                        CoverView(manga: manga, blurred: blurred)
                            .frame(width: 108, height: 162)

                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(5)
                            .background(Color.black.opacity(0.68), in: Circle())
                            .padding(6)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        Haptics.selection()
                        showCoverPickerSheet = true
                    }
                    .accessibilityIdentifier("detail-cover-poster")

                    VStack(alignment: .leading, spacing: 5) {
                        ExpandableMangaTitle(
                            title: manga.title,
                            font: .title2.weight(.bold),
                            color: p.text,
                            accentColor: p.actionText,
                            collapsedLines: 2,
                            maxLength: 34,
                            blurred: blurred,
                            accessibilityID: "detail-manga-title"
                        )

                        if let progressStatus = store.readingStatus(for: manga) {
                            ReadingStatusBadgeView(status: progressStatus)
                        }

                        Text(manga.author)
                            .font(.subheadline)
                            .foregroundStyle(p.textMuted)

                        Text("\(manga.status) · \(manga.sourceName)")
                            .font(.caption)
                            .foregroundStyle(p.textMuted)

                        Text(String(format: "%.1f h read", manga.hoursRead))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(p.textMuted)

                        if !manga.siteUrl.isEmpty {
                            Button {
                                store.openWebsite(manga.siteUrl)
                            } label: {
                                Text(manga.siteUrl)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(p.actionText)
                                    .lineLimit(1)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Action Strip (In Library | Categories | Web View)
                HStack {
                    Button {
                        if manga.inLibrary {
                            store.toggleInLibrary(manga)
                        } else {
                            addingToLibraryMode = true
                            showCategorySheet = true
                        }
                    } label: {
                        Label(manga.inLibrary ? "In Library" : "Add to Library", systemImage: manga.inLibrary ? "heart.fill" : "heart")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(manga.inLibrary ? p.actionText : p.text)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("detail-add-library-btn")

                    Button {
                        addingToLibraryMode = false
                        showCategorySheet = true
                    } label: {
                        let catCount = store.categories(for: manga.id).count
                        Label(catCount > 0 ? "Categories (\(catCount))" : "Categories", systemImage: "tag")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(p.text)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("detail-categories-btn")

                    Button {
                        let fallback = store.sources.first(where: { $0.id == manga.sourceId })?.baseUrl ?? "https://mangadex.org"
                        store.openSourceWebView(
                            urlString: manga.siteUrl.isEmpty ? fallback : manga.siteUrl,
                            sourceName: manga.sourceName
                        )
                    } label: {
                        Label("Web View", systemImage: "globe")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(p.text)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                    }
                }
                .padding(.vertical, 6)

                // Expandable Synopsis
                if !manga.synopsis.isEmpty {
                    Button {
                        withAnimation { synopsisExpanded.toggle() }
                    } label: {
                        Text(manga.synopsis)
                            .font(.footnote)
                            .foregroundStyle(p.textMuted)
                            .lineLimit(synopsisExpanded ? nil : 2)
                            .multilineTextAlignment(.leading)
                    }
                    .buttonStyle(.plain)
                }

                // Tags
                let allTags = manga.genres + manga.themes
                if !allTags.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(allTags, id: \.self) { tag in
                                Text(tag)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(p.text)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .strokeBorder(p.cardRim, lineWidth: 1)
                                    )
                            }
                        }
                    }
                }

                // Completed Chapters Progress Bar
                let allChsForProgress = store.chapters(for: manga.id)
                let progressTotal = max(manga.totalChapters, allChsForProgress.count)
                let progressRead = allChsForProgress.isEmpty
                    ? min(manga.readChapters, progressTotal)
                    : allChsForProgress.filter(\.isRead).count
                let progressRatio = progressTotal > 0 ? min(1.0, Double(progressRead) / Double(progressTotal)) : 0.0
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Completed Progress")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(p.textMuted)
                        Spacer()
                        Text("\(progressRead) / \(progressTotal) ch (\(Int(round(progressRatio * 100)))%)")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(progressRatio >= 1.0 && progressTotal > 0 ? Color(hex: "#22C55E") : p.text)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(p.surface2)
                            Capsule()
                                .fill(progressRatio >= 1.0 && progressTotal > 0 ? Color(hex: "#22C55E") : p.action)
                                .frame(width: progressRead > 0 ? max(8, geo.size.width * progressRatio) : 0)
                        }
                    }
                    .frame(height: 6)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
                .accessibilityIdentifier("detail-progress-bar")

                // Primary Resume CTA
                Button {
                    store.openReader(for: manga)
                } label: {
                    Text("Continue reading Ch. \(Int(manga.currentChapterNumber))")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(p.onAction)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(p.action, in: Capsule())
                }
                .buttonStyle(.plain)

                // Chapters Header & Scanlation Team Picker
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(max(manga.totalChapters, displayedChapters.count)) Chapters")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(p.text)
                        Button {
                            showTeamSheet = true
                        } label: {
                            Text("Team: \(activeTeamLabel) ⌄")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(p.actionText)
                        }
                        .accessibilityIdentifier("detail-team-btn")
                    }

                    Spacer()

                    Button {
                        Task { await store.refreshChapters(for: manga) }
                    } label: {
                        if store.isLoadingChapters {
                            ProgressView()
                                .frame(width: 34, height: 34)
                                .background(p.surface2, in: Circle())
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .frame(width: 34, height: 34)
                                .background(p.surface2, in: Circle())
                                .foregroundStyle(p.text)
                        }
                    }

                    Button {
                        sortDescending.toggle()
                        Haptics.selection()
                    } label: {
                        Image(systemName: sortDescending ? "arrow.down" : "arrow.up")
                            .frame(width: 34, height: 34)
                            .background(p.surface2, in: Circle())
                            .foregroundStyle(p.text)
                    }

                    Button {
                        showTeamSheet = true
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease")
                            .frame(width: 34, height: 34)
                            .background(p.surface2, in: Circle())
                            .foregroundStyle(p.text)
                    }
                }
                .padding(.top, 4)

                // Chapter Rows
                if store.isLoadingChapters && displayedChapters.isEmpty {
                    VStack(spacing: 10) {
                        ProgressView()
                            .tint(p.actionText)
                        Text("Loading chapters from \(manga.sourceName)...")
                            .font(.caption)
                            .foregroundStyle(p.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
                } else if displayedChapters.isEmpty {
                    VStack(spacing: 10) {
                        Text(store.chapterLoadError ?? "No chapters loaded yet")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(p.textMuted)
                            .multilineTextAlignment(.center)
                        HStack(spacing: 10) {
                            Button {
                                Task { await store.refreshChapters(for: manga) }
                            } label: {
                                Label("Reload Chapters", systemImage: "arrow.clockwise")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(p.onAction)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(p.action, in: Capsule())
                            }
                            .buttonStyle(.plain)

                            if store.isLiveManga(manga) {
                                Button {
                                    let targetURL = manga.siteUrl.isEmpty
                                        ? (store.sources.first(where: { $0.id == manga.sourceId })?.baseUrl ?? "")
                                        : manga.siteUrl
                                    store.openSourceWebView(
                                        urlString: targetURL,
                                        sourceName: manga.sourceName,
                                        isVerificationPrompt: true
                                    ) {
                                        Task { await store.refreshChapters(for: manga) }
                                    }
                                } label: {
                                    Label("Open in WebView", systemImage: "safari")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(p.text)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(p.surface2, in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                } else {
                    if isSelectingChapters {
                        VStack(spacing: 10) {
                            HStack(spacing: 10) {
                                Text("\(selectedChapterIds.count) selected")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .foregroundStyle(p.text)
                                Spacer()
                                Button("Select All") {
                                    selectedChapterIds = Set(displayedChapters.map(\.id))
                                    Haptics.selection()
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(p.actionText)

                                Button("None") {
                                    selectedChapterIds.removeAll()
                                    Haptics.selection()
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(p.textMuted)

                                Button("Cancel") {
                                    isSelectingChapters = false
                                    selectedChapterIds.removeAll()
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(p.textMuted)
                            }

                            HStack(spacing: 8) {
                                if store.isLiveManga(manga) {
                                    Button {
                                        let picked = displayedChapters.filter { selectedChapterIds.contains($0.id) }
                                        isSelectingChapters = false
                                        selectedChapterIds.removeAll()
                                        Task { await store.downloadChapters(picked, for: manga) }
                                    } label: {
                                        Label("Download", systemImage: "arrow.down.circle")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(p.onAction)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                            .background(p.action, in: Capsule())
                                    }
                                    .disabled(selectedChapterIds.isEmpty)
                                }

                                Button {
                                    let ids = Array(selectedChapterIds)
                                    isSelectingChapters = false
                                    selectedChapterIds.removeAll()
                                    store.setChaptersRead(mangaId: manga.id, chapterIds: ids, isRead: true)
                                } label: {
                                    Text("Mark Read")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(p.text)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(p.surface2, in: Capsule())
                                }
                                .disabled(selectedChapterIds.isEmpty)

                                Button {
                                    let ids = Array(selectedChapterIds)
                                    isSelectingChapters = false
                                    selectedChapterIds.removeAll()
                                    store.setChaptersRead(mangaId: manga.id, chapterIds: ids, isRead: false)
                                } label: {
                                    Text("Mark Unread")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(p.text)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(p.surface2, in: Capsule())
                                }
                                .disabled(selectedChapterIds.isEmpty)
                            }
                        }
                        .padding(12)
                        .background(p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(p.action.opacity(0.45), lineWidth: 1))
                        .accessibilityIdentifier("detail-chapter-selection-bar")
                    }

                    VStack(spacing: 0) {
                        ForEach(displayedChapters) { ch in
                            let isSelected = selectedChapterIds.contains(ch.id)
                            HStack(spacing: 10) {
                                Button {
                                    if isSelectingChapters {
                                        if isSelected {
                                            selectedChapterIds.remove(ch.id)
                                        } else {
                                            selectedChapterIds.insert(ch.id)
                                        }
                                        Haptics.selection()
                                    } else {
                                        store.openReader(for: manga, chapterNumber: ch.chapterNumber)
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        if isSelectingChapters {
                                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                                .font(.title3)
                                                .foregroundStyle(isSelected ? p.actionText : p.textMuted)
                                        }
                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack(spacing: 6) {
                                                Text(ch.name)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(ch.isRead ? p.textMuted : p.text)
                                                if ch.isBookmarked {
                                                    Image(systemName: "bookmark.fill")
                                                        .font(.caption2)
                                                        .foregroundStyle(p.actionText)
                                                }
                                            }
                                            Text("\(ch.uploadedAt.formatted(date: .abbreviated, time: .omitted)) · \(ch.scanlator)")
                                                .font(.caption)
                                                .foregroundStyle(p.textMuted)
                                        }
                                        Spacer()
                                        if !isSelectingChapters {
                                            Image(systemName: "play.circle")
                                                .font(.title3)
                                                .foregroundStyle(p.actionText)
                                        }
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                if let progress = store.downloadingChapterProgress[ch.id] {
                                    ProgressView(value: progress)
                                        .progressViewStyle(.circular)
                                        .frame(width: 28, height: 28)
                                } else if ch.isDownloaded {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(.green)
                                        .frame(width: 28, height: 28)
                                }
                            }
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                            .contextMenu {
                                Button {
                                    isSelectingChapters = true
                                    selectedChapterIds = [ch.id]
                                } label: {
                                    Label("Select Multiple Chapters", systemImage: "checklist")
                                }

                                if store.isLiveManga(manga) && !ch.isDownloaded {
                                    Button {
                                        Task { await store.downloadChapter(ch, for: manga) }
                                    } label: {
                                        Label("Download Chapter", systemImage: "arrow.down.circle")
                                    }
                                } else if ch.isDownloaded {
                                    Button(role: .destructive) {
                                        store.removeDownloadedChapter(ch)
                                    } label: {
                                        Label("Delete Download", systemImage: "trash")
                                    }
                                }

                                if ch.isRead {
                                    Button {
                                        store.setChaptersRead(mangaId: manga.id, chapterIds: [ch.id], isRead: false)
                                    } label: {
                                        Label("Mark as Unread", systemImage: "eye.slash")
                                    }
                                } else {
                                    Button {
                                        store.setChaptersRead(mangaId: manga.id, chapterIds: [ch.id], isRead: true)
                                    } label: {
                                        Label("Mark as Read", systemImage: "checkmark.circle")
                                    }
                                }

                                Button("Cancel", role: .cancel) {}
                            }
                            Divider().overlay(p.cardRim)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 108)
        }
        .background(p.canvas)
        .task(id: manga.id) {
            if store.isLiveManga(manga) && store.chapters(for: manga.id).isEmpty {
                await store.refreshChapters(for: manga)
            }
        }
        .sheet(isPresented: $showCategorySheet) {
            CategoryAssignSheet(manga: manga, addingToLibrary: addingToLibraryMode)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showMigrationSheet) {
            SourceMigrationSheet(sourceManga: manga)
        }
        .sheet(isPresented: $showTrackerSheet) {
            TrackerLinkSheet(manga: manga)
        }
        .sheet(isPresented: $showCoverPickerSheet) {
            CoverPickerSheet(manga: manga)
        }
        .sheet(isPresented: $showTeamSheet) {
            NavigationStack {
                List {
                    Section("Chapter Filters") {
                        Toggle("Unread Only", isOn: $filterUnreadOnly)
                        Toggle("Bookmarked Only", isOn: $filterBookmarkedOnly)
                    }

                    Section("Scanlation / Translation Team") {
                        ForEach(teamOptions, id: \.self) { opt in
                            Button {
                                selectedTeam = opt
                                Haptics.selection()
                                store.setPreferredScanlator(for: manga.id, scanlator: opt)
                                showTeamSheet = false
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(opt == "auto" ? "Auto (Best Available)" : (opt == "all" ? "All Teams" : opt))
                                            .foregroundStyle(p.text)
                                        if opt == "auto" {
                                            Text("Ranks verified groups & completeness automatically")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    if selectedTeam == opt {
                                        Image(systemName: "checkmark").foregroundStyle(p.actionText)
                                    }
                                }
                            }
                        }
                    }
                }
                .navigationTitle("Chapters & Scanlation Team")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showTeamSheet = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }
}
