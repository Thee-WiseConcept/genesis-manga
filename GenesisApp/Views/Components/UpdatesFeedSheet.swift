import GenesisCore
import SwiftUI

public struct UpdatesFeedSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    public init() {}

    public var body: some View {
        let p = store.palette
        let drops = store.recentChapterDrops

        NavigationStack {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.isUpdatingLibrary ? "Checking Sources..." : (store.libraryUpdateStatusText.isEmpty ? "Refresh unread drops from your sources" : store.libraryUpdateStatusText))
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            Task { await store.checkLibraryUpdates() }
                        } label: {
                            if store.isUpdatingLibrary {
                                ProgressView()
                            } else {
                                Label("Check Updates", systemImage: "arrow.clockwise")
                                    .font(.caption.weight(.bold))
                            }
                        }
                        .disabled(store.isUpdatingLibrary)
                        .accessibilityIdentifier("updates-check-now-btn")
                    }
                }

                if drops.isEmpty {
                    Section {
                        VStack(spacing: 12) {
                            AnimatedASCIIArtView(
                                scene: .sleepingCat,
                                fontSize: 11.5,
                                color: p.textMuted,
                                accentColor: p.actionText,
                                showGlow: false
                            )
                            Text("No Unread Drops")
                                .font(.headline)
                                .foregroundStyle(p.text)
                            Text("All synced chapters in your Library are up to date.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    }
                } else {
                    Section("New & Unread Chapters (\(drops.count))") {
                        ForEach(drops) { drop in
                            Button {
                                dismiss()
                                store.openReader(for: drop.manga, chapterNumber: drop.chapter.chapterNumber)
                            } label: {
                                HStack(spacing: 12) {
                                    CoverView(manga: drop.manga, blurred: store.isBlurred(drop.manga), cornerRadius: 8)
                                        .frame(width: 42, height: 58)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(drop.manga.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(p.text)
                                            .lineLimit(1)
                                        Text(drop.chapter.name)
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(p.actionText)
                                            .lineLimit(1)
                                        Text("\(drop.manga.sourceName) · \(drop.chapter.uploadedAt.formatted(date: .abbreviated, time: .omitted))")
                                            .font(.caption2)
                                            .foregroundStyle(p.textMuted)
                                    }
                                    Spacer()
                                    Image(systemName: "play.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(p.actionText)
                                }
                            }
                        }
                    }
                }
            }
            .genesisThemedList(palette: p)
            .navigationTitle("Chapter Updates")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
