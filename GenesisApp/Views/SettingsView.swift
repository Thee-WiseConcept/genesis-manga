import GenesisCore
import SwiftUI
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(AppStore.self) private var store

    @State private var activeSheet: SettingsSheet?
    @State private var showFileImporter = false
    @State private var showSyncFolderImporter = false
    @State private var showClearConfirm = false
    @State private var showClearHistoryConfirm = false
    @State private var mergeStrategy: MergeStrategy = .smartMerge
    @State private var resolutions: [String: ConflictChoice] = [:]
    @State private var serverNameInput = ""
    @State private var serverURLInput = ""
    @State private var serverUsernameInput = ""
    @State private var serverSecretInput = ""
    @State private var serverRuntime = "OPDS"
    @State private var aniListTokenInput = ""
    @State private var malTokenInput = ""

    private enum SettingsSheet: String, Identifiable {
        case appearance, reader, library, storage, sync, servers, tracking, privacy, backup, about
        var id: String { rawValue }
    }

    public init() {}

    public var body: some View {
        let p = store.palette
        let installedCount = store.sources.filter(\.isInstalled).count

        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Settings")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(p.text)
                    .padding(.top, 10)

                // Clean Minimalist Grouped iOS Settings Card (IMG_1132.PNG)
                VStack(spacing: 0) {
                    settingsRow(icon: "paintpalette", title: "Appearance", value: store.theme.displayName, palette: p) {
                        activeSheet = .appearance
                    }
                    .accessibilityIdentifier("settings-appearance-row")
                    Divider().overlay(p.cardRim)
                    settingsRow(icon: "book", title: "Reader", value: store.readerMode.displayName, palette: p) {
                        activeSheet = .reader
                    }
                    .accessibilityIdentifier("settings-reader-row")
                    Divider().overlay(p.cardRim)
                    settingsRow(icon: "books.vertical", title: "Library", value: store.defaultLibraryCategory, palette: p) {
                        activeSheet = .library
                    }
                    .accessibilityIdentifier("settings-library-row")
                    Divider().overlay(p.cardRim)
                    settingsRow(icon: "globe", title: "Sources", value: "\(installedCount) repos", palette: p) {
                        store.browseSubTab = "sources"
                        store.activeTab = .browse
                    }
                    Divider().overlay(p.cardRim)
                    settingsRow(icon: "internaldrive", title: "Storage", value: "\(store.libraryManga.count) titles", palette: p) {
                        activeSheet = .storage
                    }
                    .accessibilityIdentifier("settings-storage-row")
                    Divider().overlay(p.cardRim)
                    settingsRow(icon: "icloud", title: "Sync", value: "Files & WebDAV", palette: p) {
                        activeSheet = .sync
                    }
                    .accessibilityIdentifier("settings-sync-row")
                    Divider().overlay(p.cardRim)
                    settingsRow(icon: "server.rack", title: "Komga & Suwayomi", value: "Ready", palette: p) {
                        activeSheet = .servers
                    }
                    .accessibilityIdentifier("settings-servers-row")
                    Divider().overlay(p.cardRim)
                    let trackerSummary = [
                        store.aniListUsername.isEmpty ? nil : "AniList",
                        store.malUsername.isEmpty ? nil : "MAL"
                    ].compactMap { $0 }.joined(separator: ", ")
                    settingsRow(icon: "checklist", title: "Tracking", value: trackerSummary.isEmpty ? "AniList / MAL" : trackerSummary, palette: p) {
                        activeSheet = .tracking
                    }
                    .accessibilityIdentifier("settings-tracking-row")
                    Divider().overlay(p.cardRim)
                    settingsRow(icon: "shield", title: "18+ & Privacy", value: store.nsfwMode.displayName, palette: p) {
                        activeSheet = .privacy
                    }
                }
                .background(p.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))

                // Standalone Backup & Import (.tmb / .eclipsebk) Card
                VStack(spacing: 0) {
                    settingsRow(icon: "square.and.arrow.down", title: "Backup & Import (.tmb / .eclipsebk)", value: "Ready", palette: p) {
                        activeSheet = .backup
                    }
                    .accessibilityIdentifier("settings-backup-row")
                }
                .background(p.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))

                // Standalone About Card
                VStack(spacing: 0) {
                    settingsRow(icon: "info.circle", title: "About Genesis", value: "0.1.0", palette: p) {
                        activeSheet = .about
                    }
                }
                .background(p.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 108)
        }
        .sheet(item: $activeSheet) { sheet in
            sheetContent(for: sheet, palette: p)
                .presentationDetents(sheet == .backup ? [.large] : [.medium, .large])
        }
        .onChange(of: store.pendingPreview?.fileName) { _, newVal in
            if newVal != nil {
                activeSheet = .backup
            }
        }
    }

    private func settingsRow(icon: String, title: String, value: String, palette p: GenesisPalette, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 13) {
                Image(systemName: icon)
                    .font(.body)
                    .foregroundStyle(p.textMuted)
                    .frame(width: 22)
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(p.text)
                Spacer()
                Text(value)
                    .font(.subheadline)
                    .foregroundStyle(p.textMuted)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(p.textSubtle)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func sheetContent(for sheet: SettingsSheet, palette p: GenesisPalette) -> some View {
        @Bindable var bindableStore = store

        NavigationStack {
            Form {
                switch sheet {
                case .appearance:
                    Section("Theme Palette") {
                        ForEach(GenesisThemeID.allCases) { theme in
                            Button {
                                store.theme = theme
                                Haptics.selection()
                            } label: {
                                HStack {
                                    Circle()
                                        .fill(theme.palette.action)
                                        .frame(width: 18, height: 18)
                                    VStack(alignment: .leading) {
                                        Text(theme.displayName).foregroundStyle(.primary)
                                        Text(theme.subtitle).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if store.theme == theme {
                                        Image(systemName: "checkmark").foregroundStyle(p.actionText)
                                    }
                                }
                            }
                        }
                    }

                case .reader:
                    Section("Scanlation Teams") {
                        Toggle("Auto-Select Best Team", isOn: $bindableStore.autoBestScanlation)
                    }
                    Section("Default Reader Mode") {
                        Picker("Reading Mode", selection: $bindableStore.readerMode) {
                            ForEach(ReadingMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                        Picker("Page Turn Style", selection: $bindableStore.readerTransitionStyle) {
                            ForEach(ReaderTransitionStyle.allCases) { style in
                                Text(style.displayName).tag(style)
                            }
                        }
                        .accessibilityIdentifier("settings-transition-picker")
                        Picker("Page Navigation", selection: $bindableStore.readerNavigationMode) {
                            ForEach(ReaderNavigationMode.allCases) { nav in
                                Text(nav.displayName).tag(nav)
                            }
                        }
                        .accessibilityIdentifier("settings-nav-picker")
                        Picker("Rotation", selection: $bindableStore.readerRotation) {
                            ForEach(ReaderRotation.allCases) { rot in
                                Text(rot.displayName).tag(rot)
                            }
                        }
                        Toggle("Haptic Feedback", isOn: $bindableStore.hapticsEnabled)
                        Toggle("Two-Page Spread (Landscape)", isOn: $bindableStore.doublePageInLandscape)
                        Toggle("Volume Button Page Turn", isOn: $bindableStore.volumeKeyNavigation)
                    }
                    Section("In-App Translation (Experimental)") {
                        Picker("Default Mode", selection: $bindableStore.readerTranslationMode) {
                            ForEach(MangaTranslationMode.allCases) { m in
                                Text(m.displayName).tag(m)
                            }
                        }
                        Picker("Manga Language", selection: $bindableStore.translationSourceLanguage) {
                            ForEach(MangaSourceLanguage.allCases) { lang in
                                Text(lang.displayName).tag(lang)
                            }
                        }
                        Picker("Engine", selection: $bindableStore.translationEngine) {
                            ForEach(MangaTranslationEngine.allCases) { eng in
                                Text(eng.displayName).tag(eng)
                            }
                        }
                        if store.translationEngine.usesRemoteConfiguration {
                            SecureField(
                                store.translationEngine.requiresAPIKey ? "API Key" : "API Key (Optional for Local PC)",
                                text: $bindableStore.translationAPIKey
                            )
                            if store.translationEngine == .openAICompatible {
                                TextField("Endpoint (e.g. http://192.168.1.50:11434/v1)", text: $bindableStore.translationAPIEndpoint)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                            }
                            TextField(
                                store.translationEngine == .claudeAPI
                                    ? "Model (e.g. claude-haiku-4-5)"
                                    : (store.translationEngine == .geminiAPI ? "Model (e.g. gemini-2.5-flash)" : "Model (e.g. qwen2.5:14b or gpt-4o-mini)"),
                                text: $bindableStore.translationAPIModel
                            )
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        }
                        Text(
                            store.translationEngine == .openAICompatible
                                ? "Uses iOS Vision OCR + OpenAI or local PC server (Ollama :11434/v1, LM Studio :1234/v1)."
                                : "Uses iOS Vision OCR to locate bubbles and either Apple's free on-device Translation or your own AI key."
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                case .library:
                    Section("Default Category on Open") {
                        Picker("Default Category", selection: $bindableStore.defaultLibraryCategory) {
                            Text("All").tag("All")
                            ForEach(store.categories) { cat in
                                Text(cat.name).tag(cat.name)
                            }
                        }
                        .accessibilityIdentifier("settings-default-category-picker")
                    }
                    Section("Library Updates & Background Refresh") {
                        Toggle("Auto-Check Updates on Launch", isOn: $bindableStore.autoCheckLibraryUpdates)
                        Toggle("Background Library Refresh", isOn: $bindableStore.backgroundRefreshEnabled)
                            .accessibilityIdentifier("settings-bg-refresh-toggle")
                        Toggle(
                            "New Chapter Notifications",
                            isOn: Binding(
                                get: { store.newChapterNotificationsEnabled },
                                set: { enabled in
                                    Task { await store.setNotificationsEnabled(enabled) }
                                }
                            )
                        )
                        .accessibilityIdentifier("settings-notifications-toggle")
                        Button {
                            Task { await store.checkLibraryUpdates() }
                        } label: {
                            HStack {
                                Label("Check Library Updates Now", systemImage: "arrow.clockwise")
                                Spacer()
                                if store.isUpdatingLibrary {
                                    ProgressView()
                                }
                            }
                        }
                        .disabled(store.isUpdatingLibrary)
                    }

                case .privacy:
                    Section("18+ Content Filter") {
                        Picker("NSFW Visibility", selection: $bindableStore.nsfwMode) {
                            ForEach(NSFWMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    Section("Session Privacy") {
                        Toggle("Incognito Reading", isOn: $bindableStore.incognito)
                    }

                case .backup:
                    Section("Import Tachimanga (.tmb) or Eclipse (.eclipsebk)") {
                        Button {
                            showFileImporter = true
                        } label: {
                            Label("Choose .tmb or .eclipsebk File", systemImage: "doc.badge.plus")
                        }
                        .accessibilityIdentifier("backup-choose-file-btn")
                        .disabled(store.isImportingBackup)

                        if store.isImportingBackup {
                            HStack(spacing: 12) {
                                ProgressView()
                                Text("Reading backup archive...")
                                    .font(.footnote)
                                    .foregroundStyle(p.textMuted)
                            }
                        }

                        if let err = store.importErrorMessage {
                            Text(err)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }
                    }

                    if let preview = store.pendingPreview {
                        Section("Dry-Run Preview: \(preview.fileName)") {
                            LabeledContent("Format", value: preview.format.rawValue.capitalized)
                            LabeledContent("New Titles", value: "\(preview.newTitleCount)")
                            LabeledContent("Matched & Merged", value: "\(preview.mergedTitleCount)")
                            LabeledContent("Reading Sessions", value: "\(preview.sessionCount)")

                            Picker("Conflict Strategy", selection: $mergeStrategy) {
                                ForEach(MergeStrategy.allCases) { strat in
                                    Text(strat.displayName).tag(strat)
                                }
                            }
                            .pickerStyle(.segmented)

                            ForEach(preview.conflicts) { conflict in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(conflict.mangaTitle).font(.subheadline.weight(.semibold))
                                    Picker("Resolution", selection: Binding(
                                        get: { resolutions[conflict.id] ?? conflict.resolution },
                                        set: { resolutions[conflict.id] = $0 }
                                    )) {
                                        Text("Keep Local (Ch. \(conflict.localChapter) · p.\(conflict.localPage))").tag(ConflictChoice.keepLocal)
                                        Text("Use Backup (Ch. \(conflict.backupChapter) · p.\(conflict.backupPage))").tag(ConflictChoice.useBackup)
                                    }
                                    .pickerStyle(.segmented)
                                }
                            }

                            Button("Apply Import") {
                                store.applyPendingImport(strategy: mergeStrategy, resolutions: resolutions)
                                activeSheet = nil
                            }
                            .font(.headline)
                            .foregroundStyle(p.actionText)
                        }
                    }

                    Section("Database Tools") {
                        Button("Clear All Library Data", role: .destructive) {
                            showClearConfirm = true
                        }
                        .accessibilityIdentifier("clear-library-btn")
                        Button("Clear Reading History", role: .destructive) {
                            showClearHistoryConfirm = true
                        }
                        .accessibilityIdentifier("clear-history-btn")
                        Button("Restore Demo Library") {
                            store.clearAllDataAndReseed(seedDemo: true)
                            activeSheet = nil
                        }
                        .accessibilityIdentifier("restore-demo-btn")
                    }

                case .storage:
                    if !store.queuedDownloadLabels.isEmpty || !store.downloadingChapterProgress.isEmpty {
                        Section("Download Queue (\(max(store.queuedDownloadLabels.count, store.downloadingChapterProgress.count)))") {
                            ForEach(Array(store.queuedDownloadLabels.keys.sorted()), id: \.self) { chId in
                                HStack {
                                    Text(store.queuedDownloadLabels[chId] ?? chId)
                                        .font(.caption.weight(.medium))
                                        .lineLimit(1)
                                    Spacer()
                                    if let prog = store.downloadingChapterProgress[chId] {
                                        ProgressView(value: prog)
                                            .frame(width: 60)
                                    } else {
                                        Text(store.isDownloadsPaused ? "Paused" : "Queued")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            HStack {
                                Button(store.isDownloadsPaused ? "Resume Queue" : "Pause Queue") {
                                    store.pauseOrResumeDownloads()
                                }
                                Spacer()
                                Button("Cancel All", role: .destructive) {
                                    store.cancelAllDownloads()
                                }
                            }
                        }
                    }

                    Section("Offline Chapters & Storage") {
                        let totalBytes = store.totalOfflineStorageBytes()
                        LabeledContent("Offline Downloads", value: OfflineDownloadManager.formatBytes(totalBytes))
                            .accessibilityIdentifier("settings-offline-storage-row")
                        let coverBytes = store.totalCoverCacheBytes()
                        LabeledContent("Cover Image Cache", value: OfflineDownloadManager.formatBytes(coverBytes))
                            .accessibilityIdentifier("settings-cover-cache-row")
                        Button("Clear Cover Cache") {
                            store.clearCoverCache()
                        }
                        Toggle("Auto-Delete Read Chapters", isOn: $bindableStore.autoDeleteReadDownloads)
                            .accessibilityIdentifier("settings-autodelete-toggle")
                    }

                    let breakdown = store.offlineMangaStorageBreakdown()
                    if !breakdown.isEmpty {
                        Section("Downloaded by Title") {
                            ForEach(breakdown, id: \.manga.id) { item in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.manga.title)
                                            .font(.subheadline.weight(.semibold))
                                            .lineLimit(1)
                                        Text("\(item.downloadedChapters) chapter(s) · \(OfflineDownloadManager.formatBytes(item.bytes))")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.removeAllDownloads(for: item.manga)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                }
                            }
                        }
                    }

                    Section("Local Database & Archives") {
                        LabeledContent("Library Entries", value: "\(store.libraryManga.count)")
                        LabeledContent("Catalog Cache", value: "\(store.allManga.count)")
                        LabeledContent("Recorded Sessions", value: "\(store.sessions.count)")
                        LabeledContent("Installed Sources", value: "\(store.sources.filter(\.isInstalled).count)")
                    }
                    Section("Data Management") {
                        Button("Clear All Library Data", role: .destructive) {
                            showClearConfirm = true
                        }
                        .accessibilityIdentifier("clear-library-btn")
                        Button("Clear Reading History", role: .destructive) {
                            showClearHistoryConfirm = true
                        }
                        .accessibilityIdentifier("clear-history-btn")
                        Button("Restore Demo Library") {
                            store.clearAllDataAndReseed(seedDemo: true)
                            activeSheet = nil
                        }
                        .accessibilityIdentifier("restore-demo-btn")
                    }

                case .sync:
                    Section("Two-Way WebDAV Cloud Sync") {
                        TextField("https://cloud.example.com/remote.php/dav/files/user/genesis", text: $bindableStore.webDAVURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .accessibilityIdentifier("sync-webdav-url-input")
                        TextField("Username (optional)", text: $bindableStore.webDAVUsername)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("Password / App Password", text: $bindableStore.webDAVPassword)
                        Toggle("Auto-Sync on App Launch", isOn: $bindableStore.cloudAutoSyncOnLaunch)
                        Button {
                            Task { await store.syncWebDAVNow() }
                        } label: {
                            HStack {
                                Label("Sync WebDAV Now", systemImage: "icloud.and.arrow.up.and.arrow.down")
                                Spacer()
                                if store.isSyncingCloud {
                                    ProgressView()
                                }
                            }
                        }
                        .disabled(store.isSyncingCloud)
                        .accessibilityIdentifier("sync-webdav-now-btn")
                        if !store.lastCloudSyncLabel.isEmpty {
                            Text("Last sync: \(store.lastCloudSyncLabel)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Section("iCloud Drive / Files Folder Sync") {
                        Button {
                            showSyncFolderImporter = true
                        } label: {
                            Label("Choose Sync Folder (iCloud / Files)", systemImage: "folder.badge.gearshape")
                        }
                        .fileImporter(
                            isPresented: $showSyncFolderImporter,
                            allowedContentTypes: [.folder],
                            allowsMultipleSelection: false
                        ) { result in
                            if case .success(let urls) = result, let folder = urls.first {
                                store.saveSyncFolderURL(folder)
                            }
                        }
                        Button {
                            store.syncFolderOrICloudNow()
                        } label: {
                            Label("Sync Folder / iCloud Now", systemImage: "arrow.triangle.2.circlepath.circle")
                        }
                    }

                    Section("Export & Files Backup") {
                        ShareLink(
                            item: store.exportLibraryJSON(),
                            subject: Text("Genesis Library Backup"),
                            preview: SharePreview("Genesis_Backup.json")
                        ) {
                            Label("Export Library Snapshot (.json)", systemImage: "square.and.arrow.up")
                        }
                        Button {
                            activeSheet = .backup
                        } label: {
                            Label("Open Backup & Import (.tmb / .eclipsebk)", systemImage: "square.and.arrow.down")
                        }
                    }

                case .servers:
                    Section("Connect Self-Hosted Server") {
                        TextField("Server Name (e.g. Home Komga)", text: $serverNameInput)
                        TextField("https://komga.local (or OPDS catalog URL)", text: $serverURLInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                        TextField("Username (optional for Basic Auth)", text: $serverUsernameInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("Password or Komga X-API-Key", text: $serverSecretInput)
                        Picker("Protocol", selection: $serverRuntime) {
                            Text("OPDS").tag("OPDS")
                            Text("Komga API").tag("KOMGA API")
                            Text("Suwayomi").tag("SUWAYOMI")
                        }
                        .pickerStyle(.segmented)
                        Button("Connect Server") {
                            let url = serverURLInput.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !url.isEmpty else {
                                store.showToast("Enter your server URL first.")
                                return
                            }
                            let cleanName = serverNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
                            do {
                                let added = try store.db.addSource(
                                    name: cleanName.isEmpty ? "Home Server" : cleanName,
                                    repoURL: url,
                                    runtime: serverRuntime,
                                    authUsername: serverUsernameInput,
                                    authSecret: serverSecretInput
                                )
                                store.loadAll()
                                Haptics.success()
                                store.showToast("Connected \"\(added.name)\"")
                                serverNameInput = ""
                                serverURLInput = ""
                                serverUsernameInput = ""
                                serverSecretInput = ""
                                activeSheet = nil
                                store.browseSubTab = "sources"
                                store.activeTab = .browse
                            } catch {
                                store.showToast("Could not save server.")
                            }
                        }
                    }

                case .tracking:
                    Section("Progress Sync") {
                        Toggle("Auto-Sync Chapter Progress", isOn: $bindableStore.trackerAutoSync)
                    }

                    Section("AniList") {
                        if !store.aniListUsername.isEmpty {
                            LabeledContent("Connected As", value: store.aniListUsername)
                            Button("Disconnect AniList", role: .destructive) {
                                store.disconnectAniList()
                            }
                        } else {
                            TextField("AniList App Client ID (Redirect: genesis://oauth/anilist)", text: $bindableStore.aniListClientId)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            Button {
                                Task { await store.signInAniListOAuth() }
                            } label: {
                                Label("Sign in with AniList (OAuth)", systemImage: "person.badge.key.fill")
                            }
                            .accessibilityIdentifier("tracker-oauth-anilist-btn")

                            SecureField("Or Paste AniList Personal Token", text: $aniListTokenInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            Button("Connect AniList") {
                                Task {
                                    await store.connectAniList(token: aniListTokenInput)
                                    if !store.aniListUsername.isEmpty { aniListTokenInput = "" }
                                }
                            }
                            .accessibilityIdentifier("tracker-connect-anilist-btn")
                            Button {
                                activeSheet = nil
                                store.openSourceWebView(urlString: "https://anilist.co/settings/developer", sourceName: "AniList")
                            } label: {
                                Label("Open AniList Developer Console", systemImage: "safari")
                            }
                        }
                    }

                    Section("MyAnimeList") {
                        if !store.malUsername.isEmpty {
                            LabeledContent("Connected As", value: store.malUsername)
                            if !store.malRefreshToken.isEmpty {
                                Button("Refresh MAL Session Token") {
                                    Task { await store.refreshMALTokenIfNeeded(force: true) }
                                }
                            }
                            Button("Disconnect MyAnimeList", role: .destructive) {
                                store.disconnectMAL()
                            }
                        } else {
                            TextField("MAL App Client ID (Redirect: genesis://oauth/mal)", text: $bindableStore.malClientId)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            Button {
                                Task { await store.signInMALOAuth() }
                            } label: {
                                Label("Sign in with MyAnimeList (OAuth)", systemImage: "person.badge.key.fill")
                            }
                            .accessibilityIdentifier("tracker-oauth-mal-btn")

                            SecureField("Or Paste MAL OAuth Bearer Token", text: $malTokenInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            Button("Connect MyAnimeList") {
                                Task {
                                    await store.connectMAL(token: malTokenInput)
                                    if !store.malUsername.isEmpty { malTokenInput = "" }
                                }
                            }
                            Button {
                                activeSheet = nil
                                store.openSourceWebView(urlString: "https://myanimelist.net/apiconfig", sourceName: "MyAnimeList")
                            } label: {
                                Label("Open MyAnimeList API Config", systemImage: "safari")
                            }
                        }
                    }

                case .about:
                    Section("Genesis") {
                        LabeledContent("Version", value: "0.2.0")
                        LabeledContent("Minimum iOS", value: "iOS 18.0")
                        LabeledContent("Storage", value: "SQLite (GRDB 7)")
                        LabeledContent("Active Sources", value: "\(store.sources.filter(\.isInstalled).count)")
                    }
                }
            }
            .genesisThemedList(palette: p)
            .navigationTitle(sheet.rawValue.capitalized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(p.canvas, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { activeSheet = nil }
                }
            }
            .confirmationDialog(
                "Clear All Library Data?",
                isPresented: $showClearConfirm,
                titleVisibility: .visible
            ) {
                Button("Clear Library", role: .destructive) {
                    store.clearAllDataAndReseed(seedDemo: false)
                    activeSheet = nil
                }
                .accessibilityIdentifier("confirm-clear-library-btn")
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes all saved titles, chapters, categories, and reading history while keeping your installed sources.")
            }
            .confirmationDialog(
                "Clear Reading History?",
                isPresented: $showClearHistoryConfirm,
                titleVisibility: .visible
            ) {
                Button("Clear History", role: .destructive) {
                    store.clearReadingHistory()
                    activeSheet = nil
                }
                .accessibilityIdentifier("confirm-clear-history-btn")
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes your reading streak, session logs, and total reading time. Your saved library, categories, and chapter progress will be kept.")
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [
                    .item,
                    .data,
                    .zip,
                    UTType(filenameExtension: "tmb") ?? .item,
                    UTType(filenameExtension: "eclipsebk") ?? .item
                ],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        store.stageBackupImport(from: url)
                    }
                case .failure(let error):
                    store.importErrorMessage = error.localizedDescription
                    store.showToast("Could not open file: \(error.localizedDescription)")
                }
            }
        }
    }
}
