import GenesisCore
import SwiftUI
import UniformTypeIdentifiers

public struct BrowseView: View {
    @Environment(AppStore.self) private var store

    @State private var searchQuery = ""
    @State private var sourceFilterQuery = ""
    @State private var selectedMainSourceName = "All Sources"
    @State private var feedSort = "popular" // popular | latest
    @State private var showFilterSheet = false
    @State private var filterStatus = "Any"
    @State private var filterGenre = ""
    @State private var filterTheme = ""
    @State private var filterDate = "Any time"
    @State private var showCBZImporter = false
    @State private var showRepoSheet = false
    @State private var showManageReposSheet = false
    @State private var repoNameInput = ""
    @State private var repoURLInput = ""

    public init() {}

    private var filteredSearchResults: [MangaRecord] {
        let base = store.visibleManga.filter { manga in
            if selectedMainSourceName != "All Sources" && !manga.sourceName.localizedCaseInsensitiveContains(selectedMainSourceName) {
                return false
            }
            if filterStatus != "Any" && manga.status != filterStatus { return false }
            if !filterGenre.isEmpty && !manga.genres.contains(filterGenre) { return false }
            if !filterTheme.isEmpty && !manga.themes.contains(filterTheme) { return false }
            if filterDate == "Recently Added" && Date().timeIntervalSince(manga.dateAdded) > 10 * 86400 { return false }
            if !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                let q = searchQuery.lowercased()
                return manga.title.lowercased().contains(q)
                    || manga.author.lowercased().contains(q)
                    || manga.genresCSV.lowercased().contains(q)
            }
            return true
        }
        return base.sorted { a, b in
            if feedSort == "latest" {
                return a.dateAdded > b.dateAdded
            }
            return a.totalMinutesRead > b.totalMinutesRead
        }
    }

    public var body: some View {
        let p = store.palette

        VStack(spacing: 0) {
            // Dual Search | Sources Header
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    HStack(spacing: 16) {
                        Button {
                            store.browseSubTab = "search"
                            Haptics.selection()
                        } label: {
                            Text("Search")
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(store.browseSubTab == "search" ? p.text : p.textSubtle)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("browse-search-tab")

                        Button {
                            store.browseSubTab = "sources"
                            Haptics.selection()
                        } label: {
                            Text("Sources")
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(store.browseSubTab == "sources" ? p.text : p.textSubtle)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("browse-sources-tab")
                    }

                    Spacer()

                    if store.browseSubTab == "search" {
                        Menu {
                            Button("All Sources") { selectedMainSourceName = "All Sources" }
                            ForEach(store.sources.filter(\.isInstalled)) { src in
                                Button(src.name) { selectedMainSourceName = src.name }
                            }
                        } label: {
                            Text("Source: \(selectedMainSourceName) ⌄")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(p.text)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(p.surface2, in: Capsule())
                        }
                    }
                }

                if store.browseSubTab == "search" {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(p.textMuted)
                        TextField("Search \(selectedMainSourceName)...", text: $searchQuery)
                            .foregroundStyle(p.text)
                            .font(.subheadline)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    HStack {
                        HStack(spacing: 2) {
                            Button {
                                feedSort = "popular"
                                Haptics.selection()
                            } label: {
                                Text("Popular")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(feedSort == "popular" ? p.text : p.textMuted)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 6)
                                    .background(feedSort == "popular" ? p.surface3 : Color.clear, in: Capsule())
                            }
                            Button {
                                feedSort = "latest"
                                Haptics.selection()
                            } label: {
                                Text("Latest")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(feedSort == "latest" ? p.text : p.textMuted)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 6)
                                    .background(feedSort == "latest" ? p.surface3 : Color.clear, in: Capsule())
                            }
                        }
                        .padding(3)
                        .background(p.surface2, in: Capsule())

                        Spacer()

                        Button { showFilterSheet = true } label: {
                            Label("Filters", systemImage: "line.3.horizontal.decrease.circle")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(p.actionText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(p.actionSoft, in: Capsule())
                        }
                        .accessibilityIdentifier("search-filter-btn")
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 10)

            ScrollView(.vertical, showsIndicators: false) {
                if store.browseSubTab == "sources" {
                    sourcesHubContent(palette: p)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 108)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(filteredSearchResults) { item in
                            searchResultRow(item, palette: p)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 165)
                }
            }
        }
        .sheet(isPresented: $showFilterSheet) {
            filterSheet(palette: p)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showRepoSheet) {
            NavigationStack {
                Form {
                    Section("Add Genesis JS / Suwayomi / OPDS URL") {
                        TextField("Source Name (e.g. Comick Mirror)", text: $repoNameInput)
                            .accessibilityIdentifier("repo-name-input")
                        TextField("https://example.org/index.min.json", text: $repoURLInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("repo-url-input")
                        Button("Verify & Add Repo") {
                            store.addCustomSource(name: repoNameInput, url: repoURLInput)
                            repoNameInput = ""
                            repoURLInput = ""
                            showRepoSheet = false
                        }
                        .accessibilityIdentifier("repo-save-btn")
                    }
                    Section {
                        Text("Genesis ships with zero bundled repositories. Connect your own local Komga/Suwayomi server, OPDS catalog, or JS repo URL.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("Add Source Repo")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { showRepoSheet = false } }
                }
            }
        }
        .sheet(isPresented: $showManageReposSheet) {
            NavigationStack {
                List {
                    let active = store.sources.filter(\.isInstalled)
                    let removed = store.sources.filter { !$0.isInstalled }

                    Section("Installed Sources (\(active.count))") {
                        ForEach(active) { src in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(src.name).font(.subheadline.weight(.semibold))
                                    Text(src.baseUrl.isEmpty ? src.repoName : src.baseUrl)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if src.isMain {
                                    Text("MAIN")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(p.actionText)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(p.actionSoft, in: Capsule())
                                }
                            }
                            .swipeActions(edge: .trailing) {
                                Button("Remove", role: .destructive) {
                                    store.removeSource(src.id)
                                }
                                if !src.isMain {
                                    Button("Pin Main") {
                                        store.pinMainSource(src.id)
                                    }
                                    .tint(.blue)
                                }
                            }
                        }
                    }

                    if !removed.isEmpty {
                        Section("Removed Sources") {
                            ForEach(removed) { src in
                                HStack {
                                    Text(src.name)
                                    Spacer()
                                    Button("Restore") {
                                        store.restoreSource(src.id)
                                    }
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(p.actionText)
                                }
                            }
                        }
                    }
                }
                .navigationTitle("Manage Sources")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showManageReposSheet = false }
                    }
                }
            }
        }
        .fileImporter(
            isPresented: $showCBZImporter,
            allowedContentTypes: [
                .item,
                .data,
                .zip,
                UTType(filenameExtension: "cbz") ?? .item
            ],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    store.importLocalCBZ(from: url)
                }
            case .failure(let error):
                store.showToast("Could not open archive: \(error.localizedDescription)")
            }
        }
    }

    private func sourcesHubContent(palette p: GenesisPalette) -> some View {
        let installed = store.sources.filter {
            $0.isInstalled && (store.nsfwMode != .hide || !$0.isNSFW)
        }
        let mainSrc = store.mainSource
        let sq = sourceFilterQuery.trimmingCharacters(in: .whitespaces).lowercased()
        let others = installed.filter {
            $0.id != mainSrc?.id && (sq.isEmpty || $0.name.lowercased().contains(sq) || $0.repoName.lowercased().contains(sq))
        }

        return VStack(alignment: .leading, spacing: 12) {
            Text("YOUR LIBRARIES")
                .font(.caption2.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(p.textMuted)

            Button {
                showCBZImporter = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "folder.fill")
                        .font(.title3)
                        .foregroundStyle(p.textMuted)
                        .frame(width: 42, height: 42)
                        .background(p.surface2, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Local Manga")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(p.text)
                        Text("Import .cbz / .zip files on this device")
                            .font(.caption)
                            .foregroundStyle(p.textMuted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(p.textSubtle)
                }
                .padding(13)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("sources-local-btn")

            HStack {
                Text("REPO SOURCES")
                    .font(.caption2.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(p.textMuted)
                Spacer()
                Button("Add") { showRepoSheet = true }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(p.actionText)
                    .accessibilityIdentifier("sources-add-btn")
                Button("Manage") {
                    showManageReposSheet = true
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(p.textMuted)
                .padding(.leading, 8)
                .accessibilityIdentifier("sources-manage-btn")
            }
            .padding(.top, 4)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(p.textMuted)
                TextField("Filter sources", text: $sourceFilterQuery)
                    .foregroundStyle(p.text)
                    .font(.subheadline)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(p.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if let mainSrc {
                Text("MAIN")
                    .font(.caption2.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(p.textMuted)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Text(mainSrc.name.prefix(2).uppercased())
                            .font(.footnote.weight(.heavy))
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(Color(hex: mainSrc.accentHex), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(mainSrc.name)
                                .font(.headline.weight(.bold))
                                .foregroundStyle(p.text)
                            Text(mainSrc.repoName)
                                .font(.caption)
                                .foregroundStyle(p.textMuted)
                        }
                        Spacer()

                        Button {
                            store.openWebsite(mainSrc.baseUrl)
                        } label: {
                            Image(systemName: "safari")
                                .frame(width: 34, height: 34)
                                .background(p.surface2, in: Circle())
                                .foregroundStyle(p.textMuted)
                        }
                        Button {
                            store.removeSource(mainSrc.id)
                        } label: {
                            Image(systemName: "trash")
                                .frame(width: 34, height: 34)
                                .background(p.surface2, in: Circle())
                                .foregroundStyle(p.actionText)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedMainSourceName = mainSrc.name
                        store.browseSubTab = "search"
                    }

                    HStack(spacing: 6) {
                        badge("MAIN", bg: p.actionSoft, fg: p.actionText)
                        badge(mainSrc.language, bg: p.surface2, fg: p.textMuted)
                        badge(mainSrc.version, bg: p.surface2, fg: p.textMuted)
                        badge(mainSrc.runtime, bg: p.surface2, fg: p.textMuted)
                    }
                }
                .padding(13)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
            }

            Text("INSTALLED")
                .font(.caption2.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(p.textMuted)
                .padding(.top, 2)

            ForEach(others) { src in
                HStack(spacing: 10) {
                    Text(src.name.prefix(2).uppercased())
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Color(hex: src.accentHex), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(src.name)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(p.text)
                                .lineLimit(1)
                            if src.isNSFW {
                                Text("18+")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color(hex: "#D93648"), in: Capsule())
                            }
                        }
                        Text("\(src.repoName) / \(src.language) / \(src.version)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(p.textMuted)
                            .lineLimit(1)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedMainSourceName = src.name
                        store.browseSubTab = "search"
                    }

                    Spacer()

                    Button {
                        store.pinMainSource(src.id)
                    } label: {
                        Image(systemName: "star")
                            .font(.caption)
                            .frame(width: 32, height: 32)
                            .background(p.surface2, in: Circle())
                            .foregroundStyle(p.textMuted)
                    }
                    Button {
                        store.removeSource(src.id)
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption)
                            .frame(width: 32, height: 32)
                            .background(p.surface2, in: Circle())
                            .foregroundStyle(p.actionText)
                    }
                    Button {
                        store.openWebsite(src.baseUrl)
                    } label: {
                        Image(systemName: "safari")
                            .font(.caption)
                            .frame(width: 32, height: 32)
                            .background(p.surface2, in: Circle())
                            .foregroundStyle(p.textMuted)
                    }
                }
                .padding(12)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
            }
        }
    }

    private func badge(_ text: String, bg: Color, fg: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(fg)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(bg, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func searchResultRow(_ item: MangaRecord, palette p: GenesisPalette) -> some View {
        HStack(spacing: 12) {
            CoverView(manga: item, blurred: store.isBlurred(item), cornerRadius: 9)
                .frame(width: 54, height: 80)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(p.text)
                    .lineLimit(1)
                    .blur(radius: store.isBlurred(item) ? 5 : 0)
                Text("\(item.sourceName) · \(item.totalChapters) ch")
                    .font(.caption)
                    .foregroundStyle(p.textMuted)
                Text((item.genres + item.themes).joined(separator: " · "))
                    .font(.caption2)
                    .foregroundStyle(p.textSubtle)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
            .onTapGesture { store.detailManga = item }

            Spacer()

            Button {
                store.openReader(for: item)
            } label: {
                Image(systemName: "play.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(p.actionText)
                    .frame(width: 34, height: 34)
                    .background(p.actionSoft, in: Circle())
            }
            .buttonStyle(.plain)

            Button {
                store.toggleInLibrary(item)
            } label: {
                Image(systemName: item.inLibrary ? "checkmark" : "plus")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(item.inLibrary ? Color.green : p.actionText)
                    .frame(width: 34, height: 34)
                    .background((item.inLibrary ? Color.green.opacity(0.16) : Color.clear), in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(11)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
    }

    private func filterSheet(palette p: GenesisPalette) -> some View {
        NavigationStack {
            Form {
                Section("Upload Date & Recency") {
                    Picker("Date", selection: $filterDate) {
                        ForEach(["Any time", "Today", "Last 7 days", "Recently Added"], id: \.self) { Text($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Publication Status") {
                    Picker("Status", selection: $filterStatus) {
                        ForEach(["Any", "Ongoing", "Completed"], id: \.self) { Text($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Tags & Genres") {
                    Picker("Genre", selection: $filterGenre) {
                        Text("Any").tag("")
                        ForEach(["Dark Fantasy", "Action", "Mystery", "Cyberpunk", "Slice of Life", "Romance", "Adventure"], id: \.self) {
                            Text($0).tag($0)
                        }
                    }
                }
                Section("Themes") {
                    Picker("Theme", selection: $filterTheme) {
                        Text("Any").tag("")
                        ForEach(["Post-Apocalyptic", "Knights", "Maritime", "Noir", "Cozy"], id: \.self) {
                            Text($0).tag($0)
                        }
                    }
                }
            }
            .navigationTitle("Filter Search")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Reset") {
                        filterStatus = "Any"
                        filterGenre = ""
                        filterTheme = ""
                        filterDate = "Any time"
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") { showFilterSheet = false }
                }
            }
        }
    }
}
