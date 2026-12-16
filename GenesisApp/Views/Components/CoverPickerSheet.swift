import GenesisCore
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

public struct CoverPickerSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    public let manga: MangaRecord

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var customURLInput = ""
    @State private var availableCovers: [CoverArtOption] = []
    @State private var isLoadingCovers = true

    public init(manga: MangaRecord) {
        self.manga = manga
    }

    private var activeManga: MangaRecord {
        store.allManga.first(where: { $0.id == manga.id }) ?? manga
    }

    public var body: some View {
        let p = store.palette
        let current = activeManga

        NavigationStack {
            List {
                Section("Current Cover") {
                    HStack(spacing: 14) {
                        CoverView(manga: current, blurred: store.isBlurred(current), cornerRadius: 12)
                            .frame(width: 78, height: 116)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(current.title)
                                .font(.headline.weight(.bold))
                                .lineLimit(2)

                            Text(
                                current.customCoverPath != nil
                                    ? "Using custom cover art"
                                    : "Using default \(current.sourceName) cover"
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)

                            if current.customCoverPath != nil {
                                Button("Reset to Default", role: .destructive) {
                                    store.resetCustomCover(for: current)
                                }
                                .font(.caption.weight(.semibold))
                                .accessibilityIdentifier("cover-picker-reset-btn")
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Import or Paste Custom Art") {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label("Choose from Photos", systemImage: "photo.on.rectangle")
                    }
                    .accessibilityIdentifier("cover-picker-photos-btn")

                    Button {
                        showFileImporter = true
                    } label: {
                        Label("Import Image File", systemImage: "folder.badge.plus")
                    }
                    .accessibilityIdentifier("cover-picker-file-btn")

                    Button {
                        pasteFromClipboard(for: current)
                    } label: {
                        Label("Paste Image or URL from Clipboard", systemImage: "doc.on.clipboard")
                    }
                    .accessibilityIdentifier("cover-picker-paste-btn")

                    HStack(spacing: 8) {
                        TextField("https://example.org/cover.jpg", text: $customURLInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .accessibilityIdentifier("cover-picker-url-input")

                        Button("Apply") {
                            store.setCustomCoverURL(customURLInput, for: current)
                            customURLInput = ""
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(p.actionText)
                        .disabled(customURLInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("cover-picker-apply-url-btn")
                    }
                }

                Section {
                    if isLoadingCovers {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Searching \(current.sourceName) & AniList covers...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                    } else if availableCovers.isEmpty {
                        Text("No alternate volume covers found on \(current.sourceName). You can still import or paste any image above.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3),
                            spacing: 12
                        ) {
                            ForEach(availableCovers) { option in
                                let isSelected = current.effectiveCoverLocation == option.imageUrl
                                Button {
                                    store.setCustomCoverURL(option.imageUrl, for: current)
                                } label: {
                                    VStack(spacing: 5) {
                                        ZStack(alignment: .topTrailing) {
                                            RemoteCoverThumbnail(
                                                imageUrl: option.imageUrl,
                                                referer: option.referer,
                                                sourceId: current.sourceId
                                            )
                                            .frame(height: 132)
                                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .strokeBorder(
                                                        isSelected ? p.action : Color.white.opacity(0.12),
                                                        lineWidth: isSelected ? 2 : 1
                                                    )
                                            )

                                            if isSelected {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.subheadline)
                                                    .foregroundStyle(p.action)
                                                    .background(Color.black.opacity(0.75), in: Circle())
                                                    .padding(5)
                                            }
                                        }

                                        Text(option.label)
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(isSelected ? p.actionText : .primary)
                                            .lineLimit(1)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                } header: {
                    Text("Available Source & Volume Covers (\(availableCovers.count))")
                }
            }
            .genesisThemedList(palette: p)
            .navigationTitle("Cover Art")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                isLoadingCovers = true
                availableCovers = await store.fetchAvailableCovers(for: current)
                isLoadingCovers = false
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self) {
                        store.setCustomCoverImageData(data, for: current)
                    }
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.image],
                allowsMultipleSelection: false
            ) { result in
                guard case .success(let urls) = result, let url = urls.first else { return }
                let secured = url.startAccessingSecurityScopedResource()
                defer {
                    if secured { url.stopAccessingSecurityScopedResource() }
                }
                if let data = try? Data(contentsOf: url) {
                    store.setCustomCoverImageData(data, for: current)
                } else {
                    store.showToast("Could not read selected image file.")
                }
            }
        }
    }

    private func pasteFromClipboard(for current: MangaRecord) {
        if let image = UIPasteboard.general.image,
           let data = image.jpegData(compressionQuality: 0.9) ?? image.pngData() {
            store.setCustomCoverImageData(data, for: current)
            return
        }
        if let text = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
           text.lowercased().hasPrefix("http") {
            store.setCustomCoverURL(text, for: current)
            return
        }
        store.showToast("No image or image URL found on clipboard.")
    }
}

private struct RemoteCoverThumbnail: View {
    let imageUrl: String
    let referer: String
    let sourceId: String

    @State private var uiImage: UIImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.secondary.opacity(0.16))
            if let uiImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                ProgressView()
                    .scaleEffect(0.75)
            }
        }
        .clipped()
        .task(id: imageUrl) {
            uiImage = await CoverImageCache.shared.loadImage(
                urlString: imageUrl,
                referer: referer.isEmpty ? nil : referer,
                sourceId: sourceId
            )
        }
    }
}
