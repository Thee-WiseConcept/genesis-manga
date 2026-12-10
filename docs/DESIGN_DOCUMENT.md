# Genesis: iOS Manga Reader, Application Design Document

**Status:** Draft v0.2 · **Date:** 2026-12-08 · **Platform:** iOS 18+ / iPadOS (Mac via "Designed for iPad" later)
**Distribution:** TestFlight / sideloading first (personal use), App Store later if it matures · **Price:** Free · **Team:** Solo
**Inspirations:** Tachimanga, Eclipse, Aidoku, Paperback, Mihon (Android)

> [!NOTE]
> "Genesis" is the working name. Decisions confirmed so far are listed in section 16. Items marked **[Verify]** came from community sources and need confirming during the Phase 0 spikes.

---

## 1. Vision & Goals

**One sentence:** A native, fast, privacy-first iOS manga reader that connects to many sources, knows your reading habits better than you do, and never loses your library.

| Goal | What success looks like |
|---|---|
| **Universal sources** | Read from extension repos, self-hosted servers (Suwayomi, Komga, Kavita, OPDS), and local files, all in one library |
| **Clean, modern, native UI** | Feels like a first-party Apple app. Covers are the hero and the UI stays out of the way |
| **Library you control** | Custom and smart libraries, flexible sorting and filtering, 18+ controls |
| **Insight & motivation** | Streaks, reading time per title, stats, goals, "you haven't read this in a while" nudges |
| **Never lose data** | Cloud sync, automatic backups, import from Tachimanga/Mihon with real conflict handling |

**Non-goals for v1:** hosting or distributing any manga content, a social network, Android version, anime.

---

## 2. Competitive Research Summary

| App | Source model | Backup format | Notable strengths | Gaps we can exploit |
|---|---|---|---|---|
| **Tachimanga** (iOS, closed source) | Runs Tachiyomi/Mihon-compatible extension repos (e.g. Keiyoushi). Their GitHub hosts a Tachidesk/Suwayomi server fork, which suggests they embed a JVM-based server **[Verify]** | `.tmb` = ZIP64 containing `meta.json` + `contents.zip` (`tachimanga.db` SQLite 3, `pref.json`, `prefs/*.plist`, `extensions/*.jar`). Also imports `.tachibk` | Huge source compatibility, Komga, local files | UI feels like an Android port, few stats, little insight |
| **Eclipse** (iOS) | Tachiyomi-compatible repos through native drivers/shared parsers **[Verify]**, plus Komga, OPDS, local | `.eclipsebk` = ZIP containing `manifest.json`, `snapshot.json`, and `activity-archive.json` (plain UTF-8 JSON; includes full reading stats & history) | Native iOS feel, iCloud sync, stats, no paywalls | Limited stats depth and discovery |
| **Aidoku** (iOS, open source) | WASM sources (`.aix` = ZIP with `main.wasm`, `source.json`, `filters.json`, `settings.json`), repos published as `index.min.json` | `.aib` | Clean sandboxed plugin model | Smaller source catalog, fewer "insight" features |
| **Paperback** (iOS) | TypeScript/JS sources compiled to bundles, repo manifest `versioning.json` | Own format | JS sandbox, which is App Store friendly | Ecosystem fragmentation between versions |
| **Mihon** (Android reference) | Kotlin APK extensions | `.tachibk` = gzip + Protobuf | Feature-complete reference (migration, trackers, categories) | Not on iOS |

**Key takeaways**
1. **Source compatibility drives adoption.** Users pick the app where their sources work. Tachiyomi-compatible repos have by far the biggest catalog.
2. **Backup interop is a must-have**, because users move between apps all the time. The Mihon `.tachibk` Protobuf schema is the de facto exchange format, and Tachimanga's `.tmb` matters for iOS switchers.
3. **Insight features (stats, streaks, smart home feed) are underserved.** This is the clearest gap we can own.

---

## 3. Critical Decisions (Read First)

### 3.1 Distribution & legal risk

> [!WARNING]
> Apps that aggregate third-party content can be rejected under App Store Guidelines **5.2 (Intellectual Property)** and **2.5.2 (downloading executable code)**. Tachimanga and Eclipse are on the App Store, but only because they **ship with no sources and no preconfigured repos**. Apple can change its stance at any time.

**Decided posture:** sideload / TestFlight first for personal use, while keeping the codebase App Store ready so a later submission is possible.
- Ship as a **content-neutral reader**: no bundled sources, no default repo URLs, no piracy-adjacent marketing or screenshots.
- Built-in first-party integrations are limited to legitimate channels: **local files, OPDS, Komga, Kavita, Suwayomi (self-hosted)**, and official public APIs where the terms allow it (e.g. MangaDex, **[Verify]** its API usage policy).
- Downloaded source logic runs **only as JavaScript in JavaScriptCore** (or an interpreted WASM sandbox). This is the most App Store tolerant way to run downloaded logic. No native code, no JIT.
- **Fallback channels:** TestFlight, AltStore PAL (EU, notarization only), and IPA sideloading.
- **Licensing:** If any code is reused from Aidoku (GPL) or similar projects, check license compatibility with App Store distribution. Mihon is Apache-2.0, so its backup `.proto` schema can be used as a reference.

### 3.2 The source runtime: the biggest architectural decision

| Option | Compatibility | Effort | App Store risk | Notes |
|---|---|---|---|---|
| **A. Native Tachiyomi extension execution** (embedded JVM / dex interpreter, Tachimanga-style) | ★★★★★ (1000+ sources) | Very High | High | Very large R&D. No JIT on iOS, so performance is a concern |
| **B. Own JS source spec on JavaScriptCore** | ★★ at first (own ecosystem) | Medium | Low–Medium | Full control. We would write the first sources or attract community authors |
| **C. Aidoku-compatible WASM runtime** (WasmKit, pure-Swift interpreter) | ★★★ (reuses existing Aidoku community sources) | Medium | Medium | Check source licenses. A ready-made catalog |
| **D. Suwayomi server bridge** (GraphQL client) | ★★★★★ via the user's own server | Low | Low | Requires the user to self-host on a PC/NAS. Source IDs match Tachiyomi IDs exactly, which helps backup import |
| **E. Komga / Kavita / OPDS / Local** | Own content | Low | None | Easy wins that are also App Store safe |

> [!IMPORTANT]
> **Recommendation:** Build a **Source Abstraction Layer** first, so the runtime is a plugin and not baked into the app. Ship **D + E + B** in the MVP (fast, low risk, and full Tachiyomi catalog for power users through Suwayomi). Add **C** in Phase 5. Keep **A** as a time-boxed research spike only. The decision can be revisited without rewriting the app.

**Tachiyomi ID aliasing (key to backup compatibility):** Tachiyomi/Mihon sources are identified by a 64-bit ID = first 8 bytes of `MD5("<name lowercased>/<lang>/<versionId>")` with the sign bit cleared. Each of our source manifests can declare `tachiyomiAliases: [ids]`, and the importer can also compute candidate IDs from `name + lang`. Then a Mihon or Tachimanga backup links to the equivalent source automatically, even though we don't run Kotlin extensions.

---

## 4. Personas & Core Journeys

| Persona | Description | Top needs |
|---|---|---|
| **The Binger** | Reads webtoons daily, 3–4 hours a day | Smooth vertical reader, auto-download, streaks |
| **The Collector** | 1,500+ titles across 20 sources | Smart libraries, bulk edit, migration, robust backups |
| **The Switcher** | Coming from Tachimanga or Mihon | Painless import, conflict handling, source mapping |
| **The Private Reader** | Reads 18+ titles but uses the phone around others | Blur/hide, Face ID lock, incognito, private library |

**Primary journey: first launch → reading**

```mermaid
flowchart LR
    A[First launch] --> B{"Coming from another app?"}
    B -- Yes --> C["Import backup (.tmb / .tachibk / native)"]
    C --> D["Source mapping and conflict review"]
    B -- No --> E["Add a source: repo URL, server, or local files"]
    D --> F[Home dashboard]
    E --> G["Browse or search"]
    G --> H["Manga details"]
    H --> I["Add to library"]
    H --> J[Reader]
    F --> J
    J --> K["Progress, session and stats recorded"]
    K --> F
```

---

## 5. Feature Specification

Priority: **P0** = MVP, **P1** = v1.0, **P2** = post-1.0. IDs are for the backlog/tracker.

### 5.1 Sources & Repositories
| ID | Feature | Pri |
|---|---|---|
| SRC-01 | Add/remove repositories by URL (index JSON) with trust warning on first add | P0 |
| SRC-02 | Install / update / uninstall sources, show version and changelog, flag NSFW sources | P0 |
| SRC-03 | Per-source settings (language, domain mirror, quality, login) with secrets stored in Keychain | P0 |
| SRC-04 | Global search across all installed sources (parallel, rate-limited, progressive results) | P0 |
| SRC-05 | Source filters UI generated from the source's filter schema | P0 |
| SRC-06 | Suwayomi server connection (GraphQL), Komga, Kavita, OPDS catalogs | P0 |
| SRC-07 | Local library: import CBZ/CBR/ZIP/EPUB/PDF/folders from Files, drag & drop on iPad | P0 |
| SRC-08 | Visible in-app WebView so the user can complete a site's browser check or log in themselves. Cookies are shared with that source | P1 |
| SRC-09 | Source health dashboard (error rate, latency, last success) | P1 |
| SRC-10 | Open a supported website URL from the Share Sheet → jump to that title in the app | P2 |
| SRC-11 | Search page main-source selector with **Popular** & **Latest** feeds plus a multi-facet **Filters** sheet (tags/genres, themes, publication status, upload date, recently added) | P0 |
| SRC-12 | Sources tab layout: **Local Manga** card under *Your Libraries*, **Repo Sources** (`Add` / `Manage` + filter), pinned **MAIN** source card (with language/version/runtime badges), and **Installed** list with one-tap Star-as-Main, WebView compass, and uninstall actions | P0 |

### 5.2 Library & Custom Libraries
| ID | Feature | Pri |
|---|---|---|
| LIB-01 | Add/remove titles, multi-select bulk actions (move, mark read, download, delete) | P0 |
| LIB-02 | **Custom libraries** (manual collections, a title can be in many) with icon/color and order | P0 |
| LIB-03 | **Smart libraries**: rule-based (e.g. *unread > 0 AND status = ongoing AND last read < 14 days*) | P1 |
| LIB-04 | Sort: title, last read, last updated, date added, unread count, total chapters, rating, time spent | P0 |
| LIB-05 | Filter: downloaded, unread, started, completed, tracker status, source, genre, content rating | P0 |
| LIB-06 | Display modes: compact grid, comfortable grid, list, cover-only. Per-library settings | P0 |
| LIB-07 | Badges: unread count, downloaded, language, source icon | P0 |
| LIB-08 | **Source migration**: move a title to another source, keeping progress, libraries and trackers | P1 |
| LIB-09 | Duplicate detection when adding (same title on another source) | P1 |
| LIB-10 | Personal notes, custom cover, custom title per entry | P2 |
| LIB-11 | Library header quick actions: dedicated **Create / Edit Categories** sheet (`folder-plus`) and **Sort** sheet (`sort-arrows`) | P0 |
| LIB-12 | Series Details: expandable description & tag chips, **Open in Web View**, **Scanlation / Translation Team** selector (plus an app-wide **"Auto-select best scanlation team"** ranking preference), and chapter sort/filter sheet | P0 |

### 5.3 Content Rating & Privacy (18+)
| ID | Feature | Pri |
|---|---|---|
| NSFW-01 | 18+ visibility setting with three modes: **Show / Blur / Hide** | P0 |
| NSFW-02 | Blur applies to **cover and title**. Long-press or tap to reveal, optionally Face ID gated | P0 |
| NSFW-03 | Detection is layered: source NSFW flag → title content rating (e.g. safe / suggestive / erotica / pornographic) → genre keywords → AniList `isAdult` → **user override per title** (always wins) | P0 |
| NSFW-04 | Hide NSFW sources from Browse and global search | P0 |
| NSFW-05 | 18+ titles excluded from widgets, Spotlight, notifications text, and shareable stats cards | P1 |
| NSFW-06 | App lock (Face ID / passcode), blur app in the app switcher | P1 |
| NSFW-07 | **Incognito mode** (no history, sessions or stats recorded) | P1 |
| NSFW-08 | **Private library** hidden behind Face ID | P2 |

### 5.4 Reader
| ID | Feature | Pri |
|---|---|---|
| RDR-01 | Modes: paged RTL / LTR, vertical paged, **webtoon continuous scroll** | P0 |
| RDR-02 | Per-series reader settings that remember the mode, with smart default from source/genre (manhwa → webtoon) | P0 |
| RDR-03 | Preloading (next N pages + next chapter), seamless chapter transitions | P0 |
| RDR-04 | Pinch zoom, double-tap zoom, customizable tap zones, scrubber with thumbnails | P0 |
| RDR-05 | Large-image handling: downsampling and tiling for very tall webtoon strips (memory-safe) | P0 |
| RDR-06 | iPad double-page spreads, auto-detect wide pages, landscape split | P1 |
| RDR-07 | Image tools: auto-crop borders, color/brightness filter, sepia/grayscale, pure black background | P1 |
| RDR-08 | Page bookmarks, save/share page, crop-and-share a panel | P1 |
| RDR-09 | Webtoon auto-scroll with speed control | P1 |
| RDR-10 | **On-device OCR + translation** of panels (Vision Live Text + Apple Translation framework) | P2 |
| RDR-11 | Image upscaling for low-res sources (Core ML model) | P2 |
| RDR-12 | Minimalist full-screen edge-to-edge reader: arrow-only back (`<`), **Open Chapter on Website** (`⋯` menu & Settings), automatic last-page memory (separate from manual page Bookmarks), no reading-mode bar on bottom HUD; tapping Settings dims the canvas with a blocking scrim and opens the Settings sheet (**Reading Mode** 8-option modal, **Rotation: Follow Device**, **Tap zones** toggle, **Side padding** `0%–25%` slider, **Background color**, **Crop borders**, **Autoscroll**) | P0 |

### 5.5 Home Dashboard
| ID | Section | Logic | Pri |
|---|---|---|---|
| HOME-01 | **Continue Reading** | In-progress chapters, ordered by last read. One tap resumes on the exact page | P0 |
| HOME-02 | **Updates** | New chapters for library titles since last visit, grouped by day | P0 |
| HOME-03 | **Streak & today** card | Current streak, today's minutes vs daily goal | P1 |
| HOME-04 | **Trending** | AniList trending manga (GraphQL `sort: TRENDING_DESC`) + "popular" lists from installed sources, matched to sources by title | P1 |
| HOME-05 | **Haven't read in a while** | Library titles with unread chapters and last read more than N days ago (configurable, default 30) | P1 |
| HOME-06 | **Recently added** | Newest library additions not yet started | P1 |
| HOME-07 | **Because you read X** | AniList recommendations/relations for top titles | P2 |
| HOME-08 | Customizable sections | Reorder and hide sections | P1 |

### 5.6 Stats, Streaks & Goals
| ID | Feature | Pri |
|---|---|---|
| STAT-01 | **Reading sessions** recorded with *active* time (pauses after 60 s idle or when the app is backgrounded) | P0 |
| STAT-02 | Totals: hours read, chapters, pages, titles started/completed, all-time and by period | P1 |
| STAT-03 | **Time per title** (shown on the details page and in a "Most read" ranking) | P1 |
| STAT-04 | **Streaks**: current/best, calendar heatmap. A day counts if it meets the user's minimum (default: 1 chapter or 5 min) | P1 |
| STAT-05 | Streak protection: 1 "freeze" per week (optional), correct local-day handling across time zones | P1 |
| STAT-06 | Breakdown charts (Swift Charts): by genre, source, time of day, day of week, reading mode | P1 |
| STAT-07 | Daily/weekly goals, milestone achievements | P2 |
| STAT-08 | **Year in Review** ("Wrapped") with shareable cards, 18+ excluded | P2 |

### 5.7 Downloads, Updates & Notifications
| ID | Feature | Pri |
|---|---|---|
| DL-01 | Download queue (background `URLSession`), pause/resume/reorder, Wi-Fi only option | P0 |
| DL-02 | Auto-download new chapters for chosen libraries, auto-delete after read | P1 |
| DL-03 | Storage manager (per-title size, clear cache), export chapter as CBZ | P1 |
| UPD-01 | Library update check: manual pull, on launch, and `BGAppRefreshTask` (best-effort, since iOS doesn't guarantee timing) | P0 |
| UPD-02 | Update rules: skip completed, only "Reading" library, per-source rate limits | P1 |
| UPD-03 | Local notifications for new chapters (grouped, 18+ text masked) | P1 |
| UPD-04 | Live Activity for large download batches | P2 |

### 5.8 Trackers
| ID | Feature | Pri |
|---|---|---|
| TRK-01 | AniList, MyAnimeList, Kitsu, MangaUpdates (OAuth via `ASWebAuthenticationSession`) | P1 |
| TRK-02 | Auto-update progress on chapter completion, two-way status/score sync | P1 |
| TRK-03 | Use tracker metadata for content rating, trending matching, recommendations | P1 |

### 5.9 Themes & Personalization
| ID | Feature | Pri |
|---|---|---|
| THM-01 | System Light / Dark, **OLED Black**, Paper (sepia) | P0 |
| THM-02 | Accent color presets + **"Cover color" mode** (UI tint from the current title's cover) | P1 |
| THM-03 | Reader themes separate from app theme | P0 |
| THM-04 | Alternate app icons | P1 |
| THM-05 | Custom theme builder, import/export themes as JSON | P2 |

### 5.10 Backup, Import & Sync
| ID | Feature | Pri |
|---|---|---|
| BAK-01 | Native backup create/restore (manual + scheduled automatic, keep last N) | P0 |
| BAK-02 | Backup destinations: Files/iCloud Drive, Google Drive, Dropbox, WebDAV | P1 |
| BAK-03 | **Import Mihon/Tachiyomi** `.tachibk` / `.proto.gz` (including forks, unknown fields ignored) | P0 |
| BAK-04 | **Import Tachimanga** `.tmb` (library, chapters, categories, trackers, per-title `MangaMeta`, plus `History` & daily `Stats` durations) | P0 |
| BAK-08 | **Import Eclipse** `.eclipsebk` (library, chapters, categories, per-chapter `chapterProgress`, `readerModes`/`readerZoom`, `komgaServer`, trackers, plus `activity` & `activity-archive.json` reading minutes/pages) | P0 |
| BAK-05 | **Conflict handling UI** (see section 8) with dry-run preview and undo | P0 |
| BAK-06 | Export to Mihon `.tachibk` (works with Tachimanga import too, interop both ways) | P1 |
| BAK-07 | Import Aidoku `.aib` / Paperback backups | P2 **[Verify formats]** |
| SYNC-01 | **iCloud sync** of library, progress, libraries, sessions, settings (CloudKit `CKSyncEngine`) | P1 |
| SYNC-02 | Sync status, last synced time, manual "sync now", conflict log | P1 |

### 5.11 Platform Integration (extra ideas)
| ID | Feature | Pri |
|---|---|---|
| PLT-01 | **Widgets**: Continue Reading, Streak, Updates (Home + Lock Screen) | P1 |
| PLT-02 | App Intents / Shortcuts / Siri ("Continue my manga") | P2 |
| PLT-03 | Spotlight indexing of library (non-NSFW) | P2 |
| PLT-04 | Handoff between iPhone and iPad mid-chapter | P2 |
| PLT-05 | Full accessibility: Dynamic Type, VoiceOver labels, Reduce Motion | P0 |

### 5.12 Additional features I recommend
These weren't in your list but are close to essential for this category:
- **Source migration** (LIB-08). Sources die often, and users expect to move titles with progress intact.
- **Trackers** (section 5.8). Most switchers already use AniList or MAL.
- **Downloads & offline reading** (section 5.7).
- **Incognito mode and app lock** (NSFW-06/07), which go naturally with the 18+ controls.
- **Chapter list tools:** filter by scanlator, hide duplicates, "mark previous as read", swipe actions.
- **Duplicate detection** when adding from a second source.
- **Year in Review**, goals and achievements to reinforce streaks.
- **On-device translation** of panels (RDR-10), a unique differentiator on iOS.
- **Widgets & Shortcuts**: cheap to build and good for retention.

---

## 6. System Architecture

### 6.1 Tech stack
| Layer | Choice | Why |
|---|---|---|
| Language | Swift 6 (strict concurrency) | Safety, modern async/await |
| UI | SwiftUI (app shell, lists, settings) + **UIKit for the reader** (`UICollectionView` with a custom layout) | SwiftUI for velocity. UIKit for precise scroll/zoom performance on huge image sequences |
| Min OS | iOS 18 (recommended) | `CKSyncEngine`, Observation, Translation framework, modern SwiftUI. Standard components adopt the current system look (Liquid Glass on iOS 26+) automatically |
| Database | **SQLite via GRDB** | Complex queries (smart libraries, stats), FTS5 search, explicit migrations, fast bulk import. More predictable than SwiftData at 1M+ chapter rows |
| Images | Nuke (pipeline + disk cache + downsampling) | Proven, fast, handles progressive decode |
| HTML parsing (for JS sources) | SwiftSoup, exposed to JS as a native bridge | Faster than parsing in JS |
| JS runtime | JavaScriptCore (`JSContext`, no JIT) | Built into iOS and the most App Store tolerant |
| WASM runtime (Phase 5) | WasmKit (pure Swift interpreter) | No JIT needed, sandboxed |
| Protobuf | swift-protobuf | Mihon `.tachibk` import/export |
| ZIP | ZIPFoundation | `.tmb`, CBZ, native backups |
| Sync | CloudKit `CKSyncEngine` (private DB) | Free for users, no server to run, private |
| Charts | Swift Charts | Native stats visuals |
| Project | Xcode + Swift Package modules, Tuist or XcodeGen (optional) | Modular builds, faster tests |

### 6.2 Module map

```mermaid
flowchart TD
    subgraph App["App Shell (SwiftUI)"]
        Home[Home]
        Library[Library]
        Browse["Browse and Search"]
        Reader["Reader (UIKit)"]
        Stats[Stats]
        Settings["Settings, Backup, Import"]
    end

    subgraph Core["Core Services"]
        Domain["Domain Models and Use Cases"]
        Persist["Persistence (GRDB / SQLite)"]
        SourceKit["SourceKit: Source Abstraction Layer"]
        Images["Image Pipeline (Nuke)"]
        Downloads["Download Manager"]
        StatsEngine["Session and Stats Engine"]
        Backup["Backup and Import (Native, Mihon, Tachimanga)"]
        Sync["Sync Engine (CKSyncEngine)"]
        Trackers["Trackers (AniList, MAL, Kitsu, MU)"]
        Net["Networking: rate limits, cookies, WebView auth"]
    end

    subgraph Runtimes["Source Runtimes"]
        JS["JavaScriptCore runtime"]
        WASM["WASM runtime (Phase 5)"]
        Suwa["Suwayomi GraphQL bridge"]
        Komga["Komga / Kavita / OPDS"]
        Local["Local files"]
    end

    App --> Domain
    Domain --> Persist
    Domain --> SourceKit
    Domain --> StatsEngine
    Domain --> Backup
    Domain --> Sync
    Domain --> Trackers
    Reader --> Images
    Downloads --> Images
    SourceKit --> JS
    SourceKit --> WASM
    SourceKit --> Suwa
    SourceKit --> Komga
    SourceKit --> Local
    JS --> Net
    Suwa --> Net
    Sync --> Persist
    Backup --> Persist
```

### 6.3 Source Abstraction Layer (SourceKit)

Every runtime implements one Swift protocol, so the rest of the app never knows where content comes from:

```swift
protocol MangaSource: Sendable {
    var descriptor: SourceDescriptor { get }          // id, name, lang, version, isNSFW, tachiyomiAliases
    func popular(page: Int) async throws -> MangaPage
    func latest(page: Int) async throws -> MangaPage
    func search(_ query: String, filters: [FilterValue], page: Int) async throws -> MangaPage
    func details(for manga: SourceManga) async throws -> SourceMangaDetails
    func chapters(for manga: SourceManga) async throws -> [SourceChapter]
    func pages(for chapter: SourceChapter) async throws -> [PageRef]
    func imageRequest(for page: PageRef) async throws -> URLRequest   // headers/referer per source
    func filters() -> [FilterDefinition]
    func settings() -> [SettingDefinition]
}
```

**JS source package (own spec, v1)**
- `manifest.json`: `id`, `name`, `version`, `lang`, `nsfw`, `baseUrls`, **`allowedHosts`** (network allowlist), `tachiyomiAliases`, `minAppVersion`
- `source.js`: implements the functions above
- Host bridges: `fetch` (native `URLSession` with per-source rate limiting and cookie jar), `html` (SwiftSoup), `crypto`, `kv` (per-source storage). No filesystem access, and no network outside `allowedHosts`.
- Repo index: `index.json` with package URL, **SHA-256 checksum** (verified before install), version, NSFW flag.

### 6.4 Concurrency & networking rules
- Per-source token-bucket rate limiter (default 2 req/s, manifest-overridable) to avoid getting users IP-banned.
- Global search fans out with a concurrency cap (e.g. 5 sources at a time) and streams results as they arrive.
- All source calls have timeouts and typed errors (`network`, `parse`, `authRequired`, `browserCheckRequired`, `rateLimited`). The UI maps each one to a specific recovery action.

---

## 7. Data Model

**Principle:** keep **catalog data** (refetchable from sources) separate from **user data** (progress, libraries, sessions, settings). Only user data is synced and backed up, which keeps sync small and imports clean.

```mermaid
erDiagram
    REPO ||--o{ SOURCE : provides
    SOURCE ||--o{ MANGA : hosts
    MANGA ||--o{ CHAPTER : has
    CHAPTER ||--o| CHAPTER_STATE : "user progress"
    MANGA ||--o{ LIBRARY_ENTRY : "listed in"
    LIBRARY ||--o{ LIBRARY_ENTRY : contains
    MANGA ||--o{ READING_SESSION : "time spent"
    CHAPTER ||--o{ READING_SESSION : "read during"
    MANGA ||--o{ TRACK_BINDING : "synced to"
    CHAPTER ||--o| DOWNLOAD : "offline copy"

    MANGA {
        uuid id
        string sourceId
        string url
        string title
        string contentRating
        bool nsfwOverride
        bool inLibrary
        datetime dateAdded
    }
    CHAPTER {
        uuid id
        uuid mangaId
        string url
        float number
        string scanlator
        datetime uploadedAt
    }
    CHAPTER_STATE {
        uuid chapterId
        bool read
        bool bookmarked
        int lastPageRead
        datetime readAt
        datetime updatedAt
    }
    LIBRARY {
        uuid id
        string name
        string kind
        json smartRules
        int sortOrder
        bool isPrivate
    }
    READING_SESSION {
        uuid id
        uuid mangaId
        uuid chapterId
        datetime startedAt
        int activeSeconds
        int pagesRead
        date localDay
        string origin
    }
```

**Identity rules**
- **Manga natural key** = `(sourceId, url)`. **Chapter natural key** = `(mangaId, url)`. UUIDs are for sync. Natural keys are for import matching.
- `READING_SESSION` is **append-only** (`origin` = `live` | `imported`). Stats are always derived from sessions plus daily rollup tables (rebuildable, not synced). Merging sessions from any device or backup is then a simple union by UUID with no double counting.
- Deletes create **tombstones** for sync.

---

## 8. Backup, Import & Conflict Handling

### 8.1 Supported formats
| Format | Direction | Structure | Notes |
|---|---|---|---|
| **Native** `.genesisbk` | Import + Export | ZIP: `manifest.json` (format version, app version, device, counts, checksums) + `data.pb` (Protobuf, superset of the Mihon schema) + optional `settings.json` | Schema versioned with forward-compatible fields |
| **Mihon / Tachiyomi** `.tachibk`, `.proto.gz` | Import + Export (P1) | gzip + Protobuf: `Backup { backupManga, backupCategories, backupSources, backupPreferences, backupSourcePreferences, backupExtensionRepo }`. `BackupManga` includes chapters, categories, tracking and `history { url, lastRead, readDuration }` | Fork-specific fields are ignored safely |
| **Tachimanga** `.tmb` | Import | Nested ZIP64 → `meta.json` (backup `version`, `checksum`, timestamps) + `contents.zip` → `tachimanga.db` (SQLite 3 tables: `Manga`, `Chapter`, `Category`, `CategoryManga`, `CategoryMeta`, `History` with `read_duration`, daily `Stats` with `day`/`manga_id`/`read_duration`, `Source`, `Extension`, `Repo`, `TrackRecord`, `MangaMeta`), `pref.json`, `prefs/*.plist` | Read `tachimanga.db` via GRDB runtime column introspection. `extensions/*.jar` are ignored safely |
| **Eclipse** `.eclipsebk` | Import | ZIP → `manifest.json` (`format: "eclipse"`, `version: 1`) + `snapshot.json` (`titles`, `chapters`, `categories`, `libraryEntries`, `progress` with `chapterProgress` map & `totalReadingMinutes`, `activity`, `sourceRepos`, `sourceConnectors`, `mainSourceId`, `komgaServer`, `readerModes`, `readerZoom`, `tracks`, `syncMetadata.tombstones`) + `activity-archive.json` (daily `pagesRead`, `chaptersCompleted`, `minutesRead`) | Stream/selectively decode `snapshot.json` (can exceed 65 MB uncompressed), skipping unused extension catalog arrays (`sourcePackages`, `sourceExtensions`, `sourceRuntimeHealth`, `trending`) to keep iOS memory low |

> [!NOTE]
> **Verified backup schemas:** Both `.tmb` (v565) and `.eclipsebk` (v1) schemas above are verified against real user backups. Genesis can import both back-to-back into a single library—matching series by 64-bit Tachiyomi source ID and normalized URL/title, keeping the furthest chapter/page progress, and deduplicating daily reading stats (`Stats.day` and `activity-archive.date`) without double-counting.

### 8.2 Import pipeline

```mermaid
flowchart TD
    A["User picks file (Files, AirDrop, Share Sheet, drag and drop)"] --> B[Detect format by magic bytes and extension]
    B --> C["Parse to a neutral ImportBundle"]
    C --> D["Resolve sources: native id, Tachiyomi alias, name+lang hash"]
    D --> E["Diff against current library (natural keys + fuzzy title match)"]
    E --> F["Dry-run preview: X new, Y merged, Z conflicts, W unlinked sources"]
    F --> G{"User chooses strategy"}
    G --> H["Automatic safety backup of current library"]
    H --> I["Apply in one database transaction"]
    I --> J["Import report + Undo button (restores the safety backup)"]
    J --> K["Background: refresh metadata and chapter lists for imported titles"]
```

### 8.3 Strategies
| Strategy | Behavior |
|---|---|
| **Smart Merge** (default) | Field-level rules below. Only real conflicts are shown for review |
| **Keep Mine** | Add only titles/libraries that don't exist yet. Never change existing data |
| **Prefer Backup** | Backup values overwrite local values where they differ |
| **Replace Everything** | Wipe and restore (requires confirmation, a safety backup is always made first) |
| **Review Each** | Step through every conflict with side-by-side cards |

### 8.4 Field-level Smart Merge rules
| Data | Rule |
|---|---|
| Chapter `read` | Read if either side is read |
| `lastPageRead` | Take the side with the newer `readAt`. Without timestamps, take the higher page |
| Bookmarks | Union |
| History / `readDuration` | Union by chapter. Keep the latest `lastRead`. Duration = **max**, never sum (re-importing must not inflate stats) |
| Imported reading time → stats | Converted to `origin = imported` sessions with **deterministic IDs** (hash of backup + chapter), so importing twice is a no-op |
| Libraries / categories | Match by normalized name (case/whitespace-insensitive). Union memberships. New ones appended after local order |
| `dateAdded` | Earliest |
| Metadata (title, cover, description) | Keep local, fill blanks from backup. Refresh from source afterwards |
| Tracker bindings | Same remote ID → keep higher progress. Different remote IDs → **conflict** |
| App preferences | Not imported unless the user opts in |
| **Unknown source** | Import as an **"Unlinked"** title (progress kept) with a "Migrate to…" suggestion |

**Conflict types surfaced to the user:** duplicate title on different sources, tracker mismatch, a library name that collides with a smart library, progress regression (backup is *behind* local by more than 5 chapters), and unresolved sources.

**Guarantees:** the import is **idempotent** (same file twice = zero changes), **atomic** (all or nothing), and **undoable**.

---

## 9. Cloud Sync Design

- **Engine:** `CKSyncEngine` with the user's **private CloudKit database**. Works offline-first and pushes changes in batches.
- **Synced:** manga (user fields only), chapter states, libraries + entries, sessions, tracker bindings, settings, tombstones. **Not synced:** catalog caches, images, downloads, daily rollups (rebuilt locally).
- **Conflict rules:** the same field rules as Smart Merge (section 8.4). Sync and import share **one merge engine**, so behavior is identical and tested once.
- **Clock safety:** per-field `updatedAt` plus a device ID tiebreaker. Never trust the device clock blindly: CloudKit server modification time is the final tiebreaker.
- **File-based alternatives** (Google Drive, Dropbox, WebDAV) are offered for **backups**, not live sync, in v1. A custom sync server is a possible P2 item.

```mermaid
sequenceDiagram
    participant iPhone
    participant CloudKit
    participant iPad
    iPhone->>iPhone: Read ch.42 (local DB write + pending change)
    iPhone->>CloudKit: Push ChapterState and Session records
    CloudKit-->>iPad: Push notification (silent)
    iPad->>CloudKit: Fetch changes
    iPad->>iPad: Merge engine applies field rules
    iPad->>iPad: Continue Reading shows ch.42 p.17
```

---

## 10. Stats & Streak Engine

- **Session lifecycle:** starts on the first page view; active time accumulates while pages turn or scroll; pauses after 60 s idle, when backgrounded, or when the screen locks; ends on chapter exit. Sessions under 10 s are discarded.
- **Local day:** stored at session time (`localDay`), so travelling across time zones never breaks or double-counts a streak.
- **Streak rule:** a day qualifies when total active time ≥ the threshold *or* at least one chapter was completed (user-configurable). Optional weekly freeze.
- **Rollups:** `daily_stats(localDay, mangaId, seconds, pages, chapters)` maintained incrementally and fully rebuildable from sessions.
- **Incognito:** no sessions are written at all.
- **Imported history:** counts toward totals and per-title time. Whether it counts toward historical streaks is a setting (default: yes, if timestamps exist).

---

## 11. UI / UX Design

### 11.1 Art direction (derived from your "clean modern" brief)
- **Concept:** *A tankōbon shelf at night.* The covers bring all the color, and the furniture is quiet, precise, and out of the way.
- **Target qualities:** cover-forward · calm · tactile. **Avoid:** neon/glass "gamer" UI, purple-to-blue gradients, dashboards made of identical stat cards.
- **Type:** **SF Pro** for UI (Dynamic Type, native feel, and automatic CJK fallback for Japanese/Korean/Chinese titles, which matters a lot here), plus **SF Pro Expanded** width for large numerals in stats and streaks. No licensing cost and one coherent voice.
- **Color:** neutral system backgrounds tinted very slightly warm. One accent (user-selectable) or **cover-derived accent** on details and reader chrome.
- **Signature details:**
  1. **Screentone:** a halftone dot pattern (from manga printing) used as the actual material of the streak heatmap and empty states, with one dot pitch across the app.
  2. **Cover-to-reader continuity:** the cover zooms from the grid into the details header and then into the reader (matched geometry), so the user always knows where they came from.
- **Motion:** paper-weight and quick. Chrome fades and slides with no bounce, springs only for direct manipulation (drag, pinch), every tap gets immediate press feedback, and Reduce Motion swaps movement for crossfades.
- A `DESIGN.md` with exact tokens (type scale, spacing, radii, colors per theme, motion durations) gets created in Phase 0 and becomes the single source of UI values.

### 11.2 Navigation
Tab bar (5 tabs): **Home · Library · Browse · Updates · More**. Stats live behind a prominent card on Home and in More. On iPad this becomes a sidebar with Library collections listed inline.

### 11.3 Key screens
| Screen | Leading element | Notes |
|---|---|---|
| Home | Continue Reading carousel (large covers, progress ring) | Sections reorderable, skeleton loaders that match the final layout |
| Library | Cover grid | Library switcher as a horizontal segmented strip; sort/filter sheet; multi-select toolbar |
| Manga details | Cover + blurred cover backdrop | Big "Continue ch. X" button, chapter list with swipe actions, time-spent stat, tracker chips |
| Reader | The page | Chrome hidden by default, tap center to show, bottom scrubber, quick settings sheet |
| Browse | Installed sources list + global search field | Repos and source settings one level deeper |
| Stats | Screentone streak heatmap | Then totals, per-title ranking, charts |
| Import review | Summary counts | Conflict cards side by side, "Apply" disabled until unresolved items are decided or defaulted |

### 11.4 States checklist (every async screen)
Loading (skeleton) · empty (with the next action, e.g. "Add a source") · error (specific reason + retry) · offline (show downloaded content) · partial (some sources failed in global search).

---

## 12. Non-Functional Requirements

| Area | Target |
|---|---|
| Cold launch → library visible | < 1.0 s on iPhone 13 with a 2,000-title library |
| Library scroll | 120 fps on ProMotion, no dropped frames with 5,000 titles |
| Reader | Next page always preloaded. Memory < 400 MB on long webtoon chapters |
| Import | 2,000-title Mihon backup parsed + previewed in < 10 s |
| Database | Handles 1M+ chapter rows. All queries used by lists are indexed |
| Privacy | No analytics by default (opt-in crash reporting only). Credentials in Keychain. Everything stays on device or in the user's own iCloud |
| Security | Repo package checksums, per-source network allowlist, no remote native code |
| Accessibility | Dynamic Type to XXXL in UI, VoiceOver for all UI controls, contrast ≥ 4.5:1, Reduce Motion support |
| Localization | English first. Strings catalog ready. CJK titles render correctly everywhere |

---

## 13. Testing Strategy
- **Unit:** merge engine (property-based tests: idempotence, no data loss, determinism), streak/day logic across time zones and DST, smart library rule evaluation.
- **Golden-file tests:** real `.tachibk` and `.tmb` fixtures → expected `ImportBundle` snapshots.
- **Source contract tests:** each runtime runs the same conformance suite against recorded HTTP fixtures.
- **UI:** snapshot tests per theme, Dynamic Type sizes, and XCUITest for core journeys (import, read, resume).
- **Performance:** XCTest metrics for launch, library scroll, import, and memory during webtoon reading.
- **Beta:** TestFlight with a "send diagnostics" export (anonymized logs, no library contents unless the user chooses).

---

## 14. Roadmap

Estimates assume **one full-time developer**. Divide roughly by team size, minus coordination overhead.

```mermaid
flowchart LR
    P0["Phase 0: Foundations and spikes (3 wks)"] --> P1["Phase 1: MVP, read anything (8 wks)"]
    P1 --> P2["Phase 2: Make it mine (5 wks)"]
    P2 --> P3["Phase 3: Insights (4 wks)"]
    P3 --> P4["Phase 4: Never lose it (5 wks)"]
    P4 --> P5["Phase 5: Everywhere (5 wks)"]
    P5 --> R["v1.0 release"]
    R --> P6["Phase 6: Delighters (ongoing)"]
```

| Phase | Scope | Exit criteria |
|---|---|---|
| **0. Foundations & spikes** | Repo, modules, CI, GRDB schema v1, `DESIGN.md`. **Spikes:** `.tmb` analysis, JSC vs WasmKit prototype, webtoon reader memory prototype, App Store posture review | Decisions in section 3 locked. Reader prototype scrolls a 200-image webtoon under the memory target |
| **1. MVP: read anything** | SourceKit + JS runtime v1, Suwayomi bridge, OPDS/Komga, local files, browse/search, details, reader (paged + webtoon), library + manual libraries, history, Continue Reading, OLED/dark/light themes | Dogfood daily on your own library |
| **2. Make it mine** | Sort/filter/display options, smart libraries, 18+ Show/Blur/Hide + overrides, downloads, update checks + notifications, per-series reader settings, App lock | Library of 1,000+ titles is fully manageable |
| **3. Insights** | Session engine, stats screens, streaks + heatmap, goals, Home sections (Updates, Trending, Haven't read in a while), widgets | Stats match manual timing within 5% |
| **4. Never lose it** | Native backup + auto backups, Mihon import/export, Tachimanga import, conflict UI, undo, cloud backup destinations | Golden tests pass. Re-import is a no-op. Undo is verified |
| **5. Everywhere** | CloudKit sync, trackers, source migration, iPad layout polish, WASM runtime (if chosen), TestFlight public beta | Two devices stay consistent through offline edits on both |
| **6. Delighters** | Year in Review, OCR translation, Shortcuts/Spotlight, Live Activities, theme builder, upscaling | Driven by beta feedback |

---

## 15. Risks & Mitigations
| Risk | Impact | Mitigation |
|---|---|---|
| App Store rejection | High | Content-neutral shipping, legit built-in integrations, JS-only downloaded logic, TestFlight/AltStore PAL fallback |
| Source catalog too small at launch | High | Suwayomi bridge on day one, Tachiyomi aliasing, publish a clear JS source SDK + template repo |
| `.tmb` format changes or is undocumented | Medium | Runtime schema introspection, version-specific adapters, golden fixtures, clear error report if unsupported |
| Sites block scraping / add browser checks | Medium | Rate limiting, visible WebView for the user to complete checks, per-source health status |
| Memory crashes on huge webtoon images | Medium | Downsampling, tiling, strict preload window, Phase 0 prototype |
| Background update limits on iOS | Medium | Update on launch + pull-to-refresh, optional Suwayomi server-side updates |
| Sync conflicts corrupt progress | High | One shared, property-tested merge engine, append-only sessions, tombstones, safety backups |
| Scope creep | High | P0/P1/P2 discipline. Phase exit criteria are gates |

---

## 16. Decisions Log
| # | Topic | Decision (2026-12-08) |
|---|---|---|
| 1 | Name | **Genesis** (working name) |
| 2 | Distribution | **TestFlight / sideloading first**, mainly for personal use. App Store later if it matures |
| 3 | Source runtime | **Approved:** Suwayomi bridge + own JS spec + Komga/OPDS/local now, Aidoku-compatible WASM later, native Tachiyomi as a research spike only |
| 4 | Minimum iOS | **iOS 18** |
| 5 | Monetization | **Free.** Open source planned but not final, so avoid copying GPL code until that's decided |
| 6 | Team | **Solo** |
| 7 | Mac app | Open: "Designed for iPad" on Apple Silicon Macs for now |
| 8 | Build stack | **Pure Swift** (SwiftUI + UIKit/GRDB) compiled via **GitHub Actions macOS runners** (no local Mac required) |
| 9 | Sideloading & signing | **Free Apple ID sideloading** first on **iPhone 13 Pro** (7-day re-sign via Sideloadly / SideStore; paid developer team later for CloudKit & TestFlight) |

---

## Appendix A: Reference Material
- Mihon backup Protobuf models (Apache-2.0): `mihon/app/src/main/java/eu/kanade/tachiyomi/data/backup/models/` on GitHub
- Tachimanga backup docs: tachimanga.app (Backup & Restore)
- Backup converters: `getBoolean/manga_backup_converter` (CLI, many formats), `Janlery/MANGA-TENSEI` (browser-based, sql.js + protobufjs)
- Aidoku source format and repo layout: aidoku.app docs, `Aidoku/aidoku-rs`
- Suwayomi-Server GraphQL API: `Suwayomi/Suwayomi-Server`
- AniList GraphQL API (trending, recommendations, `isAdult`)
- Apple: App Store Review Guidelines 2.5.2, 4.7, 5.2. `CKSyncEngine`, `BGTaskScheduler`, WidgetKit, Translation framework docs
