import GenesisCore
import SwiftUI

public struct LibraryView: View {
    @Environment(AppStore.self) private var store

    @State private var selectedCategoryName: String = "All"
    @State private var viewMode: String = "cards" // "cards" | "grid"
    @State private var searchOpen = false
    @State private var searchQuery = ""
    @State private var sortOption: String = "lastRead" // lastRead | hours | unread | title
    @State private var sortAscending = false
    @State private var showCategoriesSheet = false
    @State private var showSortSheet = false
    @State private var assignManga: MangaRecord?
    @State private var newCategoryName = ""
    @State private var didApplyDefaultCategory = false

    public init() {}

    private var filteredManga: [MangaRecord] {
        var list = store.libraryManga.filter { manga in
            if selectedCategoryName != "All" {
                let names = store.categories(for: manga.id)
                if !names.contains(selectedCategoryName) { return false }
            }
            if !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                let q = searchQuery.lowercased()
                return manga.title.lowercased().contains(q)
                    || manga.author.lowercased().contains(q)
                    || manga.sourceName.lowercased().contains(q)
            }
            return true
        }

        list.sort { a, b in
            let asc: Bool
            switch sortOption {
            case "hours": asc = a.totalMinutesRead > b.totalMinutesRead
            case "unread": asc = a.unreadCount > b.unreadCount
            case "title": asc = a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
            default: asc = (a.lastReadAt ?? .distantPast) > (b.lastReadAt ?? .distantPast)
            }
            return sortAscending ? !asc : asc
        }
        return list
    }

    public var body: some View {
        let p = store.palette

        VStack(spacing: 0) {
            header(palette: p)

            ScrollView(.vertical, showsIndicators: false) {
                if filteredManga.isEmpty {
                    VStack(spacing: 12) {
                        AnimatedASCIIArtView(
                            scene: .openBook,
                            fontSize: 11.5,
                            color: p.textMuted,
                            accentColor: p.actionText,
                            showGlow: false
                        )
                        Text("No series in \"\(selectedCategoryName)\"")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(p.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 56)
                } else if viewMode == "grid" {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 14) {
                        ForEach(filteredManga) { item in
                            Button {
                                store.detailManga = item
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    ZStack(alignment: .topTrailing) {
                                        CoverView(manga: item, blurred: store.isBlurred(item))
                                            .aspectRatio(2 / 3, contentMode: .fit)
                                        if item.unreadCount > 0 {
                                            Text("+\(item.unreadCount)")
                                                .font(.caption2.weight(.bold).monospacedDigit())
                                                .foregroundStyle(p.onAction)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2.5)
                                                .background(p.action, in: Capsule())
                                                .padding(6)
                                        }
                                    }
                                    Text(item.title)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(p.text)
                                        .lineLimit(1)
                                        .blur(radius: store.isBlurred(item) ? 5 : 0)
                                    Text(String(format: "%.1fh", item.hoursRead))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(p.textMuted)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 165)
                } else {
                    LazyVStack(spacing: 11) {
                        ForEach(filteredManga) { item in
                            richCard(item, palette: p)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 165)
                }
            }
        }
        .sheet(isPresented: $showCategoriesSheet) {
            categoriesSheet(palette: p)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showSortSheet) {
            sortSheet(palette: p)
                .presentationDetents([.medium])
        }
        .sheet(item: $assignManga) { item in
            CategoryAssignSheet(manga: item)
                .presentationDetents([.medium, .large])
        }
        .onAppear {
            if !didApplyDefaultCategory {
                didApplyDefaultCategory = true
                applyDefaultCategoryPreference()
            }
        }
        .onChange(of: store.defaultLibraryCategory) { _, _ in
            applyDefaultCategoryPreference()
        }
    }

    private func applyDefaultCategoryPreference() {
        let pref = store.defaultLibraryCategory
        if pref == "All" || store.categories.contains(where: { $0.name == pref }) {
            selectedCategoryName = pref
        } else {
            selectedCategoryName = "All"
        }
    }

    private func header(palette p: GenesisPalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Library")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(p.text)

                Spacer()

                HStack(spacing: 8) {
                    Button {
                        Task { await store.checkLibraryUpdates() }
                    } label: {
                        Group {
                            if store.isUpdatingLibrary {
                                ProgressView().scaleEffect(0.75)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.subheadline.weight(.semibold))
                            }
                        }
                        .foregroundStyle(p.text)
                        .frame(width: 36, height: 36)
                        .background(p.surface2, in: Circle())
                    }
                    .disabled(store.isUpdatingLibrary)
                    .accessibilityLabel("Check library updates")
                    .accessibilityIdentifier("lib-check-updates-btn")

                    Button {
                        withAnimation { searchOpen.toggle() }
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(p.text)
                            .frame(width: 36, height: 36)
                            .background(p.surface2, in: Circle())
                    }

                    Button {
                        let all = NSFWMode.allCases
                        let idx = all.firstIndex(of: store.nsfwMode) ?? 0
                        store.nsfwMode = all[(idx + 1) % all.count]
                        Haptics.selection()
                        store.showToast(store.nsfwMode.displayName)
                    } label: {
                        Image(systemName: store.nsfwMode == .hide ? "eye.slash" : "eye")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(p.text)
                            .frame(width: 36, height: 36)
                            .background(p.surface2, in: Circle())
                    }

                    HStack(spacing: 2) {
                        Button {
                            viewMode = "cards"
                            Haptics.selection()
                        } label: {
                            Image(systemName: "list.bullet.rectangle")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(viewMode == "cards" ? p.text : p.textMuted)
                                .frame(width: 32, height: 30)
                                .background(viewMode == "cards" ? p.surface3 : Color.clear, in: Capsule())
                        }
                        Button {
                            viewMode = "grid"
                            Haptics.selection()
                        } label: {
                            Image(systemName: "square.grid.2x2")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(viewMode == "grid" ? p.text : p.textMuted)
                                .frame(width: 32, height: 30)
                                .background(viewMode == "grid" ? p.surface3 : Color.clear, in: Capsule())
                        }
                    }
                    .padding(3)
                    .background(p.surface2, in: Capsule())
                }
            }

            if searchOpen {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(p.textMuted)
                    TextField("Filter library titles, authors, sources...", text: $searchQuery)
                        .foregroundStyle(p.text)
                        .font(.subheadline)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(p.surface2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            // Dedicated Create/Edit Categories + Sort buttons + Category Capsule Track
            HStack(spacing: 8) {
                Button {
                    showCategoriesSheet = true
                } label: {
                    Image(systemName: "folder.badge.plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(p.text)
                        .frame(width: 36, height: 36)
                        .background(p.surface2, in: Circle())
                }
                .accessibilityLabel("Create or edit categories")
                .accessibilityIdentifier("lib-create-category-btn")

                Button {
                    showSortSheet = true
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(p.text)
                        .frame(width: 36, height: 36)
                        .background(p.surface2, in: Circle())
                }
                .accessibilityLabel("Sort library")
                .accessibilityIdentifier("lib-sort-btn")

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        let allNames = ["All"] + store.categories.map(\.name)
                        ForEach(allNames, id: \.self) { name in
                            let selected = selectedCategoryName == name
                            Button {
                                selectedCategoryName = name
                                Haptics.selection()
                            } label: {
                                Text(name)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selected ? p.text : p.textMuted)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(selected ? p.surface3 : Color.clear, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                }
                .background(p.surface2, in: Capsule())
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(.ultraThinMaterial)
    }

    private func richCard(_ item: MangaRecord, palette p: GenesisPalette) -> some View {
        let blurred = store.isBlurred(item)
        let pct = Double(max(0, item.readChapters)) / Double(max(1, item.totalChapters))

        return HStack(spacing: 14) {
            Button {
                store.detailManga = item
            } label: {
                ZStack(alignment: .topTrailing) {
                    CoverView(manga: item, blurred: blurred, cornerRadius: 10)
                        .frame(width: 72, height: 108)
                    if item.unreadCount > 0 {
                        Text("+\(item.unreadCount)")
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(p.onAction)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(p.action, in: Capsule())
                            .padding(4)
                    }
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                ExpandableMangaTitle(
                    title: item.title,
                    font: .headline.weight(.semibold),
                    color: p.text,
                    accentColor: p.actionText,
                    collapsedLines: 2,
                    maxLength: 32,
                    blurred: blurred
                )

                Text(item.author)
                    .font(.caption)
                    .foregroundStyle(p.textMuted)

                HStack {
                    if item.totalChapters > 0 && item.unreadCount == 0 {
                        Text(item.status == "Completed" ? "Finished" : "Caught up")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(item.status == "Completed" ? Color.green : Color.blue)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background((item.status == "Completed" ? Color.green : Color.blue).opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
                    } else {
                        Text("Chapter \(item.readChapters) / \(max(1, item.totalChapters))")
                            .font(.caption.weight(.medium).monospacedDigit())
                            .foregroundStyle(p.text)
                    }
                    Spacer()
                    Text(String(format: "%.1fh", item.hoursRead))
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(p.textMuted)
                }
                .padding(.top, 4)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(p.surface2)
                        Capsule().fill(p.action).frame(width: max(6, geo.size.width * min(1, pct)))
                    }
                }
                .frame(height: 5)
            }
            .contentShape(Rectangle())
            .onTapGesture { store.detailManga = item }
            .accessibilityIdentifier("library-card-\(item.id)")

            VStack(spacing: 8) {
                Button {
                    store.openReader(for: item)
                } label: {
                    Image(systemName: "play.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(p.actionText)
                        .frame(width: 36, height: 36)
                        .background(p.actionSoft, in: Circle())
                }
                .buttonStyle(.plain)

                Button {
                    assignManga = item
                } label: {
                    Image(systemName: "tag")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(p.textMuted)
                        .frame(width: 36, height: 36)
                        .background(p.surface2, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Assign categories")
            }
        }
        .padding(13)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
    }

    private func categoriesSheet(palette p: GenesisPalette) -> some View {
        NavigationStack {
            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    TextField("New category name (e.g. Seinen)...", text: $newCategoryName)
                        .padding(10)
                        .background(p.surface2, in: RoundedRectangle(cornerRadius: 12))
                        .accessibilityIdentifier("lib-cat-input")
                    Button {
                        store.createCategory(name: newCategoryName)
                        newCategoryName = ""
                    } label: {
                        Text("+ Create")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(p.onAction)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(p.action, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .accessibilityIdentifier("lib-cat-create-btn")
                }

                List {
                    ForEach(store.categories) { cat in
                        HStack {
                            Text(cat.name)
                                .font(.body.weight(.medium))
                            Spacer()
                            Button(role: .destructive) {
                                store.deleteCategory(id: cat.id)
                                if selectedCategoryName == cat.name { selectedCategoryName = "All" }
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(.red)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .genesisThemedList(palette: p)
            }
            .padding()
            .background(p.canvas.ignoresSafeArea())
            .tint(p.action)
            .preferredColorScheme(p.colorScheme)
            .navigationTitle("Categories")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showCategoriesSheet = false }
                }
            }
        }
    }

    private func sortSheet(palette p: GenesisPalette) -> some View {
        NavigationStack {
            List {
                Toggle("Ascending Order", isOn: $sortAscending)

                Section("Sort By") {
                    ForEach([
                        ("lastRead", "Last Read"),
                        ("hours", "Time Spent Reading"),
                        ("unread", "Unread Chapters"),
                        ("title", "Title (A–Z)")
                    ], id: \.0) { key, label in
                        Button {
                            sortOption = key
                            Haptics.selection()
                            showSortSheet = false
                        } label: {
                            HStack {
                                Text(label).foregroundStyle(p.text)
                                Spacer()
                                if sortOption == key {
                                    Image(systemName: "checkmark").foregroundStyle(p.actionText)
                                }
                            }
                        }
                    }
                }
            }
            .genesisThemedList(palette: p)
            .navigationTitle("Sort Library")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showSortSheet = false }
                }
            }
        }
    }
}
