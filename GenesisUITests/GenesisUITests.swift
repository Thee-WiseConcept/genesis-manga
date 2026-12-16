import XCTest

final class GenesisUITests: XCTestCase {
    @MainActor
    func testFullNewUserJourney() throws {
        continueAfterFailure = false

        let app = XCUIApplication()
        app.launch()

        // QA-01: Root Tab Bar & Home
        let settingsTab = app.buttons["tab-settings"]
        XCTAssertTrue(settingsTab.waitForExistence(timeout: 6), "Root tab bar should appear on launch")

        // QA-02: Settings -> Backup Importer ("Choose .tmb or .eclipsebk File" opens cleanly)
        settingsTab.tap()
        let backupRow = app.descendants(matching: .any)["settings-backup-row"].firstMatch
        XCTAssertTrue(backupRow.waitForExistence(timeout: 4), "Backup & Import row should exist")
        backupRow.tap()

        let chooseBtn = app.buttons["backup-choose-file-btn"]
        XCTAssertTrue(chooseBtn.waitForExistence(timeout: 4), "Choose file button should appear in backup sheet")
        XCTAssertTrue(chooseBtn.isHittable, "Choose file button must be hittable inside sheet")
        chooseBtn.tap()
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))

        // Dismiss system Files picker (Cancel button or relaunch cleanly)
        let cancelPicker = app.buttons["Cancel"].firstMatch
        if cancelPicker.waitForExistence(timeout: 3) {
            cancelPicker.tap()
            if app.buttons["Done"].firstMatch.waitForExistence(timeout: 2) {
                app.buttons["Done"].firstMatch.tap()
            }
        } else {
            app.terminate()
            app.launch()
        }

        // QA-08 Config check: Default Reader Navigation = Swipe + Tap Zones
        XCTAssertTrue(app.buttons["tab-settings"].waitForExistence(timeout: 6))
        app.buttons["tab-settings"].tap()
        let readerRow = app.descendants(matching: .any)["settings-reader-row"].firstMatch
        XCTAssertTrue(readerRow.waitForExistence(timeout: 4))
        readerRow.tap()
        XCTAssertTrue(app.navigationBars["Reader"].waitForExistence(timeout: 4), "Reader settings sheet should open")
        let defaultNavPredicate = NSPredicate(format: "label CONTAINS[c] %@ OR value CONTAINS[c] %@", "Swipe + Tap Zones", "Swipe + Tap Zones")
        let defaultNavEl = app.descendants(matching: .any).matching(defaultNavPredicate).firstMatch
        XCTAssertTrue(defaultNavEl.waitForExistence(timeout: 4), "Reader should default to Swipe + Tap Zones")
        let defaultCurlPredicate = NSPredicate(format: "label CONTAINS[c] %@ OR value CONTAINS[c] %@", "Page Curl", "Page Curl")
        let defaultCurlEl = app.descendants(matching: .any).matching(defaultCurlPredicate).firstMatch
        XCTAssertTrue(defaultCurlEl.waitForExistence(timeout: 4), "Reader should default to Page Curl transition")
        app.buttons["Done"].firstMatch.tap()

        // Default Library Category setting check
        let libraryRow = app.descendants(matching: .any)["settings-library-row"].firstMatch
        XCTAssertTrue(libraryRow.waitForExistence(timeout: 4), "Library settings row should exist")
        libraryRow.tap()
        XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 4), "Library settings sheet should open")
        XCTAssertTrue(app.descendants(matching: .any)["settings-default-category-picker"].firstMatch.waitForExistence(timeout: 4))
        app.buttons["Done"].firstMatch.tap()

        // QA-03 & QA-04: Browse Sources -> Add Custom Repo -> Search Tabs
        app.buttons["tab-browse"].tap()
        let sourcesSeg = app.buttons["browse-sources-tab"]
        XCTAssertTrue(sourcesSeg.waitForExistence(timeout: 4))
        sourcesSeg.tap()
        XCTAssertTrue(app.buttons["sources-check-updates-btn"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["sources-check-health-btn"].firstMatch.waitForExistence(timeout: 4))

        let webViewBtn = app.buttons["source-webview-btn-src-mangadex"].firstMatch
        XCTAssertTrue(webViewBtn.waitForExistence(timeout: 4), "Source WebView button should exist")
        webViewBtn.tap()
        let webViewDoneBtn = app.buttons["webview-done-btn"].firstMatch
        XCTAssertTrue(webViewDoneBtn.waitForExistence(timeout: 5), "Manual SourceWebViewSheet should present with Done button")
        webViewDoneBtn.tap()

        app.buttons["sources-add-btn"].tap()
        let nameField = app.textFields["repo-name-input"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 4))
        nameField.tap()
        nameField.typeText("QA Mirror")

        let urlField = app.textFields["repo-url-input"]
        urlField.tap()
        urlField.typeText("https://qa.example/index.json")

        app.buttons["repo-save-btn"].tap()
        let addedSourcePredicate = NSPredicate(format: "label CONTAINS %@", "QA Mirror")
        XCTAssertTrue(app.descendants(matching: .any).matching(addedSourcePredicate).firstMatch.waitForExistence(timeout: 4), "Added source should render in Sources Hub")

        app.buttons["sources-manage-btn"].tap()
        XCTAssertTrue(app.navigationBars["Manage Sources"].waitForExistence(timeout: 4))
        app.buttons["Done"].firstMatch.tap()

        app.buttons["browse-search-tab"].tap()
        let filterBtn = app.buttons["search-filter-btn"].firstMatch
        XCTAssertTrue(filterBtn.waitForExistence(timeout: 4))
        XCTAssertTrue(app.descendants(matching: .any)["browse-source-picker"].firstMatch.waitForExistence(timeout: 4))

        filterBtn.tap()
        let applyFilterBtn = app.buttons["filter-apply-btn"].firstMatch
        XCTAssertTrue(applyFilterBtn.waitForExistence(timeout: 4), "Themed SearchFilterSheet should show sticky Apply button")
        let authorInput = app.textFields["filter-author-input"].firstMatch
        if !authorInput.exists || !authorInput.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(authorInput.waitForExistence(timeout: 4), "Themed SearchFilterSheet should include Author / Artist field")
        applyFilterBtn.tap()

        let searchInput = app.textFields["browse-search-input"].firstMatch
        XCTAssertTrue(searchInput.waitForExistence(timeout: 4), "Browse search input should appear")
        searchInput.tap()
        searchInput.typeText("Ashen")
        let goBtn = app.buttons["browse-search-submit-btn"].firstMatch
        XCTAssertTrue(goBtn.waitForExistence(timeout: 4), "Go submit button should appear for global search")
        goBtn.tap()
        let globalProgress = app.descendants(matching: .any)["browse-global-search-progress"].firstMatch
        let globalStatus = app.descendants(matching: .any)["browse-global-search-status"].firstMatch
        XCTAssertTrue(
            globalProgress.waitForExistence(timeout: 4) || globalStatus.waitForExistence(timeout: 4),
            "All Sources global search should display live progress or status banner"
        )

        // QA-05: Library -> Create Category -> Assign Manga -> Filter Category
        app.buttons["tab-library"].tap()
        let newCatBtn = app.buttons["lib-create-category-btn"]
        XCTAssertTrue(newCatBtn.waitForExistence(timeout: 4))
        newCatBtn.tap()

        let catInput = app.textFields["lib-cat-input"]
        XCTAssertTrue(catInput.waitForExistence(timeout: 4))
        catInput.tap()
        catInput.typeText("Sci-Fi QA")
        app.buttons["lib-cat-create-btn"].tap()
        app.buttons["Done"].firstMatch.tap()

        // Open Ashen Crown card detail -> verify header source/browser/download controls & assign to Sci-Fi QA
        let firstCard = app.descendants(matching: .any)["library-card-ashen-crown"].firstMatch
        XCTAssertTrue(firstCard.waitForExistence(timeout: 4), "Ashen Crown library card should appear")
        firstCard.tap()

        XCTAssertTrue(app.descendants(matching: .any)["detail-manga-title"].firstMatch.waitForExistence(timeout: 4), "Manga detail title should render")
        XCTAssertTrue(app.descendants(matching: .any)["detail-source-badge"].firstMatch.waitForExistence(timeout: 4), "Manga detail header should show source badge")
        XCTAssertTrue(app.buttons["detail-open-browser-btn"].firstMatch.waitForExistence(timeout: 4), "Manga detail header should show browser link button")
        XCTAssertTrue(app.descendants(matching: .any)["detail-download-menu-btn"].firstMatch.waitForExistence(timeout: 4), "Manga detail header should show offline download menu")
        XCTAssertTrue(app.descendants(matching: .any)["detail-progress-bar"].firstMatch.waitForExistence(timeout: 4), "Completed chapter progress bar should render on MangaDetailView")

        let chRow = app.descendants(matching: .any)["detail-chapter-row-54"].firstMatch
        if !chRow.exists || !chRow.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(chRow.waitForExistence(timeout: 4), "Chapter 54 row should appear")
        chRow.press(forDuration: 0.8)
        XCTAssertTrue(app.descendants(matching: .any)["detail-chapter-selection-bar"].firstMatch.waitForExistence(timeout: 4), "Holding a chapter should immediately enter multi-select with sticky bottom bar")
        app.buttons["detail-chapter-select-cancel-btn"].firstMatch.tap()

        let moreMenu = app.descendants(matching: .any)["detail-more-menu"].firstMatch
        XCTAssertTrue(moreMenu.waitForExistence(timeout: 4))
        moreMenu.tap()
        let changeCoverItem = app.buttons["Change Cover Art"].firstMatch
        XCTAssertTrue(changeCoverItem.waitForExistence(timeout: 4), "Change Cover Art menu item should appear")
        changeCoverItem.tap()
        XCTAssertTrue(app.buttons["cover-picker-paste-btn"].firstMatch.waitForExistence(timeout: 4), "Cover picker paste option should appear")
        XCTAssertTrue(app.textFields["cover-picker-url-input"].firstMatch.waitForExistence(timeout: 4), "Cover picker URL input should appear")
        app.buttons["Done"].firstMatch.tap()

        XCTAssertTrue(moreMenu.waitForExistence(timeout: 4))
        moreMenu.tap()
        let migrateMenuItem = app.buttons["Migrate to Another Source"].firstMatch
        XCTAssertTrue(migrateMenuItem.waitForExistence(timeout: 4), "Migrate menu item should appear")
        migrateMenuItem.tap()
        XCTAssertTrue(app.textFields["migration-search-input"].firstMatch.waitForExistence(timeout: 4), "Editable migration search input should appear")
        XCTAssertTrue(app.buttons["migration-search-btn"].firstMatch.waitForExistence(timeout: 4), "Migration Search button should appear")
        app.buttons["Cancel"].firstMatch.tap()

        let detailCatsBtn = app.buttons["detail-categories-btn"]
        XCTAssertTrue(detailCatsBtn.waitForExistence(timeout: 4))
        detailCatsBtn.tap()

        let catRow = app.descendants(matching: .any)["assign-cat-row-Sci-Fi QA"].firstMatch
        XCTAssertTrue(catRow.waitForExistence(timeout: 4))
        catRow.tap()
        app.buttons["assign-cat-save-btn"].tap()

        // QA-08: Open Reader -> Verify Horizontal Swipe Turns Page & Mode Cycler Works
        let continueBtn = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Continue reading'")).firstMatch
        XCTAssertTrue(continueBtn.waitForExistence(timeout: 4))
        continueBtn.tap()

        let pageBadge = app.staticTexts["reader-page-indicator"].firstMatch
        XCTAssertTrue(pageBadge.waitForExistence(timeout: 4))
        let initialPageLabel = pageBadge.label

        // Default reading mode is Paged (RTL) + Page Curl: 70% center drag turns page like a book
        let startCoord = app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5))
        let endCoord = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        startCoord.press(forDuration: 0.05, thenDragTo: endCoord)

        let pageChanged = NSPredicate(format: "label != %@", initialPageLabel)
        expectation(for: pageChanged, evaluatedWith: pageBadge)
        waitForExpectations(timeout: 4)

        // Open Reader Settings sheet and cycle Page Transition + Page Navigation
        let readerSettings = app.buttons["reader-settings-btn"]
        XCTAssertTrue(readerSettings.waitForExistence(timeout: 3))
        readerSettings.tap()

        let transitionRow = app.buttons["reader-transition-row"].firstMatch
        XCTAssertTrue(transitionRow.waitForExistence(timeout: 4))
        transitionRow.tap()
        let slidePredicate = NSPredicate(format: "label CONTAINS[c] %@", "Slide")
        XCTAssertTrue(app.descendants(matching: .any).matching(slidePredicate).firstMatch.waitForExistence(timeout: 4))

        let navRow = app.buttons["reader-nav-row"].firstMatch
        XCTAssertTrue(navRow.waitForExistence(timeout: 4))
        navRow.tap()
        let swipeOnlyPredicate = NSPredicate(format: "label CONTAINS[c] %@", "Swipe Only")
        XCTAssertTrue(app.descendants(matching: .any).matching(swipeOnlyPredicate).firstMatch.waitForExistence(timeout: 4))

        // QA-10: Clear All Library Data -> Confirm Empty -> Restore Demo Library
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        let backReader = app.buttons["reader-back-btn"].firstMatch
        if !backReader.waitForExistence(timeout: 2) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        XCTAssertTrue(backReader.waitForExistence(timeout: 4))
        backReader.tap()

        let detailBack = app.buttons["detail-back-btn"].firstMatch
        XCTAssertTrue(detailBack.waitForExistence(timeout: 4))
        detailBack.tap()

        app.buttons["tab-settings"].tap()
        let storageRow = app.descendants(matching: .any)["settings-storage-row"].firstMatch
        XCTAssertTrue(storageRow.waitForExistence(timeout: 4))
        storageRow.tap()

        let clearBtn = app.buttons["clear-library-btn"].firstMatch
        XCTAssertTrue(clearBtn.waitForExistence(timeout: 4))
        clearBtn.tap()

        let confirmClear = app.buttons["Clear Library"].firstMatch
        XCTAssertTrue(confirmClear.waitForExistence(timeout: 4))
        confirmClear.tap()

        app.buttons["tab-library"].tap()
        XCTAssertTrue(app.staticTexts["No series in \"All\""].waitForExistence(timeout: 4), "Library should be empty after Clear All Library Data")

        // Restore demo library cleanly
        app.buttons["tab-settings"].tap()
        XCTAssertTrue(storageRow.waitForExistence(timeout: 4))
        storageRow.tap()
        let restoreBtn = app.buttons["restore-demo-btn"].firstMatch
        XCTAssertTrue(restoreBtn.waitForExistence(timeout: 4))
        restoreBtn.tap()
        app.buttons["tab-library"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["library-card-ashen-crown"].firstMatch.waitForExistence(timeout: 4))
    }

    @MainActor
    func testReaderCaughtUpScreenOnFinalChapter() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        app.buttons["tab-library"].tap()
        let moonlitCard = app.descendants(matching: .any)["library-card-moonlit-cafe"].firstMatch
        XCTAssertTrue(moonlitCard.waitForExistence(timeout: 4), "Moonlit Café card should exist")
        if !moonlitCard.isHittable {
            app.swipeUp()
        }
        moonlitCard.tap()

        let continueBtn = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Continue reading'")).firstMatch
        XCTAssertTrue(continueBtn.waitForExistence(timeout: 4))
        continueBtn.tap()

        let pageBadge = app.staticTexts["reader-page-indicator"].firstMatch
        XCTAssertTrue(pageBadge.waitForExistence(timeout: 4))

        // Moonlit Café is already on final page (20/20) of its final chapter (29/29); RTL swipe -> All Caught Up
        let startCoord = app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5))
        let endCoord = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        startCoord.press(forDuration: 0.05, thenDragTo: endCoord)

        let asciiBox = app.descendants(matching: .any)["reader-caughtup-ascii"].firstMatch
        XCTAssertTrue(asciiBox.waitForExistence(timeout: 5), "Caught Up ASCII animation box should appear on final chapter swipe")
        asciiBox.tap()

        let backToManga = app.buttons["reader-caughtup-back-btn"].firstMatch
        XCTAssertTrue(backToManga.waitForExistence(timeout: 4), "Caught Up back button should remain available")
        backToManga.tap()

        XCTAssertTrue(app.buttons["detail-back-btn"].firstMatch.waitForExistence(timeout: 4), "Tapping Back to Manga should return to detail screen")
    }

    @MainActor
    func testStorageTrackingAndUpdatesUI() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        // Home Updates feed sheet
        let updatesBtn = app.buttons["home-updates-btn"].firstMatch
        XCTAssertTrue(updatesBtn.waitForExistence(timeout: 5))
        updatesBtn.tap()
        XCTAssertTrue(app.buttons["updates-check-now-btn"].firstMatch.waitForExistence(timeout: 4))
        app.buttons["Done"].firstMatch.tap()

        // Home Trending Top 1-2-3 Podium & "See all" sheet
        let trendingSeeAll = app.buttons["home-trending-see-all-btn"].firstMatch
        for _ in 0..<3 {
            if trendingSeeAll.exists && trendingSeeAll.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(trendingSeeAll.waitForExistence(timeout: 4), "Trending See all button should exist on Home")
        XCTAssertTrue(app.descendants(matching: .any)["home-trending-rank-1"].firstMatch.waitForExistence(timeout: 4), "Top 1 Trending hero card should render")
        trendingSeeAll.tap()
        XCTAssertTrue(app.descendants(matching: .any)["trending-all-list"].firstMatch.waitForExistence(timeout: 4), "Trending full list sheet should open")
        app.buttons["Done"].firstMatch.tap()

        // Settings -> Library background refresh & notification toggles
        app.buttons["tab-settings"].tap()
        let libSettingsRow = app.descendants(matching: .any)["settings-library-row"].firstMatch
        XCTAssertTrue(libSettingsRow.waitForExistence(timeout: 4))
        libSettingsRow.tap()
        XCTAssertTrue(app.descendants(matching: .any)["settings-bg-refresh-toggle"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertTrue(app.descendants(matching: .any)["settings-notifications-toggle"].firstMatch.waitForExistence(timeout: 4))
        app.buttons["Done"].firstMatch.tap()

        // Settings -> Sync two-way WebDAV & iCloud/folder sync UI
        let syncRow = app.descendants(matching: .any)["settings-sync-row"].firstMatch
        XCTAssertTrue(syncRow.waitForExistence(timeout: 4))
        syncRow.tap()
        XCTAssertTrue(app.textFields["sync-webdav-url-input"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["sync-webdav-now-btn"].firstMatch.waitForExistence(timeout: 4))
        app.buttons["Done"].firstMatch.tap()

        // Settings -> Storage offline stats, cover cache & auto-delete toggle
        let storageRow = app.descendants(matching: .any)["settings-storage-row"].firstMatch
        XCTAssertTrue(storageRow.waitForExistence(timeout: 4))
        storageRow.tap()
        XCTAssertTrue(app.descendants(matching: .any)["settings-offline-storage-row"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertTrue(app.descendants(matching: .any)["settings-cover-cache-row"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertTrue(app.descendants(matching: .any)["settings-autodelete-toggle"].firstMatch.waitForExistence(timeout: 4))
        app.buttons["Done"].firstMatch.tap()

        // Settings -> Tracking interactive AniList / MAL OAuth + token UI
        let trackingRow = app.descendants(matching: .any)["settings-tracking-row"].firstMatch
        XCTAssertTrue(trackingRow.waitForExistence(timeout: 4))
        trackingRow.tap()
        XCTAssertTrue(app.buttons["tracker-oauth-anilist-btn"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["tracker-connect-anilist-btn"].firstMatch.waitForExistence(timeout: 4))
        app.buttons["Done"].firstMatch.tap()
    }
}
