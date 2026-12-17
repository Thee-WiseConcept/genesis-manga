import GenesisCore
import SwiftUI
import UniformTypeIdentifiers

public struct BrowseView: View {
    @Environment(AppStore.self) private var store

    @State private var sourceFilterQuery = ""
    @State private var showFilterSheet = false
    @State private var showCBZImporter = false
    @State private var showRepoSheet = false
    @State private var showManageReposSheet = false
    @State private var showJSImporter = false
    @State private var showJSEditor = false
    @State private var repoNameInput = ""
    @State private var repoURLInput = ""
    @State private var editingSourceId: String?
    @State private var jsSourceName = ""
    @State private var jsSourceBaseUrl = ""
    @State private var jsSourceScript = JavaScriptSourceProvider.starterTemplateJS
    @State private var jsSourceNSFW = false
    @State private var categoryPickerManga: MangaRecord?

    public init() {}

    private var filteredSearchResults: [MangaRecord] {
        var f = store.browseFilters
        let allowNSFW = store.nsfwMode != .hide
        f.sanitizeForNSFW(allowed: allowNSFW)

        let base = store.visibleManga.filter { manga in
            if store.browseSelectedSourceName != "All Sources" && !manga.sourceName.localizedCaseInsensitiveContains(store.browseSelectedSourceName) {
                return false
            }
            if !store.browseSearchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                let q = store.browseSearchQuery.lowercased()
                let hit = manga.title.lowercased().contains(q)
                    || manga.author.lowercased().contains(q)
                    || manga.genresCSV.lowercased().contains(q)
                if !hit { return false }
            }
            return f.matches(manga: manga, allowNSFW: allowNSFW, enforceUnknownMetadata: true)
        }
        return base.sorted { a, b in
            if f.sortBy == .titleAsc {
                return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
            }
            if store.browseFeedSort == "latest" || f.sortBy == .latest || f.sortBy == .recentlyAdded {
                return a.dateAdded > b.dateAdded
            }
            return a.totalMinutesRead > b.totalMinutesRead
        }
    }

    public var body: some View {
        @Bindable var bindableStore = store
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
                            Button {
                                store.browseSelectedSourceName = "All Sources"
                                Haptics.selection()
                            } label: {
                                Label("All Sources (Global Search)", systemImage: store.browseSelectedSourceName == "All Sources" ? "checkmark" : "books.vertical")
                            }
                            ForEach(store.sources.filter(\.isInstalled)) { src in
                                Button {
                                    store.browseSelectedSourceName = src.name
                                    Haptics.selection()
                                } label: {
                                    Label(src.name, systemImage: store.browseSelectedSourceName == src.name ? "checkmark" : "globe")
                                }
                            }
                        } label: {
                            ZStack(alignment: .topTrailing) {
                                Image(systemName: "globe")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(store.browseSelectedSourceName == "All Sources" ? p.text : p.actionText)
                                    .frame(width: 36, height: 36)
                                    .background(p.surface2, in: Circle())
                                if store.browseSelectedSourceName != "All Sources" {
                                    Circle()
                                        .fill(Color.green)
                                        .frame(width: 9, height: 9)
                                        .offset(x: 1, y: -1)
                                }
                            }
                        }
                        .accessibilityLabel("Select Source")
                        .accessibilityIdentifier("browse-source-picker")
                    }
                }

                if store.browseSubTab == "search" {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(p.textMuted)
                        TextField("Search \(store.browseSelectedSourceName)...", text: $bindableStore.browseSearchQuery)
                            .foregroundStyle(p.text)
                            .font(.subheadline)
                            .submitLabel(.search)
                            .onSubmit {
                                triggerLiveFetchIfNeeded()
                            }
                            .accessibilityIdentifier("browse-search-input")
                        if !store.browseSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button {
                                triggerLiveFetchIfNeeded()
                            } label: {
                                Text("Go")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(p.onAction)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(p.action, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("browse-search-submit-btn")
                        }
                        if !store.browseSearchQuery.isEmpty {
                            Button {
                                store.browseSearchQuery = ""
                                triggerLiveFetchIfNeeded()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(p.textMuted)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    HStack {
                        HStack(spacing: 2) {
                            Button {
                                store.browseFeedSort = "popular"
                                if store.browseFilters.sortBy == .latest || store.browseFilters.sortBy == .recentlyAdded {
                                    store.browseFilters.sortBy = .popular
                                }
                                Haptics.selection()
                            } label: {
                                Text("Popular")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(store.browseFeedSort == "popular" ? p.text : p.textMuted)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 6)
                                    .background(store.browseFeedSort == "popular" ? p.surface3 : Color.clear, in: Capsule())
                            }
                            Button {
                                store.browseFeedSort = "latest"
                                store.browseFilters.sortBy = .latest
                                Haptics.selection()
                            } label: {
                                Text("Latest")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(store.browseFeedSort == "latest" ? p.text : p.textMuted)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 6)
                                    .background(store.browseFeedSort == "latest" ? p.surface3 : Color.clear, in: Capsule())
                            }
                        }
                        .padding(3)
                        .background(p.surface2, in: Capsule())

                        Spacer()

                        Button { showFilterSheet = true } label: {
                            let filterCount = store.browseFilters.activeFilterCount
                            Label(
                                filterCount > 0 ? "Filters · \(filterCount)" : "Filters",
                                systemImage: "line.3.horizontal.decrease.circle"
                            )
                            .font(.caption.weight(.bold))
                            .foregroundStyle(filterCount > 0 ? p.onAction : p.actionText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(filterCount > 0 ? p.action : p.actionSoft, in: Capsule())
                        }
                        .accessibilityIdentifier("search-filter-btn")
                    }

                    if !store.browseFilters.isDefault {
                        activeFilterChipsStrip(palette: p)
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
                        if let activeSrc = activeLiveSource {
                            liveSourceStatusBanner(activeSrc, palette: p)
                        }

                        if store.isLoadingLiveFeed && activeLiveSource != nil {
                            ProgressView("Fetching from \(store.browseSelectedSourceName)...")
                                .padding(.vertical, 32)
                        } else if let err = store.liveFeedError, activeLiveSource != nil {
                            VStack(spacing: 10) {
                                Text(err)
                                    .font(.caption)
                                    .foregroundStyle(p.textMuted)
                                    .multilineTextAlignment(.center)
                                HStack(spacing: 16) {
                                    Button("Retry") {
                                        triggerLiveFetchIfNeeded()
                                    }
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(p.actionText)

                                    if let activeSrc = activeLiveSource {
                                        Button("Open in WebView") {
                                            store.openSourceWebView(
                                                urlString: activeSrc.baseUrl,
                                                sourceName: activeSrc.name,
                                                isVerificationPrompt: true
                                            ) {
                                                triggerLiveFetchIfNeeded()
                                            }
                                        }
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(p.text)
                                        .accessibilityIdentifier("browse-open-webview-btn")
                                    }
                                }
                            }
                            .padding(.vertical, 24)
                        } else if activeLiveSource != nil {
                            let items = store.liveSearchResults
                            ForEach(items) { item in
                                searchResultRow(item, palette: p)
                            }

                            if let activeSrc = activeLiveSource, !store.liveSearchResults.isEmpty {
                                if store.isLoadingMoreLiveFeed {
                                    ProgressView("Loading more...")
                                        .padding(.vertical, 16)
                                } else if store.canLoadMoreBrowse {
                                    Button {
                                        let sortMode: SourceFeedSort = store.browseFeedSort == "latest" ? .latest : .popular
                                        let stFilter = store.browseFilterStatus == "Any" ? nil : store.browseFilterStatus
                                        let gFilter = store.browseFilterGenre.isEmpty ? nil : store.browseFilterGenre
                                        Task {
                                            await store.loadMoreLiveFeed(
                                                source: activeSrc,
                                                query: store.browseSearchQuery,
                                                sort: sortMode,
                                                status: stFilter,
                                                genre: gFilter
                                            )
                                        }
                                    } label: {
                                        Text("Load More")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(p.actionText)
                                            .padding(.horizontal, 18)
                                            .padding(.vertical, 9)
                                            .background(p.actionSoft, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.vertical, 10)
                                }
                            }
                        } else {
                            // All Sources Global Search Mode
                            if store.isSearchingAllSources {
                                HStack(spacing: 10) {
                                    ProgressView()
                                        .scaleEffect(0.85)
                                    Text(store.globalSearchStatusText)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(p.text)
                                    Spacer()
                                    Button("Cancel") {
                                        store.cancelGlobalSearch()
                                    }
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(p.actionText)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(p.surface2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .accessibilityIdentifier("browse-global-search-progress")
                            } else if !store.globalSearchLastQuery.isEmpty {
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(store.globalSearchStatusText)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(p.text)
                                        if !store.globalSearchFailedSources.isEmpty {
                                            Text("Skipped/blocked: \(store.globalSearchFailedSources.joined(separator: ", "))")
                                                .font(.caption2)
                                                .foregroundStyle(p.textMuted)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                    Button("Refresh") {
                                        triggerLiveFetchIfNeeded()
                                    }
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(p.actionText)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(p.surface2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .accessibilityIdentifier("browse-global-search-status")
                            } else {
                                let liveCount = store.sources.filter { $0.isInstalled && store.sourceEngine.canFetchLive(source: $0) }.count
                                HStack(spacing: 8) {
                                    Image(systemName: "magnifyingglass.circle.fill")
                                        .foregroundStyle(p.actionText)
                                    Text("Global Search · Press Search/Go to query \(liveCount) live sources, or pick a source above.")
                                        .font(.caption)
                                        .foregroundStyle(p.textMuted)
                                    Spacer()
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(p.surface2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }

                            if !store.globalSearchLastQuery.isEmpty {
                                if store.globalSearchResults.isEmpty && !store.isSearchingAllSources {
                                    VStack(spacing: 10) {
                                        Text("No matches found for \"\(store.globalSearchLastQuery)\"")
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(p.textMuted)
                                            .multilineTextAlignment(.center)
                                        Button("Retry Search") {
                                            triggerLiveFetchIfNeeded()
                                        }
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(p.actionText)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 28)
                                } else {
                                    ForEach(store.globalSearchResults) { item in
                                        searchResultRow(item, palette: p)
                                    }
                                }
                            } else {
                                ForEach(filteredSearchResults) { item in
                                    searchResultRow(item, palette: p)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 165)
                }
            }
        }
        .onChange(of: store.browseSelectedSourceName) { _, _ in
            triggerLiveFetchIfNeeded()
        }
        .onChange(of: store.browseFeedSort) { _, _ in
            if activeLiveSource != nil || !store.globalSearchLastQuery.isEmpty {
                triggerLiveFetchIfNeeded()
            }
        }
        .sheet(isPresented: $showFilterSheet) {
            SearchFilterSheet(activeSource: activeLiveSource) {
                triggerLiveFetchIfNeeded()
            }
        }
        .sheet(isPresented: $showRepoSheet) {
            NavigationStack {
                Form {
                    Section("Add Repo Catalog (.json) or Source (.js / URL)") {
                        TextField("Source Name (e.g. Comick Mirror)", text: $repoNameInput)
                            .accessibilityIdentifier("repo-name-input")
                        TextField("https://example.org/index.json", text: $repoURLInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("repo-url-input")
                        Button("Verify & Add Repo") {
                            let name = repoNameInput
                            let url = repoURLInput
                            repoNameInput = ""
                            repoURLInput = ""
                            showRepoSheet = false
                            Task {
                                await store.installRepoFromURL(url, fallbackName: name)
                            }
                        }
                        .accessibilityIdentifier("repo-save-btn")
                    }

                    Section("Build or Import Your Own Source (.js)") {
                        Button {
                            showJSImporter = true
                        } label: {
                            Label("Import .js Plugin File", systemImage: "doc.badge.gearshape")
                        }
                        .accessibilityIdentifier("repo-import-js-btn")

                        Button {
                            editingSourceId = nil
                            jsSourceName = ""
                            jsSourceBaseUrl = ""
                            jsSourceScript = JavaScriptSourceProvider.starterTemplateJS
                            jsSourceNSFW = false
                            showJSEditor = true
                        } label: {
                            Label("Write / Paste Custom JS Source", systemImage: "chevron.left.forwardslash.chevron.right")
                        }
                        .accessibilityIdentifier("repo-write-js-btn")
                    }

                    Section {
                        Text("Genesis supports any site via a lightweight JavaScript source plugin (.js), repo index (.json), MangaDex v5 API, or OPDS catalog.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .genesisThemedList(palette: p)
                .navigationTitle("Add Source Repo")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { showRepoSheet = false } }
                }
                .fileImporter(
                    isPresented: $showJSImporter,
                    allowedContentTypes: [.item, .data, .sourceCode, .plainText],
                    allowsMultipleSelection: false
                ) { result in
                    if case .success(let urls) = result, let url = urls.first {
                        store.importJSSourceFile(from: url)
                        showRepoSheet = false
                    }
                }
                .sheet(isPresented: $showJSEditor) {
                    customJSEditorSheet(palette: p)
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
                                if !src.scriptBody.isEmpty || src.runtime == "GenesisJS" {
                                    Button("Edit JS") {
                                        editingSourceId = src.id
                                        jsSourceName = src.name
                                        jsSourceBaseUrl = src.baseUrl
                                        jsSourceScript = src.scriptBody.isEmpty ? JavaScriptSourceProvider.starterTemplateJS : src.scriptBody
                                        jsSourceNSFW = src.isNSFW
                                        showManageReposSheet = false
                                        showJSEditor = true
                                    }
                                    .tint(.orange)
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
                .genesisThemedList(palette: p)
                .navigationTitle("Manage Sources")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showManageReposSheet = false }
                    }
                }
            }
        }
        .sheet(isPresented: $showJSEditor) {
            customJSEditorSheet(palette: p)
        }
        .sheet(item: $categoryPickerManga) { target in
            CategoryAssignSheet(manga: target, addingToLibrary: !target.inLibrary)
                .presentationDetents([.medium, .large])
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

            HStack(spacing: 10) {
                Text("REPO SOURCES")
                    .font(.caption2.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(p.textMuted)
                Spacer()
                Button {
                    Task { await store.checkForSourceUpdates() }
                } label: {
                    if store.isCheckingSourceUpdates {
                        ProgressView().scaleEffect(0.75)
                    } else {
                        Label("Updates", systemImage: "arrow.triangle.2.circlepath")
                            .font(.footnote.weight(.semibold))
                    }
                }
                .foregroundStyle(p.textMuted)
                .accessibilityIdentifier("sources-check-updates-btn")

                Button {
                    Task { await store.checkAllSourcesHealth() }
                } label: {
                    if store.isCheckingSourceHealth {
                        ProgressView().scaleEffect(0.75)
                    } else {
                        Label("Health", systemImage: "heart.text.square")
                            .font(.footnote.weight(.semibold))
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(p.textMuted)
                .accessibilityIdentifier("sources-check-health-btn")

                Button("Add") { showRepoSheet = true }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(p.actionText)
                    .accessibilityIdentifier("sources-add-btn")
                Button("Manage") {
                    showManageReposSheet = true
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(p.textMuted)
                .accessibilityIdentifier("sources-manage-btn")
            }
            .padding(.top, 4)

            if !store.availableSourceUpdates.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("\(store.availableSourceUpdates.count) Source Update(s) Available")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(p.text)
                        Spacer()
                        Button("Update All") {
                            store.updateAllSources()
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(p.actionText)
                    }
                    ForEach(store.availableSourceUpdates) { cand in
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(cand.sourceName)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(p.text)
                                Text("v\(cand.currentVersion) -> v\(cand.latestVersion) · \(cand.reason)")
                                    .font(.caption2)
                                    .foregroundStyle(p.textMuted)
                            }
                            Spacer()
                            Button("Update") {
                                store.updateSource(cand)
                            }
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(p.onAction)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(p.action, in: Capsule())
                        }
                    }
                }
                .padding(12)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(p.action.opacity(0.4), lineWidth: 1))
            }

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
                            store.openSourceWebView(urlString: mainSrc.baseUrl, sourceName: mainSrc.name)
                        } label: {
                            Image(systemName: "safari")
                                .frame(width: 34, height: 34)
                                .background(p.surface2, in: Circle())
                                .foregroundStyle(p.textMuted)
                        }
                        .accessibilityIdentifier("source-webview-btn-\(mainSrc.id)")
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
                        store.browseSelectedSourceName = mainSrc.name
                        store.browseSubTab = "search"
                    }

                    HStack(spacing: 6) {
                        badge("MAIN", bg: p.actionSoft, fg: p.actionText)
                        badge(mainSrc.language, bg: p.surface2, fg: p.textMuted)
                        badge(mainSrc.version, bg: p.surface2, fg: p.textMuted)
                        badge(mainSrc.runtime, bg: p.surface2, fg: p.textMuted)
                        if let report = store.sourceHealthReports[mainSrc.id] {
                            healthBadge(report)
                        } else if store.sourceEngine.canFetchLive(source: mainSrc) {
                            badge("LIVE", bg: Color.green.opacity(0.18), fg: .green)
                        }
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
                        if let report = store.sourceHealthReports[src.id] {
                            healthBadge(report)
                                .padding(.top, 2)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        store.browseSelectedSourceName = src.name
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
                        store.openSourceWebView(urlString: src.baseUrl, sourceName: src.name)
                    } label: {
                        Image(systemName: "safari")
                            .font(.caption)
                            .frame(width: 32, height: 32)
                            .background(p.surface2, in: Circle())
                            .foregroundStyle(p.textMuted)
                    }
                    .accessibilityIdentifier("source-webview-btn-\(src.id)")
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

    private func healthBadge(_ report: SourceHealthReport) -> some View {
        let color: Color
        switch report.state {
        case .healthy: color = .green
        case .needsWebView: color = .orange
        case .failing: color = .red
        case .untested: color = .gray
        }
        return badge(report.detail, bg: color.opacity(0.16), fg: color)
    }

    private func searchResultRow(_ item: MangaRecord, palette p: GenesisPalette) -> some View {
        HStack(spacing: 12) {
            CoverView(manga: item, blurred: store.isBlurred(item), cornerRadius: 9)
                .frame(width: 54, height: 80)

            VStack(alignment: .leading, spacing: 4) {
                ExpandableMangaTitle(
                    title: item.title,
                    font: .subheadline.weight(.semibold),
                    color: p.text,
                    accentColor: p.actionText,
                    collapsedLines: 1,
                    maxLength: 32,
                    blurred: store.isBlurred(item)
                )
                HStack(spacing: 6) {
                    Text("\(item.sourceName) · \(item.totalChapters) ch")
                        .font(.caption)
                        .foregroundStyle(p.textMuted)
                    if let progressStatus = store.readingStatus(for: item) {
                        ReadingStatusBadgeView(status: progressStatus, compact: true)
                    }
                }
                Text((item.genres + item.themes).joined(separator: " · "))
                    .font(.caption2)
                    .foregroundStyle(p.textSubtle)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
            .onTapGesture { store.openRemoteManga(item) }

            Spacer()

            Button {
                if !store.allManga.contains(where: { $0.id == item.id }) {
                    try? store.db.upsertManga(item)
                    store.loadAll()
                }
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
                if !store.allManga.contains(where: { $0.id == item.id }) {
                    try? store.db.upsertManga(item)
                    store.loadAll()
                }
                categoryPickerManga = store.allManga.first(where: { $0.id == item.id }) ?? item
            } label: {
                let isSaved = store.libraryManga.contains(where: { $0.id == item.id })
                Image(systemName: isSaved ? "checkmark" : "plus")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(isSaved ? Color.green : p.actionText)
                    .frame(width: 34, height: 34)
                    .background((isSaved ? Color.green.opacity(0.16) : Color.clear), in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(11)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
    }

    private func activeFilterChipsStrip(palette p: GenesisPalette) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(store.browseFilters.statuses).sorted(), id: \.self) { st in
                    removableFilterChip(label: st, isDanger: false, palette: p) {
                        store.browseFilters.statuses.remove(st)
                        triggerLiveFetchIfNeeded()
                    }
                }
                ForEach(Array(store.browseFilters.demographics).sorted(by: { $0.rawValue < $1.rawValue }), id: \.id) { demo in
                    removableFilterChip(label: demo.displayName, isDanger: false, palette: p) {
                        store.browseFilters.demographics.remove(demo)
                        triggerLiveFetchIfNeeded()
                    }
                }
                ForEach(Array(store.browseFilters.types), id: \.id) { tp in
                    removableFilterChip(label: tp.displayName, isDanger: false, palette: p) {
                        store.browseFilters.types.remove(tp)
                        triggerLiveFetchIfNeeded()
                    }
                }
                ForEach(Array(store.browseFilters.contentRatings).sorted(by: { $0.rawValue < $1.rawValue }), id: \.id) { rating in
                    removableFilterChip(label: rating.displayName, isDanger: rating.isNSFW, palette: p) {
                        store.browseFilters.contentRatings.remove(rating)
                        triggerLiveFetchIfNeeded()
                    }
                }
                ForEach(Array(store.browseFilters.includedTags).sorted(), id: \.self) { tag in
                    removableFilterChip(label: "+ \(tag)", isDanger: false, palette: p) {
                        store.browseFilters.includedTags.remove(tag)
                        triggerLiveFetchIfNeeded()
                    }
                }
                ForEach(Array(store.browseFilters.excludedTags).sorted(), id: \.self) { tag in
                    removableFilterChip(label: "− \(tag)", isDanger: true, palette: p) {
                        store.browseFilters.excludedTags.remove(tag)
                        triggerLiveFetchIfNeeded()
                    }
                }
                if !store.browseFilters.authorOrArtist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    removableFilterChip(label: "By: \(store.browseFilters.authorOrArtist)", isDanger: false, palette: p) {
                        store.browseFilters.authorOrArtist = ""
                        triggerLiveFetchIfNeeded()
                    }
                }
                if store.browseFilters.yearFrom != nil || store.browseFilters.yearTo != nil {
                    let fromStr = store.browseFilters.yearFrom.map(String.init) ?? "Any"
                    let toStr = store.browseFilters.yearTo.map(String.init) ?? "Any"
                    removableFilterChip(label: "\(fromStr)–\(toStr)", isDanger: false, palette: p) {
                        store.browseFilters.yearFrom = nil
                        store.browseFilters.yearTo = nil
                        triggerLiveFetchIfNeeded()
                    }
                }
                Button("Clear all") {
                    store.browseFilters.reset()
                    store.browseFilterStatus = "Any"
                    store.browseFilterGenre = ""
                    store.browseFilterTheme = ""
                    store.browseFilterDate = "Any time"
                    triggerLiveFetchIfNeeded()
                }
                .font(.caption2.weight(.bold))
                .foregroundStyle(p.actionText)
                .padding(.horizontal, 6)
            }
            .padding(.top, 2)
        }
    }

    private func removableFilterChip(label: String, isDanger: Bool, palette p: GenesisPalette, onRemove: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            onRemove()
        } label: {
            HStack(spacing: 4) {
                Text(label)
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(isDanger ? Color(hex: "#FF6473") : p.actionText)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(isDanger ? Color(hex: "#D93648").opacity(0.18) : p.actionSoft, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Live Source Helpers & Custom JS Editor

    private var activeLiveSource: SourceConfigRecord? {
        guard store.browseSelectedSourceName != "All Sources",
              let src = store.sources.first(where: { $0.name == store.browseSelectedSourceName && $0.isInstalled }),
              store.sourceEngine.canFetchLive(source: src)
        else { return nil }
        return src
    }

    private func triggerLiveFetchIfNeeded() {
        let sort: SourceFeedSort = store.browseFeedSort == "latest" ? .latest : .popular
        if let src = activeLiveSource {
            Task {
                await store.fetchLiveFeed(
                    source: src,
                    query: store.browseSearchQuery,
                    sort: sort,
                    status: store.browseFilterStatus,
                    genre: store.browseFilterGenre
                )
            }
        } else if store.browseSelectedSourceName == "All Sources" {
            store.searchAllLiveSources(
                query: store.browseSearchQuery,
                sort: sort,
                status: store.browseFilterStatus,
                genre: store.browseFilterGenre
            )
        }
    }

    private func liveSourceStatusBanner(_ src: SourceConfigRecord, palette p: GenesisPalette) -> some View {
        HStack(spacing: 8) {
            Circle().fill(Color.green).frame(width: 7, height: 7)
            Text("Live: \(src.name) (\(src.runtime))")
                .font(.caption.weight(.semibold))
                .foregroundStyle(p.text)
            Spacer()
            Button {
                triggerLiveFetchIfNeeded()
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(p.actionText)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(p.surface2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func customJSEditorSheet(palette p: GenesisPalette) -> some View {
        NavigationStack {
            Form {
                Section("Plugin Metadata (Optional if defined inside JS)") {
                    TextField("Source Name (e.g. My Site)", text: $jsSourceName)
                    TextField("https://example.org", text: $jsSourceBaseUrl)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Toggle("18+ / NSFW Source", isOn: $jsSourceNSFW)
                }

                Section("JavaScript Source Code") {
                    TextEditor(text: $jsSourceScript)
                        .font(.system(.caption, design: .monospaced))
                        .frame(minHeight: 280)
                }
            }
            .genesisThemedList(palette: p)
            .navigationTitle(editingSourceId == nil ? "Custom JS Source" : "Edit Source Script")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        editingSourceId = nil
                        showJSEditor = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editingSourceId == nil ? "Install" : "Save") {
                        if let existingId = editingSourceId {
                            store.updateCustomJSSource(
                                id: existingId,
                                name: jsSourceName,
                                baseUrl: jsSourceBaseUrl,
                                scriptBody: jsSourceScript,
                                isNSFW: jsSourceNSFW
                            )
                        } else {
                            store.createCustomJSSource(
                                name: jsSourceName,
                                baseUrl: jsSourceBaseUrl,
                                scriptBody: jsSourceScript,
                                isNSFW: jsSourceNSFW
                            )
                        }
                        editingSourceId = nil
                        jsSourceName = ""
                        jsSourceBaseUrl = ""
                        showJSEditor = false
                        showRepoSheet = false
                    }
                }
            }
        }
    }
}
