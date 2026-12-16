import GenesisCore
import SwiftUI

public struct SourceMigrationSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    public let sourceManga: MangaRecord

    @State private var searchQuery: String
    @State private var useAlternateTitles = true
    @State private var selectedTargetSourceId: String? = nil
    @State private var candidates: [MigrationCandidate] = []
    @State private var alternateTitles: [String] = []
    @State private var isSearching = true
    @State private var removeOld = true

    public init(sourceManga: MangaRecord) {
        self.sourceManga = sourceManga
        self._searchQuery = State(initialValue: sourceManga.title)
    }

    private var eligibleSources: [SourceConfigRecord] {
        store.sources.filter {
            $0.isInstalled && $0.id != sourceManga.sourceId && store.sourceEngine.canFetchLive(source: $0)
        }
    }

    public var body: some View {
        let p = store.palette

        NavigationStack {
            List {
                Section("Migrating From") {
                    HStack(spacing: 12) {
                        CoverView(manga: sourceManga, blurred: store.isBlurred(sourceManga), cornerRadius: 8)
                            .frame(width: 44, height: 62)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(sourceManga.title)
                                .font(.headline)
                                .foregroundStyle(p.text)
                            Text("\(sourceManga.sourceName) · Ch. \(Int(sourceManga.currentChapterNumber)) (\(sourceManga.readChapters) read)")
                                .font(.caption)
                                .foregroundStyle(p.textMuted)
                        }
                    }
                    Toggle("Remove old source entry from Library", isOn: $removeOld)
                }

                Section("Search Options") {
                    HStack(spacing: 8) {
                        TextField("Search title across sources...", text: $searchQuery)
                            .submitLabel(.search)
                            .onSubmit {
                                Task { await runSearch() }
                            }
                            .accessibilityIdentifier("migration-search-input")

                        Button("Search") {
                            Task { await runSearch() }
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(p.actionText)
                        .accessibilityIdentifier("migration-search-btn")
                    }

                    Toggle("Use Alternate Titles (EN / Romaji)", isOn: $useAlternateTitles)
                        .onChange(of: useAlternateTitles) { _, _ in
                            Task { await runSearch() }
                        }

                    if !alternateTitles.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Alternate titles checked:")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(alternateTitles, id: \.self) { alt in
                                        Button {
                                            searchQuery = alt
                                            Task { await runSearch() }
                                        } label: {
                                            Text(alt)
                                                .font(.caption2.weight(.medium))
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 4)
                                                .background(p.surface2, in: Capsule())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }

                    if !eligibleSources.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                sourceChip(title: "All Sources", selected: selectedTargetSourceId == nil, palette: p) {
                                    selectedTargetSourceId = nil
                                    Task { await runSearch() }
                                }
                                ForEach(eligibleSources) { src in
                                    sourceChip(title: src.name, selected: selectedTargetSourceId == src.id, palette: p) {
                                        selectedTargetSourceId = src.id
                                        Task { await runSearch() }
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section("Matching Sources (\(candidates.count))") {
                    if isSearching {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Searching \(selectedTargetSourceId == nil ? "all installed sources" : "selected source") for \"\(searchQuery)\"...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else if candidates.isEmpty {
                        Text("No matching titles found. Try editing the search title or selecting a different source.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(candidates) { cand in
                            candidateRow(cand, palette: p)
                        }
                    }
                }
            }
            .genesisThemedList(palette: p)
            .navigationTitle("Migrate Source")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .task {
                await runSearch()
            }
        }
    }

    private func runSearch() async {
        isSearching = true
        let result = await store.searchMigrationCandidates(
            for: sourceManga,
            customQuery: searchQuery,
            useAlternateTitles: useAlternateTitles,
            targetSourceId: selectedTargetSourceId
        )
        candidates = result.candidates
        alternateTitles = result.alternateTitlesUsed
        isSearching = false
    }

    private func sourceChip(title: String, selected: Bool, palette p: GenesisPalette, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(selected ? p.onAction : p.text)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(selected ? p.action : p.surface2, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func candidateRow(_ cand: MigrationCandidate, palette p: GenesisPalette) -> some View {
        let pct = Int(round(cand.matchScore * 100))
        let matchColor: Color = cand.matchScore >= 0.85 ? .green : (cand.matchScore >= 0.5 ? .orange : .secondary)

        return HStack(spacing: 12) {
            CoverView(manga: cand.manga, blurred: store.isBlurred(cand.manga), cornerRadius: 8)
                .frame(width: 44, height: 64)

            VStack(alignment: .leading, spacing: 3) {
                Text(cand.manga.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(p.text)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(cand.manga.sourceName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(p.actionText)

                    if pct > 0 {
                        Text("\(pct)% match")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(matchColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(matchColor.opacity(0.15), in: Capsule())
                    }
                }

                if let count = cand.chapterCount {
                    let latestStr = cand.latestChapterNumber.map { ch -> String in
                        ch.rounded() == ch ? "Ch. \(Int(ch))" : String(format: "Ch. %.1f", ch)
                    } ?? "Unknown"
                    Text("\(count) chapters · Latest \(latestStr)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(p.textMuted)
                } else {
                    Text(cand.manga.status)
                        .font(.caption2)
                        .foregroundStyle(p.textMuted)
                }

                if !cand.matchedQuery.isEmpty,
                   cand.matchedQuery.caseInsensitiveCompare(searchQuery) != .orderedSame {
                    Text("Matched via: \(cand.matchedQuery)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Button("Migrate") {
                _ = store.migrateManga(from: sourceManga, to: cand.manga, removeOld: removeOld)
                dismiss()
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(p.onAction)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(p.action, in: Capsule())
        }
    }
}
