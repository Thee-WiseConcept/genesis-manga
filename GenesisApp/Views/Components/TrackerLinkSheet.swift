import GenesisCore
import SwiftUI

public struct TrackerLinkSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    public let manga: MangaRecord

    @State private var selectedProvider: TrackerProvider = .anilist
    @State private var searchText: String
    @State private var results: [TrackerSearchResult] = []
    @State private var isSearching = false
    @State private var searchError: String?

    public init(manga: MangaRecord) {
        self.manga = manga
        self._searchText = State(initialValue: manga.title)
    }

    public var body: some View {
        let p = store.palette
        let links = store.trackerLinks(for: manga.id)

        NavigationStack {
            List {
                if !links.isEmpty {
                    Section("Linked Trackers") {
                        ForEach(links) { link in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(link.service.uppercased())
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(p.actionText)
                                    Text(link.remoteTitle)
                                        .font(.subheadline.weight(.semibold))
                                    Text("Last synced Ch. \(Int(link.lastSyncedChapter))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Sync Now") {
                                    Task {
                                        await store.syncTrackersIfLinked(mangaId: manga.id, chapterNumber: manga.currentChapterNumber)
                                        store.showToast("Synced to \(link.service.uppercased())")
                                    }
                                }
                                .font(.caption.weight(.semibold))

                                Button(role: .destructive) {
                                    if let prov = TrackerProvider(rawValue: link.service) {
                                        store.unlinkTracker(mangaId: manga.id, service: prov)
                                    }
                                } label: {
                                    Image(systemName: "trash")
                                }
                            }
                        }
                    }
                }

                Section("Find Entry to Link") {
                    Picker("Service", selection: $selectedProvider) {
                        ForEach(TrackerProvider.allCases) { prov in
                            Text(prov.displayName).tag(prov)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        TextField("Search manga title...", text: $searchText)
                            .submitLabel(.search)
                            .onSubmit {
                                Task { await runSearch() }
                            }
                        Button("Search") {
                            Task { await runSearch() }
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(p.actionText)
                    }

                    if isSearching {
                        ProgressView("Searching \(selectedProvider.displayName)...")
                    } else if let searchError {
                        Text(searchError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    } else {
                        ForEach(results) { item in
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                    let chLabel = item.chapters.map { "\($0) ch" } ?? "Ongoing"
                                    Text("\(item.status) · \(chLabel)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Link") {
                                    store.bindTracker(manga: manga, result: item)
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(p.onAction)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(p.action, in: Capsule())
                            }
                        }
                    }
                }
            }
            .genesisThemedList(palette: p)
            .navigationTitle("Tracker Link")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task(id: selectedProvider) {
                await runSearch()
            }
        }
    }

    private func runSearch() async {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        isSearching = true
        searchError = nil
        do {
            switch selectedProvider {
            case .anilist:
                results = try await store.trackerService.searchAniList(
                    query: q,
                    token: store.aniListToken.isEmpty ? nil : store.aniListToken
                )
            case .mal:
                results = try await store.trackerService.searchMAL(query: q, token: store.malToken)
            }
        } catch {
            results = []
            searchError = error.localizedDescription
        }
        isSearching = false
    }
}
