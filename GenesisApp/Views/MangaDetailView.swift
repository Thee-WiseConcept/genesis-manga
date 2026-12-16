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
                HStack {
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
                        showTeamSheet = true
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.headline)
                            .foregroundStyle(p.text)
                            .frame(width: 38, height: 38)
                            .background(p.surface2, in: Circle())
                    }
                }
                .padding(.top, 8)

                // Hero Poster + Metadata
                HStack(alignment: .top, spacing: 14) {
                    CoverView(manga: manga, blurred: blurred)
                        .frame(width: 108, height: 162)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(manga.title)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(p.text)
                            .blur(radius: blurred ? 5 : 0)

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
                        store.toggleInLibrary(manga)
                    } label: {
                        Label(manga.inLibrary ? "In Library" : "Add", systemImage: manga.inLibrary ? "heart.fill" : "heart")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(manga.inLibrary ? p.actionText : p.text)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                    }

                    Button {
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
                        store.openWebsite(manga.siteUrl.isEmpty ? "https://mangadex.org" : manga.siteUrl)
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
                    VStack(spacing: 0) {
                        ForEach(displayedChapters) { ch in
                            Button {
                                store.openReader(for: manga, chapterNumber: ch.chapterNumber)
                            } label: {
                                HStack {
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
                                    Image(systemName: "play.circle")
                                        .font(.title3)
                                        .foregroundStyle(p.actionText)
                                }
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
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
            CategoryAssignSheet(manga: manga)
                .presentationDetents([.medium, .large])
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
