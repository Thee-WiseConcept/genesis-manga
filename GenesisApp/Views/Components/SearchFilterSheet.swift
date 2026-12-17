import GenesisCore
import SwiftUI

public struct SearchFilterSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    public let activeSource: SourceConfigRecord?
    public let onApply: () -> Void

    @State private var draft: SearchFilterState
    @State private var yearFromText: String
    @State private var yearToText: String
    @State private var tagFilterQuery = ""
    @State private var showThemesExpanded = true
    @State private var showFormatExpanded = false
    @State private var showNSFWExpanded = true
    @State private var expandedSections: [String: Bool] = [:]

    public init(activeSource: SourceConfigRecord?, onApply: @escaping () -> Void) {
        self.activeSource = activeSource
        self.onApply = onApply
        self._draft = State(initialValue: SearchFilterState())
        self._yearFromText = State(initialValue: "")
        self._yearToText = State(initialValue: "")
    }

    private var allowNSFW: Bool {
        store.nsfwMode != .hide
    }

    private var filteredGenres: [String] {
        let q = tagFilterQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return SearchFilterCatalog.genres }
        return SearchFilterCatalog.genres.filter { $0.lowercased().contains(q) }
    }

    private var filteredThemes: [String] {
        let q = tagFilterQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return SearchFilterCatalog.themes }
        return SearchFilterCatalog.themes.filter { $0.lowercased().contains(q) }
    }

    private var filteredNSFWTags: [String] {
        let q = tagFilterQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return SearchFilterCatalog.nsfwTags }
        return SearchFilterCatalog.nsfwTags.filter { $0.lowercased().contains(q) }
    }

    private var filteredFormatTags: [String] {
        let q = tagFilterQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return SearchFilterCatalog.formatTags }
        return SearchFilterCatalog.formatTags.filter { $0.lowercased().contains(q) }
    }

    private var filteredContentWarnings: [String] {
        let q = tagFilterQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return SearchFilterCatalog.contentWarningTags }
        return SearchFilterCatalog.contentWarningTags.filter { $0.lowercased().contains(q) }
    }

    private var hasQuery: Bool {
        !tagFilterQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var body: some View {
        let p = store.palette
        let caps = SearchFilterCatalog.capabilities(for: activeSource)
        let liveSchema = activeSource.flatMap { store.sourceFilterSchemas[$0.id] }

        NavigationStack {
            ZStack(alignment: .bottom) {
                p.canvas.ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        capabilityBanner(caps, schema: liveSchema, palette: p)
                        sortCard(palette: p)
                        statusAndTypeCard(schema: liveSchema, palette: p)
                        contentRatingAndDateCard(palette: p)
                        authorAndYearCard(palette: p)
                        tagsMatchModeCard(schema: liveSchema, palette: p)

                        if let liveSchema, !liveSchema.sections.isEmpty {
                            let visibleSections = liveSchema.sections.filter { allowNSFW || !$0.isNSFW }
                            ForEach(visibleSections) { section in
                                let q = tagFilterQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                                let filteredTags = q.isEmpty
                                    ? section.tags
                                    : section.tags.filter { $0.name.lowercased().contains(q) }
                                if !hasQuery || !filteredTags.isEmpty {
                                    let hasActiveInSection = section.tags.contains { draft.tagState($0.name) != .none }
                                    let isExpanded = hasQuery || hasActiveInSection || (expandedSections[section.id] ?? section.defaultExpanded)
                                    dynamicTagSectionCard(
                                        title: "\(section.title) (\(filteredTags.count))",
                                        subtitle: section.subtitle.isEmpty ? "Tap once = + Include · Tap twice = − Exclude" : section.subtitle,
                                        tags: filteredTags,
                                        isExpanded: isExpanded,
                                        isNSFWSection: section.isNSFW,
                                        onToggle: { expandedSections[section.id] = !(expandedSections[section.id] ?? section.defaultExpanded) },
                                        palette: p
                                    )
                                }
                            }

                            if allowNSFW && !visibleSections.contains(where: \.isNSFW) && (!hasQuery || !filteredNSFWTags.isEmpty) {
                                collapsibleTagSectionCard(
                                    title: "18+ / Adult Tags (\(filteredNSFWTags.count))",
                                    subtitle: "HentaiFox-style adult tags · visible while 18+ mode is enabled",
                                    tags: filteredNSFWTags,
                                    isExpanded: hasQuery || showNSFWExpanded,
                                    isNSFWSection: true,
                                    onToggle: { showNSFWExpanded.toggle() },
                                    palette: p
                                )
                                .accessibilityIdentifier("filter-nsfw-section")
                            }
                        } else {
                            if !hasQuery || !filteredGenres.isEmpty {
                                tagSectionCard(
                                    title: "Genres",
                                    subtitle: "Tap once to Include (+), twice to Exclude (−)",
                                    tags: filteredGenres,
                                    isNSFWSection: false,
                                    palette: p
                                )
                            }
                            if !hasQuery || !filteredThemes.isEmpty {
                                collapsibleTagSectionCard(
                                    title: "Themes (\(filteredThemes.count))",
                                    subtitle: "Tap once = + Include · Tap twice = − Exclude",
                                    tags: filteredThemes,
                                    isExpanded: hasQuery || showThemesExpanded,
                                    isNSFWSection: false,
                                    onToggle: { showThemesExpanded.toggle() },
                                    palette: p
                                )
                            }
                            if !hasQuery || !filteredFormatTags.isEmpty {
                                let hasActiveFormatTag = SearchFilterCatalog.formatTags.contains { draft.tagState($0) != .none }
                                collapsibleTagSectionCard(
                                    title: "Format (\(filteredFormatTags.count))",
                                    subtitle: "MangaDex format tags · tap to Include/Exclude",
                                    tags: filteredFormatTags,
                                    isExpanded: hasQuery || showFormatExpanded || hasActiveFormatTag,
                                    isNSFWSection: false,
                                    onToggle: { showFormatExpanded.toggle() },
                                    palette: p
                                )
                            }
                            if !hasQuery || !filteredContentWarnings.isEmpty {
                                tagSectionCard(
                                    title: "Content Warnings",
                                    subtitle: "Tap once to Include (+), twice to Exclude (−)",
                                    tags: filteredContentWarnings,
                                    isNSFWSection: false,
                                    palette: p
                                )
                            }
                            if allowNSFW && (!hasQuery || !filteredNSFWTags.isEmpty) {
                                collapsibleTagSectionCard(
                                    title: "18+ / Adult Tags (\(filteredNSFWTags.count))",
                                    subtitle: "HentaiFox-style adult tags · visible while 18+ mode is enabled",
                                    tags: filteredNSFWTags,
                                    isExpanded: hasQuery || showNSFWExpanded,
                                    isNSFWSection: true,
                                    onToggle: { showNSFWExpanded.toggle() },
                                    palette: p
                                )
                                .accessibilityIdentifier("filter-nsfw-section")
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 108)
                }

                stickyBottomBar(palette: p)
            }
            .navigationTitle("Search Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(p.canvas, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(p.textMuted)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Reset") {
                        resetDraft()
                    }
                    .foregroundStyle(p.actionText)
                    .accessibilityIdentifier("filter-reset-top-btn")
                }
            }
        }
        .tint(p.action)
        .preferredColorScheme(p.colorScheme)
        .task(id: activeSource?.id) {
            if let src = activeSource {
                await store.loadFilterSchema(for: src)
            }
        }
        .onAppear {
            var initial = store.browseFilters
            initial.sanitizeForNSFW(allowed: allowNSFW)
            draft = initial
            yearFromText = initial.yearFrom.map(String.init) ?? ""
            yearToText = initial.yearTo.map(String.init) ?? ""
        }
    }

    // MARK: - Cards

    private func capabilityBanner(
        _ caps: SearchFilterCatalog.SourceFilterCapabilities,
        schema: SourceFilterSchema?,
        palette p: GenesisPalette
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(caps.sourceLabel)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(p.text)
                if let schema, schema.totalTagCount > 0 {
                    Text("Live · \(schema.totalTagCount) tags")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.green)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.16), in: Capsule())
                } else {
                    Text(caps.badgeText)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(p.actionText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(p.actionSoft, in: Capsule())
                }
                if store.isLoadingFilterSchema {
                    ProgressView()
                        .scaleEffect(0.7)
                }
                Spacer()
                if draft.activeFilterCount > 0 {
                    Text("\(draft.activeFilterCount) active")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(p.onAction)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(p.action, in: Capsule())
                }
                if let src = activeSource {
                    Button {
                        Haptics.selection()
                        Task { await store.loadFilterSchema(for: src, forceRefresh: true) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(p.actionText)
                            .frame(width: 26, height: 26)
                            .background(p.surface2, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(store.isLoadingFilterSchema)
                    .accessibilityIdentifier("filter-refresh-schema-btn")
                }
            }
            Text(caps.note)
                .font(.caption)
                .foregroundStyle(p.textMuted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(p.cardRim, lineWidth: 1)
        )
    }

    private func sortCard(palette p: GenesisPalette) -> some View {
        filterCard(title: "Sort By", palette: p) {
            FlowChipLayout(spacing: 8) {
                ForEach(SearchSortOption.allCases) { opt in
                    let selected = draft.sortBy == opt
                    Button {
                        Haptics.selection()
                        draft.sortBy = opt
                    } label: {
                        Text(opt.displayName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(selected ? p.onAction : p.text)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(selected ? p.action : p.surface2, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func statusAndTypeCard(schema: SourceFilterSchema?, palette p: GenesisPalette) -> some View {
        let statusOptions = (schema?.statuses.isEmpty == false) ? schema!.statuses : SearchFilterCatalog.statuses
        let typeOptions = (schema?.types.isEmpty == false) ? schema!.types : MangaTypeOption.allCases
        let showDemographics = schema?.supportsDemographics ?? true

        return filterCard(title: "Status & Format", palette: p) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("PUBLICATION STATUS")
                        .font(.caption2.weight(.bold))
                        .tracking(0.6)
                        .foregroundStyle(p.textMuted)
                    FlowChipLayout(spacing: 8) {
                        ForEach(statusOptions, id: \.self) { st in
                            let selected = draft.statuses.contains(st)
                            Button {
                                Haptics.selection()
                                if selected {
                                    draft.statuses.remove(st)
                                } else {
                                    draft.statuses.insert(st)
                                }
                            } label: {
                                Text(st)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selected ? p.onAction : p.text)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(selected ? p.action : p.surface2, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if showDemographics {
                    Divider().overlay(p.cardRim)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("MAGAZINE DEMOGRAPHIC")
                            .font(.caption2.weight(.bold))
                            .tracking(0.6)
                            .foregroundStyle(p.textMuted)
                        FlowChipLayout(spacing: 8) {
                            ForEach(PublicationDemographic.allCases) { demo in
                                let selected = draft.demographics.contains(demo)
                                Button {
                                    Haptics.selection()
                                    if selected {
                                        draft.demographics.remove(demo)
                                    } else {
                                        draft.demographics.insert(demo)
                                    }
                                } label: {
                                    Text(demo.displayName)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(selected ? p.onAction : p.text)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(selected ? p.action : p.surface2, in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Divider().overlay(p.cardRim)

                VStack(alignment: .leading, spacing: 6) {
                    Text("TYPE / ORIGIN")
                        .font(.caption2.weight(.bold))
                        .tracking(0.6)
                        .foregroundStyle(p.textMuted)
                    FlowChipLayout(spacing: 8) {
                        ForEach(typeOptions) { typeOpt in
                            let selected = draft.types.contains(typeOpt)
                            Button {
                                Haptics.selection()
                                if selected {
                                    draft.types.remove(typeOpt)
                                } else {
                                    draft.types.insert(typeOpt)
                                }
                            } label: {
                                Text(typeOpt.displayName)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selected ? p.onAction : p.text)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(selected ? p.action : p.surface2, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func contentRatingAndDateCard(palette p: GenesisPalette) -> some View {
        let visibleRatings = ContentRatingOption.allCases.filter { allowNSFW || !$0.isNSFW }
        return filterCard(title: "Content Rating & Upload Window", palette: p) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("CONTENT RATING")
                        .font(.caption2.weight(.bold))
                        .tracking(0.6)
                        .foregroundStyle(p.textMuted)
                    FlowChipLayout(spacing: 8) {
                        ForEach(visibleRatings) { rating in
                            let selected = draft.contentRatings.contains(rating)
                            Button {
                                Haptics.selection()
                                if selected {
                                    draft.contentRatings.remove(rating)
                                } else {
                                    draft.contentRatings.insert(rating)
                                }
                            } label: {
                                Text(rating.displayName)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selected ? p.onAction : (rating.isNSFW ? Color(hex: "#FF6473") : p.text))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        selected
                                            ? (rating.isNSFW ? Color(hex: "#D93648") : p.action)
                                            : p.surface2,
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Divider().overlay(p.cardRim)

                VStack(alignment: .leading, spacing: 6) {
                    Text("UPLOAD / RELEASE WINDOW")
                        .font(.caption2.weight(.bold))
                        .tracking(0.6)
                        .foregroundStyle(p.textMuted)
                    FlowChipLayout(spacing: 8) {
                        ForEach(["Any time", "Today", "Last 7 days", "Recently Added"], id: \.self) { opt in
                            let selected = draft.uploadDate == opt
                            Button {
                                Haptics.selection()
                                draft.uploadDate = opt
                            } label: {
                                Text(opt)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selected ? p.onAction : p.text)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(selected ? p.action : p.surface2, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func authorAndYearCard(palette p: GenesisPalette) -> some View {
        filterCard(title: "Author / Artist & Release Year", palette: p) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "person.text.rectangle")
                        .font(.caption)
                        .foregroundStyle(p.textMuted)
                    TextField("Author or artist name (e.g. Urasawa)", text: $draft.authorOrArtist)
                        .font(.subheadline)
                        .foregroundStyle(p.text)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("filter-author-input")
                    if !draft.authorOrArtist.isEmpty {
                        Button {
                            draft.authorOrArtist = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(p.textMuted)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(p.surface2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Year From")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(p.textMuted)
                        TextField("e.g. 2015", text: $yearFromText)
                            .keyboardType(.numberPad)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(p.text)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(p.surface2, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .accessibilityIdentifier("filter-year-from-input")
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Year To")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(p.textMuted)
                        TextField("e.g. 2026", text: $yearToText)
                            .keyboardType(.numberPad)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(p.text)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(p.surface2, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .accessibilityIdentifier("filter-year-to-input")
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        yearPresetChip("2020+", from: 2020, to: nil, palette: p)
                        yearPresetChip("2010–2019", from: 2010, to: 2019, palette: p)
                        yearPresetChip("Pre-2010", from: nil, to: 2009, palette: p)
                        yearPresetChip("Any Year", from: nil, to: nil, palette: p)
                    }
                }
            }
        }
    }

    private func yearPresetChip(_ title: String, from: Int?, to: Int?, palette p: GenesisPalette) -> some View {
        let active = Int(yearFromText) == from && Int(yearToText) == to
        return Button {
            Haptics.selection()
            yearFromText = from.map(String.init) ?? ""
            yearToText = to.map(String.init) ?? ""
        } label: {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(active ? p.onAction : p.textMuted)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(active ? p.action : p.surface2, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func tagsMatchModeCard(schema: SourceFilterSchema?, palette p: GenesisPalette) -> some View {
        let trimmedQuery = tagFilterQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let knownNames: Set<String> = {
            if let schema, !schema.sections.isEmpty {
                return schema.allTagNamesLowercased
            }
            return Set((SearchFilterCatalog.genres + SearchFilterCatalog.themes + SearchFilterCatalog.formatTags + SearchFilterCatalog.contentWarningTags + SearchFilterCatalog.nsfwTags).map { $0.lowercased() })
        }()
        let canQuickAdd = !trimmedQuery.isEmpty && !knownNames.contains(trimmedQuery.lowercased())

        return filterCard(title: "Tags & Logic (AND / OR)", palette: p) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(p.textMuted)
                    TextField("Search or add any custom tag...", text: $tagFilterQuery)
                        .font(.subheadline)
                        .foregroundStyle(p.text)
                        .autocorrectionDisabled()
                    if !tagFilterQuery.isEmpty {
                        Button {
                            tagFilterQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(p.textMuted)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(p.surface2, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                if canQuickAdd {
                    HStack(spacing: 8) {
                        Button {
                            Haptics.selection()
                            draft.excludedTags.remove(trimmedQuery)
                            draft.includedTags.insert(trimmedQuery)
                            tagFilterQuery = ""
                        } label: {
                            Text("+ Include \"\(trimmedQuery)\"")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(p.onAction)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(p.action, in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            Haptics.selection()
                            draft.includedTags.remove(trimmedQuery)
                            draft.excludedTags.insert(trimmedQuery)
                            tagFilterQuery = ""
                        } label: {
                            Text("− Exclude \"\(trimmedQuery)\"")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color(hex: "#D93648"), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Include Mode")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(p.textMuted)
                        HStack(spacing: 4) {
                            ForEach(TagMatchMode.allCases) { mode in
                                let sel = draft.includedTagsMode == mode
                                Button {
                                    Haptics.selection()
                                    draft.includedTagsMode = mode
                                } label: {
                                    Text(mode.displayName)
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(sel ? p.onAction : p.textMuted)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 6)
                                        .background(sel ? p.action : Color.clear, in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(3)
                        .background(p.surface2, in: Capsule())
                        .accessibilityIdentifier("filter-include-mode-picker")
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Exclude Mode")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(p.textMuted)
                        HStack(spacing: 4) {
                            ForEach(TagMatchMode.allCases) { mode in
                                let sel = draft.excludedTagsMode == mode
                                Button {
                                    Haptics.selection()
                                    draft.excludedTagsMode = mode
                                } label: {
                                    Text(mode.displayName)
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(sel ? .white : p.textMuted)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 6)
                                        .background(sel ? Color(hex: "#D93648") : Color.clear, in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(3)
                        .background(p.surface2, in: Capsule())
                        .accessibilityIdentifier("filter-exclude-mode-picker")
                    }
                }

                if !draft.includedTags.isEmpty || !draft.excludedTags.isEmpty {
                    Text("Included (\(draft.includedTags.count)): \(draft.includedTags.sorted().joined(separator: ", "))\(draft.excludedTags.isEmpty ? "" : " · Excluded (\(draft.excludedTags.count)): \(draft.excludedTags.sorted().joined(separator: ", "))")")
                        .font(.caption2)
                        .foregroundStyle(p.textMuted)
                        .lineLimit(2)
                }
            }
        }
    }

    private func tagSectionCard(
        title: String,
        subtitle: String,
        tags: [String],
        isNSFWSection: Bool,
        palette p: GenesisPalette
    ) -> some View {
        filterCard(title: title, subtitle: subtitle, accentDanger: isNSFWSection, palette: p) {
            FlowChipLayout(spacing: 7) {
                ForEach(tags, id: \.self) { tag in
                    tagPill(tag, palette: p)
                }
            }
        }
    }

    private func collapsibleTagSectionCard(
        title: String,
        subtitle: String,
        tags: [String],
        isExpanded: Bool,
        isNSFWSection: Bool,
        onToggle: @escaping () -> Void,
        palette p: GenesisPalette
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    onToggle()
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(isNSFWSection ? Color(hex: "#FF6473") : p.text)
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(p.textMuted)
                    }
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(p.textMuted)
                }
            }
            .buttonStyle(.plain)

            if isExpanded {
                FlowChipLayout(spacing: 7) {
                    ForEach(tags, id: \.self) { tag in
                        tagPill(tag, palette: p)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(isNSFWSection ? Color(hex: "#D93648").opacity(0.35) : p.cardRim, lineWidth: 1)
        )
    }

    private func dynamicTagSectionCard(
        title: String,
        subtitle: String,
        tags: [SourceFilterTagOption],
        isExpanded: Bool,
        isNSFWSection: Bool,
        onToggle: @escaping () -> Void,
        palette p: GenesisPalette
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    onToggle()
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(isNSFWSection ? Color(hex: "#FF6473") : p.text)
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(p.textMuted)
                    }
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(p.textMuted)
                }
            }
            .buttonStyle(.plain)

            if isExpanded {
                FlowChipLayout(spacing: 7) {
                    ForEach(tags) { option in
                        tagPill(option.name, count: option.count, palette: p)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(isNSFWSection ? Color(hex: "#D93648").opacity(0.35) : p.cardRim, lineWidth: 1)
        )
    }

    private func formatTagCount(_ count: Int) -> String {
        if count >= 1000 {
            return String(format: "%.1fk", Double(count) / 1000.0)
        }
        return "\(count)"
    }

    private func tagPill(_ tag: String, count: Int? = nil, palette p: GenesisPalette) -> some View {
        let state = draft.tagState(tag)
        let prefix: String
        let bg: Color
        let fg: Color
        let border: Color

        switch state {
        case .none:
            prefix = ""
            bg = p.surface2
            fg = p.text
            border = Color.clear
        case .include:
            prefix = "+ "
            bg = p.action
            fg = p.onAction
            border = p.action
        case .exclude:
            prefix = "− "
            bg = Color(hex: "#D93648").opacity(0.22)
            fg = Color(hex: "#FF6473")
            border = Color(hex: "#D93648")
        }

        let displayLabel = count.map { "\(prefix)\(tag) (\(formatTagCount($0)))" } ?? "\(prefix)\(tag)"

        return Button {
            Haptics.selection()
            draft.cycleTag(tag)
        } label: {
            Text(displayLabel)
                .font(.caption.weight(state == .none ? .medium : .bold))
                .foregroundStyle(fg)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(bg, in: Capsule())
                .overlay(Capsule().strokeBorder(border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func filterCard<Content: View>(
        title: String,
        subtitle: String? = nil,
        accentDanger: Bool = false,
        palette p: GenesisPalette,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(accentDanger ? Color(hex: "#FF6473") : p.text)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(p.textMuted)
                }
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(accentDanger ? Color(hex: "#D93648").opacity(0.35) : p.cardRim, lineWidth: 1)
        )
    }

    private func stickyBottomBar(palette p: GenesisPalette) -> some View {
        HStack(spacing: 10) {
            Button {
                resetDraft()
            } label: {
                Text("Reset")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(p.text)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(p.surface2, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("filter-reset-btn")

            Button {
                applyDraft()
            } label: {
                let count = draft.activeFilterCount
                Text(count > 0 ? "Apply Filters (\(count))" : "Apply Filters")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(p.onAction)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(p.action, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("filter-apply-btn")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(p.canvas.opacity(0.96))
        .overlay(alignment: .top) {
            Divider().overlay(p.cardRim)
        }
    }

    private func resetDraft() {
        Haptics.selection()
        draft.reset()
        yearFromText = ""
        yearToText = ""
        tagFilterQuery = ""
    }

    private func applyDraft() {
        Haptics.selection()
        let parsedFrom = Int(yearFromText.trimmingCharacters(in: .whitespacesAndNewlines))
        let parsedTo = Int(yearToText.trimmingCharacters(in: .whitespacesAndNewlines))
        if let f = parsedFrom, let t = parsedTo, f > t {
            draft.yearFrom = t
            draft.yearTo = f
        } else {
            draft.yearFrom = parsedFrom
            draft.yearTo = parsedTo
        }
        draft.sanitizeForNSFW(allowed: allowNSFW)
        store.browseFilters = draft
        store.browseFeedSort = draft.sortBy.feedSort == .latest ? "latest" : "popular"
        store.browseFilterStatus = draft.statuses.first ?? "Any"
        store.browseFilterGenre = draft.includedTags.first ?? ""
        store.browseFilterDate = draft.uploadDate
        dismiss()
        onApply()
    }
}

private struct FlowChipLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 340
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += lineHeight + spacing
                lineHeight = 0
            }
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: maxWidth, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight + spacing
                lineHeight = 0
            }
            subview.place(
                at: CGPoint(x: x, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(size)
            )
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
