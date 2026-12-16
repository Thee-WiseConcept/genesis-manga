import GenesisCore
import SwiftUI

public struct CategoryAssignSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    public let manga: MangaRecord
    public var addingToLibrary: Bool = false

    @State private var selectedIds: Set<String> = []
    @State private var newCategoryName = ""

    public init(manga: MangaRecord, addingToLibrary: Bool = false) {
        self.manga = manga
        self.addingToLibrary = addingToLibrary
    }

    public var body: some View {
        let p = store.palette

        NavigationStack {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    TextField("New category name...", text: $newCategoryName)
                        .padding(10)
                        .background(p.surface2, in: RoundedRectangle(cornerRadius: 12))
                        .accessibilityIdentifier("assign-cat-input")
                    Button {
                        let clean = newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !clean.isEmpty else { return }
                        store.createCategory(name: clean)
                        if let created = store.categories.first(where: { $0.name.caseInsensitiveCompare(clean) == .orderedSame }) {
                            selectedIds.insert(created.id)
                        }
                        newCategoryName = ""
                    } label: {
                        Text("+ Add")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(p.onAction)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(p.action, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .accessibilityIdentifier("assign-cat-add-btn")
                }
                .padding(.horizontal)

                List {
                    Section("Assign \"\(manga.title)\" to Categories") {
                        ForEach(store.categories) { cat in
                            let isSelected = selectedIds.contains(cat.id)
                            Button {
                                if isSelected {
                                    selectedIds.remove(cat.id)
                                } else {
                                    selectedIds.insert(cat.id)
                                }
                            } label: {
                                HStack {
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(isSelected ? p.actionText : p.textMuted)
                                    Text(cat.name)
                                        .foregroundStyle(p.text)
                                    Spacer()
                                }
                            }
                            .accessibilityIdentifier("assign-cat-row-\(cat.name)")
                        }
                    }

                    if manga.inLibrary {
                        Section {
                            Button(role: .destructive) {
                                store.toggleInLibrary(manga)
                                dismiss()
                            } label: {
                                Label("Remove from Library", systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .genesisThemedList(palette: p)
            }
            .background(p.canvas.ignoresSafeArea())
            .tint(p.action)
            .preferredColorScheme(p.colorScheme)
            .navigationTitle(addingToLibrary && !manga.inLibrary ? "Add to Library" : "Library Categories")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(addingToLibrary && !manga.inLibrary ? "Add" : "Save") {
                        if !manga.inLibrary {
                            store.addToLibrary(manga, categoryIds: Array(selectedIds))
                        } else {
                            store.setCategories(for: manga.id, categoryIds: Array(selectedIds))
                        }
                        dismiss()
                    }
                    .accessibilityIdentifier("assign-cat-save-btn")
                }
            }
            .onAppear {
                var initial = Set(
                    store.categoryLinks
                        .filter { $0.mangaId == manga.id }
                        .map(\.categoryId)
                )
                if addingToLibrary && !manga.inLibrary && initial.isEmpty {
                    if let def = store.categories.first(where: \.isDefault) ?? store.categories.first {
                        initial.insert(def.id)
                    }
                }
                selectedIds = initial
            }
        }
    }
}
