import GenesisCore
import SwiftUI

public struct SourceMigrationSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    public let sourceManga: MangaRecord

    @State private var candidates: [MangaRecord] = []
    @State private var isSearching = true
    @State private var removeOld = true

    public init(sourceManga: MangaRecord) {
        self.sourceManga = sourceManga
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

                Section("Matching Sources") {
                    if isSearching {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Searching installed sources for \"\(sourceManga.title)\"...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else if candidates.isEmpty {
                        Text("No matching titles found across your other installed sources.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(candidates) { cand in
                            HStack(spacing: 12) {
                                CoverView(manga: cand, blurred: store.isBlurred(cand), cornerRadius: 8)
                                    .frame(width: 44, height: 62)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(cand.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(p.text)
                                        .lineLimit(1)
                                    Text(cand.sourceName)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(p.actionText)
                                    Text(cand.status)
                                        .font(.caption2)
                                        .foregroundStyle(p.textMuted)
                                }
                                Spacer()
                                Button("Migrate") {
                                    _ = store.migrateManga(from: sourceManga, to: cand, removeOld: removeOld)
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
                }
            }
            .navigationTitle("Migrate Source")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .task {
                isSearching = true
                candidates = await store.searchMigrationCandidates(for: sourceManga)
                isSearching = false
            }
        }
    }
}
