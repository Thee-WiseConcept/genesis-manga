import GenesisCore
import SwiftUI

public struct ReaderView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    public let manga: MangaRecord

    @State private var currentPage: Int
    @State private var currentChapterNumber: Double
    @State private var totalPages: Int
    @State private var hudVisible = true
    @State private var showSettingsSheet = false
    @State private var showModeModal = false
    @State private var isBookmarked = false
    @State private var cbzImagePaths: [String] = []
    @State private var currentUIImage: UIImage?
    @State private var safariItem: WebURLItem?

    public init(manga: MangaRecord) {
        self.manga = manga
        self._currentPage = State(initialValue: max(1, manga.currentPage))
        self._currentChapterNumber = State(initialValue: manga.currentChapterNumber)
        self._totalPages = State(initialValue: max(1, manga.totalPages))
    }

    private var backgroundColor: Color {
        switch store.readerBg {
        case .black: Color.black
        case .darkGray: Color(hex: "#1A1A20")
        case .paper: Color(hex: "#EFE8D8")
        case .white: Color.white
        }
    }

    public var body: some View {
        let isDimmed = showSettingsSheet || showModeModal

        ZStack {
            backgroundColor.ignoresSafeArea()

            // Edge-to-Edge Page Canvas (Real CBZ Image OR Illustrated Panel Canvas)
            GeometryReader { geo in
                let padRatio = CGFloat(store.readerSidePadPercent / 100.0)
                let sideInset = geo.size.width * padRatio

                ZStack {
                    if let uiImg = currentUIImage {
                        Image(uiImage: uiImg)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        vectorMangaPageCanvas(pageNumber: currentPage)
                    }

                    // Tap Zones Overlay
                    HStack(spacing: 0) {
                        Color.clear
                            .contentShape(Rectangle())
                            .frame(width: geo.size.width * 0.28)
                            .onTapGesture {
                                if store.readerTapZones {
                                    stepPage(delta: store.readerMode.isRightToLeft ? 1 : -1)
                                } else {
                                    hudVisible.toggle()
                                }
                            }

                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture {
                                withAnimation(.easeInOut(duration: 0.18)) { hudVisible.toggle() }
                            }

                        Color.clear
                            .contentShape(Rectangle())
                            .frame(width: geo.size.width * 0.28)
                            .onTapGesture {
                                if store.readerTapZones {
                                    stepPage(delta: store.readerMode.isRightToLeft ? -1 : 1)
                                } else {
                                    hudVisible.toggle()
                                }
                            }
                    }
                }
                .padding(.horizontal, sideInset)
                .blur(radius: isDimmed ? 5 : 0)
            }
            .ignoresSafeArea()

            // Minimalist HUD (Arrow-only Back, No Reading-Mode Bar)
            if hudVisible && !isDimmed {
                VStack {
                    topHUD
                    Spacer()
                    bottomHUD
                }
                .padding(.horizontal, 14)
                .padding(.top, 52)
                .padding(.bottom, 22)
                .ignoresSafeArea()
            }

            // Blocking Dimmed Scrim + Settings Bottom Sheet / Reading Mode Modal
            if isDimmed {
                Color.black.opacity(0.65)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            showSettingsSheet = false
                            showModeModal = false
                        }
                    }
            }

            if showSettingsSheet && !showModeModal {
                VStack {
                    Spacer()
                    settingsBottomSheet
                }
                .ignoresSafeArea(edges: .bottom)
                .transition(.move(edge: .bottom))
            }

            if showModeModal {
                readingModeDialog
                    .padding(.horizontal, 24)
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
            }
        }
        .statusBarHidden(!hudVisible && !isDimmed)
        .onAppear { loadCBZIfNeeded() }
        .onChange(of: currentPage) { _, newPage in
            loadCurrentCBZPage(index: newPage - 1)
            store.saveReaderProgress(mangaId: manga.id, chapterNumber: currentChapterNumber, page: newPage, totalPages: totalPages)
        }
        .sheet(item: $safariItem) { item in
            SafariWebView(url: item.url)
                .ignoresSafeArea()
        }
    }

    private var topHUD: some View {
        HStack {
            // Arrow-only Back Button (no "Done" text)
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Color(hex: "#18181E").opacity(0.80), in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
            }

            Spacer()

            VStack(spacing: 1) {
                Text("Ch. \(Int(currentChapterNumber))")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(.white)
                Text(store.autoBestScanlation ? "Auto · Best Team" : manga.preferredScanlator)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.75))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(Color(hex: "#18181E").opacity(0.80), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))

            Spacer()

            Menu {
                Button {
                    openChapterWebsite()
                } label: {
                    Label("Open Chapter on Website", systemImage: "globe")
                }
                Button {
                    isBookmarked.toggle()
                    store.saveReaderProgress(
                        mangaId: manga.id,
                        chapterNumber: currentChapterNumber,
                        page: currentPage,
                        totalPages: totalPages,
                        bookmarked: isBookmarked
                    )
                } label: {
                    Label(isBookmarked ? "Remove Bookmark" : "Bookmark Page \(currentPage)", systemImage: "bookmark")
                }
                Button {
                    withAnimation { showSettingsSheet = true }
                } label: {
                    Label("Reader Settings", systemImage: "gearshape")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Color(hex: "#18181E").opacity(0.80), in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
            }
        }
    }

    private var bottomHUD: some View {
        VStack(spacing: 10) {
            HStack {
                Button {
                    isBookmarked.toggle()
                    store.saveReaderProgress(
                        mangaId: manga.id,
                        chapterNumber: currentChapterNumber,
                        page: currentPage,
                        totalPages: totalPages,
                        bookmarked: isBookmarked
                    )
                } label: {
                    Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(isBookmarked ? store.palette.action : Color(hex: "#18181E").opacity(0.80), in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                }

                Spacer()

                Text("Auto-saved p.\(currentPage)")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color(hex: "#18181E").opacity(0.75), in: Capsule())

                Spacer()

                Button {
                    withAnimation(.spring(duration: 0.24)) {
                        showSettingsSheet = true
                    }
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Color(hex: "#18181E").opacity(0.80), in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                }
            }

            // Minimalist Page Scrubber (NO reading mode buttons)
            HStack(spacing: 10) {
                Button {
                    stepChapter(delta: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Color(hex: "#18181E").opacity(0.80), in: Circle())
                }

                HStack(spacing: 10) {
                    Text("\(currentPage)")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .frame(width: 24)

                    Slider(
                        value: Binding(
                            get: { Double(currentPage) },
                            set: { currentPage = max(1, min(totalPages, Int($0.rounded()))) }
                        ),
                        in: 1...Double(max(2, totalPages)),
                        step: 1
                    )
                    .tint(store.palette.action)

                    Text("\(totalPages)")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 24)
                }
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Color(hex: "#18181E").opacity(0.80), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))

                Button {
                    stepChapter(delta: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Color(hex: "#18181E").opacity(0.80), in: Circle())
                }
            }
        }
    }

    private var settingsBottomSheet: some View {
        @Bindable var bindableStore = store

        return VStack(alignment: .leading, spacing: 14) {
            Capsule()
                .fill(Color.white.opacity(0.25))
                .frame(width: 38, height: 4)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)

            Button {
                withAnimation { showModeModal = true }
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "arrow.down.doc").frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Reading Mode").font(.subheadline.weight(.semibold))
                        Text(store.readerMode.displayName).font(.caption).foregroundStyle(.gray)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.gray)
                }
                .foregroundStyle(.white)
            }

            Button {
                let all = ReaderRotation.allCases
                let idx = all.firstIndex(of: store.readerRotation) ?? 0
                store.readerRotation = all[(idx + 1) % all.count]
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "rectangle.portrait.rotate").frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Rotation").font(.subheadline.weight(.semibold))
                        Text(store.readerRotation.displayName).font(.caption).foregroundStyle(.gray)
                    }
                    Spacer()
                }
                .foregroundStyle(.white)
            }

            Toggle(isOn: $bindableStore.readerTapZones) {
                HStack(spacing: 14) {
                    Image(systemName: "hand.tap").frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tap zones").font(.subheadline.weight(.semibold))
                        Text(store.readerTapZones ? "Enabled (left / right edges)" : "Disabled").font(.caption).foregroundStyle(.gray)
                    }
                }
                .foregroundStyle(.white)
            }
            .tint(store.palette.action)

            Button {
                let all = ReaderBackground.allCases
                let idx = all.firstIndex(of: store.readerBg) ?? 0
                store.readerBg = all[(idx + 1) % all.count]
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "moon").frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Background color").font(.subheadline.weight(.semibold))
                        Text(store.readerBg.displayName).font(.caption).foregroundStyle(.gray)
                    }
                    Spacer()
                }
                .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 14) {
                    Image(systemName: "rectangle.split.2x1").frame(width: 22)
                    Text("Side padding").font(.subheadline.weight(.semibold))
                    Spacer()
                    Button {
                        store.readerSidePadPercent = 0
                    } label: {
                        Image(systemName: "arrow.counterclockwise").font(.caption)
                    }
                    .foregroundStyle(.gray)
                }
                .foregroundStyle(.white)

                HStack(spacing: 10) {
                    Slider(value: $bindableStore.readerSidePadPercent, in: 0...25, step: 1)
                        .tint(Color(hex: "#8B95FF"))
                    Text("\(Int(store.readerSidePadPercent))%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.gray)
                        .frame(width: 34, alignment: .trailing)
                }
                .padding(.leading, 36)
            }

            Toggle(isOn: $bindableStore.readerCropBorders) {
                HStack(spacing: 14) {
                    Image(systemName: "crop").frame(width: 22)
                    Text("Crop borders").font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(.white)
            }
            .tint(store.palette.action)

            Toggle(isOn: $bindableStore.readerAutoScroll) {
                HStack(spacing: 14) {
                    Image(systemName: "play.circle").frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Autoscroll").font(.subheadline.weight(.semibold))
                        Text(store.readerAutoScroll ? "Active" : "Disabled").font(.caption).foregroundStyle(.gray)
                    }
                }
                .foregroundStyle(.white)
            }
            .tint(store.palette.action)

            Button {
                openChapterWebsite()
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "globe").frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Open Chapter on Website").font(.subheadline.weight(.semibold))
                        Text(chapterURLString).font(.caption).foregroundStyle(.gray).lineLimit(1)
                    }
                    Spacer()
                }
                .foregroundStyle(.white)
            }
            .padding(.bottom, 16)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 14)
        .background(Color(hex: "#18181C"), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }

    private var readingModeDialog: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Reading Mode")
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
                .padding(.bottom, 4)

            ForEach(ReadingMode.allCases) { mode in
                let selected = store.readerMode == mode
                Button {
                    store.readerMode = mode
                    withAnimation { showModeModal = false }
                } label: {
                    HStack(spacing: 14) {
                        Circle()
                            .strokeBorder(Color(hex: "#8B95FF"), lineWidth: 2)
                            .frame(width: 20, height: 20)
                            .overlay {
                                if selected {
                                    Circle().fill(Color(hex: "#8B95FF")).frame(width: 10, height: 10)
                                }
                            }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(mode.displayName).font(.subheadline.weight(.medium)).foregroundStyle(.white)
                            if let sub = mode.subtitle {
                                Text(sub).font(.caption).foregroundStyle(.gray)
                            }
                        }
                        Spacer()
                        Image(systemName: "arrow.down.doc").font(.caption).foregroundStyle(.gray)
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }

            HStack {
                Spacer()
                Button("Cancel") {
                    withAnimation { showModeModal = false }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(hex: "#8B95FF"))
            }
            .padding(.top, 6)
        }
        .padding(20)
        .background(Color(hex: "#1F1F24"), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
    }

    private func vectorMangaPageCanvas(pageNumber: Int) -> some View {
        ZStack {
            Color(hex: "#F5F0E6")
            VStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(hex: "#17171C"))
                    .frame(height: 180)
                    .overlay(alignment: .topLeading) {
                        Text(manga.title.uppercased())
                            .font(.caption.weight(.black))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(.white, in: Capsule())
                            .foregroundStyle(.black)
                            .padding(18)
                    }

                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(hex: "#E5DFD0"))
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.black, lineWidth: 3))
                    RoundedRectangle(cornerRadius: 6)
                        .fill(.white)
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.black, lineWidth: 3))
                        .overlay {
                            Text("CH. \(Int(currentChapterNumber))")
                                .font(.headline.weight(.black))
                                .foregroundStyle(.black)
                        }
                }
                .frame(maxHeight: .infinity)

                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(hex: "#141418"))
                    .frame(height: 210)
                    .overlay(alignment: .topTrailing) {
                        Text("PAGE \(pageNumber) / \(totalPages)")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(.white, in: Capsule())
                            .foregroundStyle(.black)
                            .padding(18)
                    }
            }
            .padding(14)
        }
    }

    private var chapterURLString: String {
        let base = manga.siteUrl.isEmpty ? "https://mangadex.org/title/\(manga.id)" : manga.siteUrl
        let normalized = base.hasPrefix("http") ? base : "https://\(base)"
        return "\(normalized)/chapter-\(Int(currentChapterNumber))"
    }

    private func openChapterWebsite() {
        if let url = URL(string: chapterURLString) {
            safariItem = WebURLItem(url: url)
        }
    }

    private func stepPage(delta: Int) {
        let next = currentPage + delta
        if next >= 1 && next <= totalPages {
            currentPage = next
        } else if next > totalPages {
            stepChapter(delta: 1)
        } else if next < 1 {
            stepChapter(delta: -1)
        }
    }

    private func stepChapter(delta: Int) {
        let nextCh = max(1, min(Double(max(1, manga.totalChapters)), currentChapterNumber + Double(delta)))
        currentChapterNumber = nextCh
        currentPage = 1
        store.saveReaderProgress(mangaId: manga.id, chapterNumber: currentChapterNumber, page: 1, totalPages: totalPages)
    }

    private func loadCBZIfNeeded() {
        guard let path = manga.localArchivePath, !path.isEmpty else { return }
        let url = URL(fileURLWithPath: path)
        if let entries = try? store.archiveReader.sortedImageEntries(in: url), !entries.isEmpty {
            cbzImagePaths = entries
            totalPages = entries.count
            loadCurrentCBZPage(index: min(entries.count - 1, max(0, currentPage - 1)))
        }
    }

    private func loadCurrentCBZPage(index: Int) {
        guard let path = manga.localArchivePath,
              !path.isEmpty,
              cbzImagePaths.indices.contains(index)
        else { return }
        let entryPath = cbzImagePaths[index]
        if let data = try? store.archiveReader.extractPageData(entryPath: entryPath, from: URL(fileURLWithPath: path)) {
            currentUIImage = UIImage(data: data)
        }
    }
}
