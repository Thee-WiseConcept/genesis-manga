import GenesisCore
import SwiftUI
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(AppStore.self) private var store

    @State private var activeSheet: SettingsSheet?
    @State private var showFileImporter = false
    @State private var mergeStrategy: MergeStrategy = .smartMerge
    @State private var resolutions: [String: ConflictChoice] = [:]

    private enum SettingsSheet: String, Identifiable {
        case appearance, reader, storage, sync, servers, tracking, privacy, backup, about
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
                    settingsRow(icon: "globe", title: "Sources", value: "\(installedCount) repos", palette: p) {
                        store.browseSubTab = "sources"
                        store.activeTab = .browse
                    }
                    Divider().overlay(p.cardRim)
                    settingsRow(icon: "internaldrive", title: "Storage", value: "\(store.allManga.count) titles", palette: p) {
                        activeSheet = .storage
                    }
                    Divider().overlay(p.cardRim)
                    settingsRow(icon: "icloud", title: "Sync", value: "Files & WebDAV", palette: p) {
                        activeSheet = .sync
                    }
                    Divider().overlay(p.cardRim)
                    settingsRow(icon: "server.rack", title: "Komga & Suwayomi", value: "Ready", palette: p) {
                        activeSheet = .servers
                    }
                    Divider().overlay(p.cardRim)
                    settingsRow(icon: "checklist", title: "Tracking", value: "AniList", palette: p) {
                        activeSheet = .tracking
                    }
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
                        Button("Restore Demo Library") { store.clearAllDataAndReseed(seedDemo: true) }
                        Button("Clear All Library Data", role: .destructive) { store.clearAllDataAndReseed(seedDemo: false) }
                    }

                case .storage:
                    Section("Local Database & Archives") {
                        LabeledContent("Catalog Entries", value: "\(store.allManga.count)")
                        LabeledContent("Library Entries", value: "\(store.libraryManga.count)")
                        LabeledContent("Recorded Sessions", value: "\(store.sessions.count)")
                    }

                case .sync:
                    Section("Sync Status") {
                        Text("Free Apple ID sideloading supports manual iCloud Drive / Files backup & restore. Automatic CloudKit sync activates when built with a paid Apple Developer Team.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                case .servers:
                    Section("Self-Hosted Bridges") {
                        Text("Suwayomi GraphQL & Komga/Kavita REST client adapters plug into Sources in Phase 1.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                case .tracking:
                    Section("Trackers") {
                        Text("AniList, MyAnimeList, Kitsu, and MangaUpdates OAuth bindings connect here in Phase 5.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                case .about:
                    Section("Genesis") {
                        LabeledContent("Version", value: "0.1.0 (Phase 0)")
                        LabeledContent("Minimum iOS", value: "iOS 18.0")
                        LabeledContent("Storage", value: "SQLite (GRDB 7)")
                    }
                }
            }
            .navigationTitle(sheet.rawValue.capitalized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { activeSheet = nil }
                }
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
