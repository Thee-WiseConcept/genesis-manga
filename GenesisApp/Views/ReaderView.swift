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
    @State private var cachedPageImages: [Int: UIImage] = [:]
    @State private var remotePages: [RemotePage] = []
    @State private var offlineImageURLs: [URL] = []
    @State private var failedPages: Set<Int> = []
    @State private var isLoadingRemote = false
    @State private var remoteError: String?
    @State private var safariItem: WebURLItem?
    @State private var webVerificationRequest: WebVerificationRequest?
    @State private var scrollDrivenByAppear = false
    @State private var pendingLandOnLastPage = false
    @State private var caughtUpVariant = Int.random(in: 0..<ASCIIArtScene.allCases.count)
    @State private var volumeObserver = VolumeButtonObserver()

    // In-App Translation State
    @State private var translatedBubblesByPage: [Int: [TranslatedTextBubble]] = [:]
    @State private var translatingPages: Set<Int> = []
    @State private var selectedTranslationBubbleId: String?
    @State private var translationStatusBanner: String?
    @State private var appleTranslationBatch: AppleTranslationBatch?

    public init(manga: MangaRecord) {
        self.manga = manga
        self._currentPage = State(initialValue: max(1, manga.currentPage))
        self._currentChapterNumber = State(initialValue: manga.currentChapterNumber)
        self._totalPages = State(initialValue: max(1, manga.totalPages))
    }

    private var sortedChapterNumbers: [Double] {
        let fetched = store.chapters(for: manga.id).map(\.chapterNumber)
        let unique = Array(Set(fetched)).sorted()
        if !unique.isEmpty { return unique }
        let maxCh = max(1, manga.totalChapters)
        return (1...maxCh).map(Double.init)
    }

    private var currentChapterIndex: Int? {
        sortedChapterNumbers.firstIndex(where: { abs($0 - currentChapterNumber) < 0.001 })
    }

    private var hasPreviousChapter: Bool {
        if let idx = currentChapterIndex {
            return idx > 0
        }
        return currentChapterNumber > 1
    }

    private var hasNextChapter: Bool {
        if let idx = currentChapterIndex {
            return idx + 1 < sortedChapterNumbers.count
        }
        return currentChapterNumber < Double(max(1, manga.totalChapters))
    }

    private var minPagerPage: Int {
        hasPreviousChapter ? 0 : 1
    }

    private var maxPagerPage: Int {
        max(1, totalPages) + 1
    }

    private var backgroundColor: Color {
        switch store.readerBg {
        case .black: Color.black
        case .darkGray: Color(hex: "#1A1A20")
        case .paper: Color(hex: "#EFE8D8")
        case .white: Color.white
        }
    }

    private var uiBackgroundColor: UIColor {
        switch store.readerBg {
        case .black: .black
        case .darkGray: UIColor(Color(hex: "#1A1A20"))
        case .paper: UIColor(Color(hex: "#EFE8D8"))
        case .white: .white
        }
    }

    public var body: some View {
        let isDimmed = showSettingsSheet || showModeModal

        ZStack {
            backgroundColor.ignoresSafeArea()

            GeometryReader { geo in
                let padRatio = CGFloat(store.readerSidePadPercent / 100.0)
                let sideInset = geo.size.width * padRatio

                ZStack {
                    readerCanvas(size: geo.size)
                        .padding(.horizontal, sideInset)
                }
                .coordinateSpace(name: "readerCanvas")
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
        .onAppear {
            loadCBZIfNeeded()
            Task { await loadRemoteChapterIfNeeded() }
            if store.volumeKeyNavigation {
                volumeObserver.start { delta in
                    stepPage(delta: delta)
                }
            }
        }
        .onDisappear {
            volumeObserver.stop()
        }
        .onChange(of: store.volumeKeyNavigation) { _, enabled in
            if enabled {
                volumeObserver.start { delta in
                    stepPage(delta: delta)
                }
            } else {
                volumeObserver.stop()
            }
        }
        .onChange(of: currentChapterNumber) { _, _ in
            remotePages = []
            offlineImageURLs = []
            failedPages = []
            cachedPageImages = [:]
            translatedBubblesByPage = [:]
            translatingPages = []
            selectedTranslationBubbleId = nil
            translationStatusBanner = nil
            appleTranslationBatch = nil
            if !cbzImagePaths.isEmpty || !store.isLiveManga(manga) {
                if pendingLandOnLastPage {
                    currentPage = max(1, totalPages)
                    pendingLandOnLastPage = false
                }
            }
            Task { await loadRemoteChapterIfNeeded() }
        }
        .onChange(of: store.readerTranslationMode) { _, newMode in
            selectedTranslationBubbleId = nil
            translationStatusBanner = nil
            if newMode != .off {
                translatePageIfNeeded(currentPage)
            }
        }
        .onChange(of: store.translationSourceLanguage) { _, _ in
            translatedBubblesByPage = [:]
            translatingPages = []
            selectedTranslationBubbleId = nil
            if store.readerTranslationMode != .off {
                translatePageIfNeeded(currentPage)
            }
        }
        .onChange(of: store.translationEngine) { _, _ in
            translatedBubblesByPage = [:]
            translatingPages = []
            selectedTranslationBubbleId = nil
            if store.readerTranslationMode != .off {
                translatePageIfNeeded(currentPage)
            }
        }
        .onChange(of: currentPage) { _, newPage in
            if newPage < 1 {
                if hasPreviousChapter {
                    stepChapter(delta: -1, landOnLastPage: true)
                } else {
                    currentPage = 1
                }
                return
            }
            if newPage > totalPages {
                store.saveReaderProgress(
                    mangaId: manga.id,
                    chapterNumber: currentChapterNumber,
                    page: totalPages,
                    totalPages: totalPages
                )
                if hasNextChapter {
                    stepChapter(delta: 1, landOnLastPage: false)
                } else {
                    caughtUpVariant = Int.random(in: 0..<4)
                    Haptics.success()
                }
                return
            }
            Haptics.pageTurn()
            selectedTranslationBubbleId = nil
            preloadCBZNeighbors(around: newPage)
            preloadRemoteNeighbors(around: newPage)
            if store.readerTranslationMode != .off {
                translatePageIfNeeded(newPage)
            }
            store.saveReaderProgress(mangaId: manga.id, chapterNumber: currentChapterNumber, page: newPage, totalPages: totalPages)
        }
        .task(id: "\(store.readerAutoScroll)-\(showSettingsSheet)-\(showModeModal)") {
            guard store.readerAutoScroll, !showSettingsSheet, !showModeModal else { return }
            while !Task.isCancelled && store.readerAutoScroll {
                try? await Task.sleep(for: .seconds(4))
                guard !Task.isCancelled, store.readerAutoScroll, !showSettingsSheet, !showModeModal else { break }
                stepPage(delta: 1)
            }
        }
        .sheet(item: $safariItem) { item in
            SafariWebView(url: item.url)
                .ignoresSafeArea()
        }
        .sheet(item: $webVerificationRequest) { req in
            SourceWebViewSheet(request: req)
        }
        .modifier(
            AppleTranslationBridgeModifier(
                activeBatch: appleTranslationBatch,
                onComplete: { page, bubbles in
                    translatedBubblesByPage[page] = bubbles
                    translatingPages.remove(page)
                    appleTranslationBatch = nil
                    if bubbles.isEmpty {
                        translationStatusBanner = "No text bubbles detected"
                    }
                },
                onError: { page, message in
                    translatingPages.remove(page)
                    appleTranslationBatch = nil
                    translationStatusBanner = message
                }
            )
        )
    }

    // MARK: - Swipe / Scroll / Tap Canvas

    @ViewBuilder
    private func readerCanvas(size: CGSize) -> some View {
        let isLandscapeSpread = store.doublePageInLandscape && size.width > size.height && !store.readerMode.isContinuousVertical

        if store.readerMode.isContinuousVertical {
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: store.readerMode == .webtoon ? 0 : 12) {
                        ForEach(1...max(1, totalPages), id: \.self) { page in
                            pageView(pageNumber: page)
                                .frame(width: size.width, height: max(size.height * 0.92, 560))
                                .id(page)
                                .onAppear {
                                    preloadCBZPage(number: page)
                                    preloadRemotePage(number: page)
                                    if currentPage != page {
                                        scrollDrivenByAppear = true
                                        currentPage = page
                                    }
                                }
                        }

                        if hasNextChapter {
                            Button {
                                stepChapter(delta: 1, landOnLastPage: false)
                            } label: {
                                VStack(spacing: 8) {
                                    Text("End of Chapter \(Int(currentChapterNumber))")
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.65))
                                    Label("Continue to Next Chapter", systemImage: "arrow.right.circle.fill")
                                        .font(.headline.weight(.bold))
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 20)
                                        .padding(.vertical, 12)
                                        .background(.white, in: Capsule())
                                }
                                .frame(width: size.width, height: 180)
                                .background(Color.black)
                            }
                            .buttonStyle(.plain)
                        } else {
                            CaughtUpASCIIArtView(
                                mangaTitle: manga.title,
                                chapterNumber: currentChapterNumber,
                                initialVariant: caughtUpVariant,
                                accentColor: store.palette.action,
                                onBackToManga: { dismiss() }
                            )
                            .frame(width: size.width, height: max(size.height * 0.78, 460))
                        }
                    }
                }
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.18)) { hudVisible.toggle() }
                }
                .onAppear {
                    proxy.scrollTo(currentPage, anchor: .top)
                }
                .onChange(of: currentPage) { _, newPage in
                    if scrollDrivenByAppear {
                        scrollDrivenByAppear = false
                    } else {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            proxy.scrollTo(newPage, anchor: .top)
                        }
                    }
                }
            }
        } else if store.readerTransitionStyle == .pageCurl {
            PageCurlPagerView(
                currentPage: $currentPage,
                minPage: minPagerPage,
                totalPages: maxPagerPage,
                isRightToLeft: store.readerMode.isRightToLeft,
                allowsSwipe: store.readerNavigationMode.allowsSwipe,
                contentVersion: cachedPageImages.count + (totalPages * 100) + (failedPages.count * 10) + (offlineImageURLs.count * 50) + (isLandscapeSpread ? 4000 : 0) + (isLoadingRemote ? 1000 : 0) + (remoteError != nil ? 2000 : 0) + (translatedBubblesByPage.count * 7) + (translatingPages.count * 13) + (abs(store.readerTranslationMode.hashValue) % 50) + (selectedTranslationBubbleId != nil ? 1 : 0),
                backgroundColor: uiBackgroundColor,
                onTap: { pt, width in handlePageTap(at: pt, width: width) }
            ) { page in
                pageOrBoundaryView(pageNumber: page, isSpread: isLandscapeSpread)
                    .onAppear {
                        if page >= 1 && page <= totalPages {
                            preloadCBZPage(number: page)
                            preloadRemotePage(number: page)
                            if isLandscapeSpread && page + 1 <= totalPages {
                                preloadCBZPage(number: page + 1)
                                preloadRemotePage(number: page + 1)
                            }
                        }
                    }
            }
            .id("\(manga.id)-\(Int(currentChapterNumber))-\(store.readerMode.isRightToLeft)")
        } else if store.readerTransitionStyle == .slide && store.readerNavigationMode.allowsSwipe {
            TabView(selection: $currentPage) {
                ForEach(minPagerPage...maxPagerPage, id: \.self) { page in
                    pageOrBoundaryView(pageNumber: page, isSpread: isLandscapeSpread)
                        .contentShape(Rectangle())
                        .onTapGesture(coordinateSpace: .named("readerCanvas")) { location in
                            handlePageTap(at: location, width: size.width)
                        }
                        .tag(page)
                        .onAppear {
                            if page >= 1 && page <= totalPages {
                                preloadCBZPage(number: page)
                                preloadRemotePage(number: page)
                                if isLandscapeSpread && page + 1 <= totalPages {
                                    preloadCBZPage(number: page + 1)
                                    preloadRemotePage(number: page + 1)
                                }
                            }
                        }
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .environment(\.layoutDirection, store.readerMode.isRightToLeft ? .rightToLeft : .leftToRight)
        } else {
            // Instant transition or Tap-Only mode locks animated swipe transitions
            pageOrBoundaryView(pageNumber: currentPage, isSpread: isLandscapeSpread)
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .named("readerCanvas")) { location in
                    handlePageTap(at: location, width: size.width)
                }
                .gesture(
                    DragGesture(minimumDistance: 30)
                        .onEnded { value in
                            guard store.readerNavigationMode.allowsSwipe,
                                  abs(value.translation.width) > abs(value.translation.height)
                            else { return }
                            let swipedRight = value.translation.width > 0
                            let delta = store.readerMode.isRightToLeft ? (swipedRight ? 1 : -1) : (swipedRight ? -1 : 1)
                            stepPage(delta: delta)
                        }
                )
        }
    }

    @ViewBuilder
    private func pageOrBoundaryView(pageNumber: Int, isSpread: Bool = false) -> some View {
        if pageNumber < 1 {
            ZStack {
                Color.black
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.white)
                    .controlSize(.large)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if pageNumber > totalPages {
            if hasNextChapter {
                ZStack {
                    Color.black
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                        .controlSize(.large)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                CaughtUpASCIIArtView(
                    mangaTitle: manga.title,
                    chapterNumber: currentChapterNumber,
                    initialVariant: caughtUpVariant,
                    accentColor: store.palette.action,
                    onBackToManga: { dismiss() }
                )
            }
        } else if isSpread && pageNumber + 1 <= totalPages {
            HStack(spacing: 2) {
                if store.readerMode.isRightToLeft {
                    pageView(pageNumber: pageNumber + 1)
                    pageView(pageNumber: pageNumber)
                } else {
                    pageView(pageNumber: pageNumber)
                    pageView(pageNumber: pageNumber + 1)
                }
            }
        } else {
            pageView(pageNumber: pageNumber)
        }
    }

    private func handlePageTap(at location: CGPoint, width: CGFloat) {
        guard !showSettingsSheet && !showModeModal else { return }
        if store.readerNavigationMode.allowsTapZones {
            if location.x < width * 0.25 {
                stepPage(delta: store.readerMode.isRightToLeft ? 1 : -1)
                return
            } else if location.x > width * 0.75 {
                stepPage(delta: store.readerMode.isRightToLeft ? -1 : 1)
                return
            }
        }
        withAnimation(.easeInOut(duration: 0.18)) { hudVisible.toggle() }
    }

    @ViewBuilder
    private func pageView(pageNumber: Int) -> some View {
        let cropScale: CGFloat = store.readerCropBorders ? 1.07 : 1.0
        if let uiImg = cachedPageImages[pageNumber] {
            Image(uiImage: uiImg)
                .resizable()
                .scaledToFit()
                .overlay {
                    if store.readerTranslationMode != .off,
                       let bubbles = translatedBubblesByPage[pageNumber],
                       !bubbles.isEmpty {
                        TranslatedPageOverlayView(
                            bubbles: bubbles,
                            mode: store.readerTranslationMode,
                            palette: store.palette,
                            selectedBubbleId: $selectedTranslationBubbleId
                        )
                    }
                }
                .scaleEffect(cropScale)
                .clipped()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if store.isLiveManga(manga) || !cbzImagePaths.isEmpty || !offlineImageURLs.isEmpty || isLoadingRemote || !remotePages.isEmpty || remoteError != nil {
            ZStack {
                Color.black
                if let err = remoteError {
                    VStack(spacing: 12) {
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.82))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                        HStack(spacing: 16) {
                            Button("Retry") {
                                Task { await loadRemoteChapterIfNeeded() }
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(store.palette.actionText)

                            Button("Open in WebView") {
                                let sourceBase = store.sources.first(where: { $0.id == manga.sourceId })?.baseUrl ?? ""
                                let targetURL = URL(string: chapterURLString) ?? URL(string: sourceBase)
                                if let targetURL {
                                    webVerificationRequest = WebVerificationRequest(
                                        url: targetURL,
                                        sourceName: manga.sourceName,
                                        isVerificationPrompt: true
                                    ) {
                                        cachedPageImages = [:]
                                        remoteError = nil
                                        failedPages = []
                                        Task { await loadRemoteChapterIfNeeded() }
                                    }
                                }
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                        }
                    }
                } else if failedPages.contains(pageNumber) {
                    VStack(spacing: 10) {
                        Text("Page \(pageNumber) failed to load")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.82))
                        Button("Retry Page") {
                            failedPages.remove(pageNumber)
                            preloadRemotePage(number: pageNumber)
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(store.palette.actionText)
                    }
                } else {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                        .controlSize(.large)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            vectorMangaPageCanvas(pageNumber: pageNumber)
                .scaleEffect(cropScale)
                .clipped()
        }
    }

    // MARK: - Minimalist HUD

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
            .accessibilityIdentifier("reader-back-btn")

            Spacer()

            VStack(spacing: 1) {
                Text("Ch. \(Int(currentChapterNumber))")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(.white)
                if translatingPages.contains(currentPage) {
                    Text("Translating page…")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(store.palette.actionText)
                } else if let banner = translationStatusBanner, store.readerTranslationMode != .off {
                    Text(banner)
                        .font(.caption2)
                        .foregroundStyle(Color.orange)
                        .lineLimit(1)
                } else {
                    Text(store.autoBestScanlation ? "Auto · Best Team" : manga.preferredScanlator)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.75))
                }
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
                    Haptics.lightTap()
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
                    Haptics.lightTap()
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

                Text(currentPage > totalPages ? "All Caught Up" : "Auto-saved p.\(currentPage)")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color(hex: "#18181E").opacity(0.75), in: Capsule())
                    .accessibilityIdentifier("reader-page-indicator")

                Spacer()

                Button {
                    cycleTranslationMode()
                } label: {
                    let isOn = store.readerTranslationMode != .off
                    HStack(spacing: 4) {
                        Image(systemName: isOn ? "character.bubble.fill" : "character.bubble")
                            .font(.subheadline.weight(.semibold))
                        if isOn {
                            Text(store.readerTranslationMode.shortLabel)
                                .font(.caption2.weight(.bold))
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, isOn ? 11 : 0)
                    .frame(minWidth: 40, minHeight: 40)
                    .background(isOn ? store.palette.action : Color(hex: "#18181E").opacity(0.80), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                }
                .accessibilityIdentifier("reader-translate-btn")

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
                .accessibilityIdentifier("reader-settings-btn")
            }

            // Minimalist Page Scrubber
            HStack(spacing: 10) {
                Button {
                    stepChapter(delta: -1, landOnLastPage: false)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Color(hex: "#18181E").opacity(0.80), in: Circle())
                }

                HStack(spacing: 10) {
                    Text("\(max(1, min(totalPages, currentPage)))")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .frame(width: 24)

                    Slider(
                        value: Binding(
                            get: { Double(max(1, min(totalPages, currentPage))) },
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

    // MARK: - Dimmed Settings Bottom Sheet & Mode Dialog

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
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("reader-mode-row")

            Button {
                let all = ReaderTransitionStyle.allCases
                let idx = all.firstIndex(of: store.readerTransitionStyle) ?? 0
                store.readerTransitionStyle = all[(idx + 1) % all.count]
                Haptics.selection()
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "book.pages").frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Page Transition").font(.subheadline.weight(.semibold))
                        Text(store.readerTransitionStyle.displayName).font(.caption).foregroundStyle(.gray)
                    }
                    Spacer()
                    Text("Cycle").font(.caption.weight(.semibold)).foregroundStyle(Color(hex: "#8B95FF"))
                }
                .foregroundStyle(.white)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("reader-transition-row")

            Button {
                let all = ReaderNavigationMode.allCases
                let idx = all.firstIndex(of: store.readerNavigationMode) ?? 0
                store.readerNavigationMode = all[(idx + 1) % all.count]
                Haptics.selection()
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "hand.draw").frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Page Navigation").font(.subheadline.weight(.semibold))
                        Text(store.readerNavigationMode.displayName).font(.caption).foregroundStyle(.gray)
                    }
                    Spacer()
                    Text("Cycle").font(.caption.weight(.semibold)).foregroundStyle(Color(hex: "#8B95FF"))
                }
                .foregroundStyle(.white)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("reader-nav-row")

            Button {
                let all = ReaderRotation.allCases
                let idx = all.firstIndex(of: store.readerRotation) ?? 0
                let next = all[(idx + 1) % all.count]
                store.readerRotation = next
                applyOrientationPreference(next)
                Haptics.selection()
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
                .contentShape(Rectangle())
            }

            Button {
                let all = ReaderBackground.allCases
                let idx = all.firstIndex(of: store.readerBg) ?? 0
                store.readerBg = all[(idx + 1) % all.count]
                Haptics.selection()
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
                .contentShape(Rectangle())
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

            Toggle(isOn: $bindableStore.hapticsEnabled) {
                HStack(spacing: 14) {
                    Image(systemName: "waveform").frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Haptic Feedback").font(.subheadline.weight(.semibold))
                        Text(store.hapticsEnabled ? "Subtle page & UI haptics" : "Disabled").font(.caption).foregroundStyle(.gray)
                    }
                }
                .foregroundStyle(.white)
            }
            .tint(store.palette.action)

            Toggle(isOn: $bindableStore.doublePageInLandscape) {
                HStack(spacing: 14) {
                    Image(systemName: "book.closed").frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Two-Page Spread (Landscape)").font(.subheadline.weight(.semibold))
                        Text(store.doublePageInLandscape ? "Side-by-side when rotated" : "Single page always").font(.caption).foregroundStyle(.gray)
                    }
                }
                .foregroundStyle(.white)
            }
            .tint(store.palette.action)
            .accessibilityIdentifier("reader-spread-toggle")

            Toggle(isOn: $bindableStore.volumeKeyNavigation) {
                HStack(spacing: 14) {
                    Image(systemName: "speaker.wave.2").frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Volume Button Page Turn").font(.subheadline.weight(.semibold))
                        Text(store.volumeKeyNavigation ? "Hardware keys turn pages" : "Disabled").font(.caption).foregroundStyle(.gray)
                    }
                }
                .foregroundStyle(.white)
            }
            .tint(store.palette.action)
            .accessibilityIdentifier("reader-volume-toggle")

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 14) {
                    Image(systemName: "character.bubble").frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("In-App Translation").font(.subheadline.weight(.semibold))
                        Text("\(store.readerTranslationMode.displayName) · \(store.translationSourceLanguage.displayName)").font(.caption).foregroundStyle(.gray)
                    }
                    Spacer()
                    Button("Cycle") {
                        cycleTranslationMode()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color(hex: "#8B95FF"))
                }
                .foregroundStyle(.white)

                HStack(spacing: 8) {
                    Button {
                        let all = MangaSourceLanguage.allCases
                        let idx = all.firstIndex(of: store.translationSourceLanguage) ?? 0
                        store.translationSourceLanguage = all[(idx + 1) % all.count]
                        Haptics.selection()
                    } label: {
                        Text("Lang: \(store.translationSourceLanguage.displayName)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.1), in: Capsule())
                    }

                    Button {
                        let all = MangaTranslationEngine.allCases
                        let idx = all.firstIndex(of: store.translationEngine) ?? 0
                        store.translationEngine = all[(idx + 1) % all.count]
                        Haptics.selection()
                    } label: {
                        Text(store.translationEngine == .appleOnDevice ? "Apple" : (store.translationEngine == .geminiAPI ? "Gemini" : "OpenAI"))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.1), in: Capsule())
                    }

                    if store.readerTranslationMode != .off {
                        Button("Re-translate") {
                            translatedBubblesByPage.removeValue(forKey: currentPage)
                            translatePageIfNeeded(currentPage, force: true)
                            withAnimation { showSettingsSheet = false }
                        }
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(store.palette.actionText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(store.palette.actionSoft, in: Capsule())
                    }
                }
                .padding(.leading, 36)
            }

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
                .contentShape(Rectangle())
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
                    Haptics.selection()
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
                    .contentShape(Rectangle())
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
                    .overlay(alignment: .bottomLeading) {
                        Text(manga.title.uppercased())
                            .font(.caption.weight(.black))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(.white, in: Capsule())
                            .foregroundStyle(.black)
                            .padding(16)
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

    // MARK: - Helpers & CBZ Page Caching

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

    private var isWindowLandscape: Bool {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else {
            return false
        }
        let bounds = scene.coordinateSpace.bounds
        return bounds.width > bounds.height
    }

    private func stepPage(delta: Int) {
        let spreadStep = (store.doublePageInLandscape && !store.readerMode.isContinuousVertical && isWindowLandscape) ? 2 : 1
        let effectiveDelta = delta > 0 ? spreadStep : -spreadStep
        let next = currentPage + effectiveDelta
        if next >= 1 && next <= totalPages {
            withAnimation(.easeInOut(duration: 0.2)) {
                currentPage = next
            }
        } else if delta > 0 && currentPage + 1 <= totalPages && spreadStep == 2 {
            // Land on the final page instead of skipping past it
            withAnimation(.easeInOut(duration: 0.2)) {
                currentPage = totalPages
            }
        } else if next > totalPages {
            if hasNextChapter {
                stepChapter(delta: 1, landOnLastPage: false)
            } else {
                caughtUpVariant = Int.random(in: 0..<4)
                withAnimation(.easeInOut(duration: 0.2)) {
                    currentPage = totalPages + 1
                }
            }
        } else if delta < 0 && currentPage > 1 && spreadStep == 2 {
            withAnimation(.easeInOut(duration: 0.2)) {
                currentPage = 1
            }
        } else if next < 1 {
            if hasPreviousChapter {
                stepChapter(delta: -1, landOnLastPage: true)
            }
        }
    }

    private func stepChapter(delta: Int, landOnLastPage: Bool = false) {
        let chNums = sortedChapterNumbers
        if delta > 0 && !hasNextChapter {
            caughtUpVariant = Int.random(in: 0..<4)
            currentPage = totalPages + 1
            return
        }
        if delta < 0 && !hasPreviousChapter {
            return
        }

        let nextCh: Double
        if !chNums.isEmpty,
           let curIdx = chNums.firstIndex(where: { abs($0 - currentChapterNumber) < 0.001 }) {
            let targetIdx = max(0, min(chNums.count - 1, curIdx + delta))
            nextCh = chNums[targetIdx]
        } else {
            nextCh = max(1, min(Double(max(1, manga.totalChapters)), currentChapterNumber + Double(delta)))
        }

        pendingLandOnLastPage = landOnLastPage && store.isLiveManga(manga) && cbzImagePaths.isEmpty
        currentChapterNumber = nextCh
        if cbzImagePaths.isEmpty && store.isLiveManga(manga) {
            isLoadingRemote = true
            currentPage = 1
        } else {
            currentPage = landOnLastPage ? max(1, totalPages) : 1
        }
        Haptics.chapterTurn()
        store.saveReaderProgress(
            mangaId: manga.id,
            chapterNumber: currentChapterNumber,
            page: currentPage,
            totalPages: totalPages
        )
    }

    private func applyOrientationPreference(_ rot: ReaderRotation) {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let mask: UIInterfaceOrientationMask
        switch rot {
        case .followDevice: mask = .allButUpsideDown
        case .portrait: mask = .portrait
        case .landscape: mask = .landscape
        }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask))
    }

    private func loadCBZIfNeeded() {
        guard let path = manga.localArchivePath, !path.isEmpty else { return }
        let url = URL(fileURLWithPath: path)
        if let entries = try? store.archiveReader.sortedImageEntries(in: url), !entries.isEmpty {
            cbzImagePaths = entries
            totalPages = entries.count
            preloadCBZNeighbors(around: currentPage)
        }
    }

    private func preloadCBZNeighbors(around page: Int) {
        for p in max(1, page - 1)...min(totalPages, page + 1) {
            preloadCBZPage(number: p)
        }
    }

    private func preloadCBZPage(number page: Int) {
        guard cachedPageImages[page] == nil,
              let path = manga.localArchivePath,
              !path.isEmpty,
              cbzImagePaths.indices.contains(page - 1)
        else { return }

        let entryPath = cbzImagePaths[page - 1]
        if let data = try? store.archiveReader.extractPageData(entryPath: entryPath, from: URL(fileURLWithPath: path)),
           let img = UIImage(data: data) {
            cachedPageImages[page] = img
            if store.readerTranslationMode != .off && page == currentPage {
                translatePageIfNeeded(page)
            }
        }
    }

    private func loadRemoteChapterIfNeeded() async {
        guard cbzImagePaths.isEmpty else { return }
        offlineImageURLs = []
        failedPages = []

        let matchingChapter = store.chapters(for: manga.id)
            .first(where: { abs($0.chapterNumber - currentChapterNumber) < 0.001 })
        if let ch = matchingChapter, ch.isDownloaded {
            let localURLs = store.offlinePageURLs(for: ch)
            if !localURLs.isEmpty {
                offlineImageURLs = localURLs
                totalPages = localURLs.count
                if pendingLandOnLastPage {
                    currentPage = totalPages
                    pendingLandOnLastPage = false
                } else if currentPage > totalPages || currentPage < 1 {
                    currentPage = 1
                }
                preloadRemoteNeighbors(around: currentPage)
                return
            }
        }

        guard store.isLiveManga(manga) else {
            pendingLandOnLastPage = false
            return
        }
        isLoadingRemote = true
        remoteError = nil
        do {
            if store.chapters(for: manga.id).isEmpty {
                await store.refreshChapters(for: manga)
            }
            let pages = try await store.fetchChapterPages(for: manga, chapterNumber: currentChapterNumber)
            remotePages = pages
            if !pages.isEmpty {
                totalPages = pages.count
                if pendingLandOnLastPage {
                    currentPage = totalPages
                    pendingLandOnLastPage = false
                } else if currentPage > totalPages || currentPage < 1 {
                    currentPage = 1
                }
                preloadRemoteNeighbors(around: currentPage)
            } else {
                pendingLandOnLastPage = false
                remoteError = "No pages returned for this chapter."
            }
            isLoadingRemote = false
        } catch {
            remoteError = error.localizedDescription
            isLoadingRemote = false
            if case SourceRuntimeError.interactiveVerificationRequired(let challengeURL, let sourceName) = error {
                webVerificationRequest = WebVerificationRequest(
                    url: challengeURL,
                    sourceName: sourceName,
                    isVerificationPrompt: true
                ) {
                    Task { await loadRemoteChapterIfNeeded() }
                }
            }
        }
    }

    private func preloadRemoteNeighbors(around page: Int) {
        let maxPages = max(remotePages.count, offlineImageURLs.count)
        guard maxPages > 0 else { return }
        for p in max(1, page - 1)...min(maxPages, page + 2) {
            preloadRemotePage(number: p)
        }
    }

    private func preloadRemotePage(number page: Int) {
        guard cachedPageImages[page] == nil else { return }

        if offlineImageURLs.indices.contains(page - 1) {
            let localURL = offlineImageURLs[page - 1]
            if let img = UIImage(contentsOfFile: localURL.path) {
                cachedPageImages[page] = img
                if store.readerTranslationMode != .off && page == currentPage {
                    translatePageIfNeeded(page)
                }
            } else {
                failedPages.insert(page)
            }
            return
        }

        guard remotePages.indices.contains(page - 1) else { return }
        let remotePage = remotePages[page - 1]
        guard let url = URL(string: remotePage.imageUrl) else {
            failedPages.insert(page)
            return
        }

        failedPages.remove(page)
        Task {
            var req = URLRequest(url: url, timeoutInterval: 25)
            SourceWebSession.shared.applySessionHeaders(to: &req)
            req.setValue("image/webp,image/png,image/jpeg,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")
            for (k, v) in remotePage.headers {
                req.setValue(v, forHTTPHeaderField: k)
            }
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    let preview = String(data: data.prefix(8192), encoding: .utf8) ?? ""
                    if SourceWebSession.isInteractiveChallenge(
                        statusCode: http.statusCode,
                        headers: http.allHeaderFields,
                        bodyText: preview
                    ) {
                        remoteError = "Site verification required for \(manga.sourceName)."
                        if webVerificationRequest == nil {
                            webVerificationRequest = WebVerificationRequest(
                                url: http.url ?? url,
                                sourceName: manga.sourceName,
                                isVerificationPrompt: true
                            ) {
                                cachedPageImages = [:]
                                remoteError = nil
                                failedPages = []
                                preloadRemoteNeighbors(around: currentPage)
                            }
                        }
                    } else {
                        failedPages.insert(page)
                    }
                    return
                }
                if let img = UIImage(data: data) {
                    cachedPageImages[page] = img
                    failedPages.remove(page)
                    if store.readerTranslationMode != .off && page == currentPage {
                        translatePageIfNeeded(page)
                    }
                } else {
                    failedPages.insert(page)
                }
            } catch {
                failedPages.insert(page)
            }
        }
    }

    private func cycleTranslationMode() {
        let all = MangaTranslationMode.allCases
        let idx = all.firstIndex(of: store.readerTranslationMode) ?? 0
        store.readerTranslationMode = all[(idx + 1) % all.count]
        Haptics.selection()
    }

    private func translatePageIfNeeded(_ page: Int, force: Bool = false) {
        guard store.readerTranslationMode != .off else { return }
        if !force && (translatedBubblesByPage[page] != nil || translatingPages.contains(page)) {
            return
        }
        guard let image = cachedPageImages[page] else { return }

        translatingPages.insert(page)
        translationStatusBanner = nil

        let sourceLang = store.translationSourceLanguage
        let engine = store.translationEngine
        let apiKey = store.translationAPIKey
        let endpoint = store.translationAPIEndpoint
        let model = store.translationAPIModel
        let rtl = store.readerMode.isRightToLeft

        Task {
            let detected = await PageOCRService.detectBubbles(
                in: image,
                sourceLanguage: sourceLang,
                isRightToLeft: rtl
            )
            guard !detected.isEmpty else {
                translatedBubblesByPage[page] = []
                translatingPages.remove(page)
                translationStatusBanner = "No text detected on page \(page)"
                return
            }

            switch engine {
            case .appleOnDevice:
                appleTranslationBatch = AppleTranslationBatch(
                    page: page,
                    sourceLanguageCode: sourceLang.languageCode,
                    bubbles: detected
                )

            case .geminiAPI, .openAICompatible:
                do {
                    let translated = try await AIMangaTranslatorClient.translateBubbles(
                        detected,
                        sourceLanguage: sourceLang,
                        engine: engine,
                        apiKey: apiKey,
                        endpoint: endpoint,
                        model: model
                    )
                    translatedBubblesByPage[page] = translated
                } catch {
                    translatedBubblesByPage[page] = detected
                    translationStatusBanner = error.localizedDescription
                }
                translatingPages.remove(page)
            }
        }
    }
}
