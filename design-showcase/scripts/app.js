/*
 * Genesis v4 — Full-Screen Minimalist Reader, Dimmed Settings & Mode Modals,
 * Series Web View + Scanlation Team Picker, Library Category/Sort Sheets,
 * and Main-Source Popular/Latest + Advanced Multi-Facet Search Filters.
 *
 * Supported query parameters:
 *   ?theme=crimson|midnight|tide|daylight|newsprint
 *   &screen=home|library|browse|stats|more|details|reader
 *   &subtab=search|sources
 *   &nsfw=blur|show|hide
 *   &libview=cards|grid
 *   &readerSheet=settings|mode|more
 *   &chapterSheet=open
 *   &filterSheet=open
 *   &catSheet=open
 *   &sortSheet=open
 *   &import=open
 *   &solo=1
 */
(function () {
  "use strict";

  const THEMES = [
    { id: "crimson", name: "Crimson", bg: "#000000", accent: "#d93648", note: "OLED black & rose crimson" },
    { id: "midnight", name: "Midnight", bg: "#0b0c10", accent: "#5865f2", note: "Obsidian & electric indigo" },
    { id: "tide", name: "Tide", bg: "#061012", accent: "#2dd4bf", note: "Abyssal teal & seafoam" },
    { id: "daylight", name: "Daylight", bg: "#f2f2f7", accent: "#c92639", note: "Frosted gallery white" },
    { id: "newsprint", name: "Paper", bg: "#efe8d8", accent: "#2b4c7e", note: "Warm paper & indigo nib" },
  ];

  const READING_MODES = [
    { id: "default", label: "Default", sub: "Paged (right to left)" },
    { id: "paged-ltr", label: "Paged (left to right)" },
    { id: "paged-rtl", label: "Paged (right to left)" },
    { id: "paged-vert", label: "Paged (vertical)" },
    { id: "cont-ltr", label: "Continuous (left to right)" },
    { id: "cont-rtl", label: "Continuous (right to left)" },
    { id: "cont-vert", label: "Continuous (vertical)" },
    { id: "webtoon", label: "Webtoon" },
  ];

  const SCANLATION_TEAMS = [
    { id: "auto", label: "Auto (Best Available)", note: "Ranks verified groups & completeness automatically" },
    { id: "all", label: "All Teams", note: "Show every release side-by-side" },
    { id: "CinderScans", label: "CinderScans", note: "High-res · Complete Ch. 1–54" },
    { id: "AshTranslators", label: "AshTranslators", note: "Fast release · Ch. 30–54" },
    { id: "ShadowMTL", label: "ShadowMTL", note: "Machine-assisted · Ch. 45–54" },
  ];

  const MANGA = [
    {
      id: "ashen-crown",
      title: "Ashen Crown",
      chapterTitle: "The Third Watch",
      author: "K. MORIKAWA",
      authorNormal: "K. Morikawa",
      cover: "assets/covers/ashen-crown.jpg",
      source: "Suwayomi · MangaDex",
      sourceKey: "MangaDex",
      siteUrl: "mangadex.org/title/ashen-crown",
      status: "Ongoing",
      genres: ["Dark Fantasy", "Action"],
      themes: ["Post-Apocalyptic", "Knights"],
      uploadBucket: "Today",
      recentlyAddedDays: 2,
      nsfw: false,
      inLibrary: true,
      libraries: ["Reading", "Ongoing"],
      readCh: 47,
      currentCh: 48,
      currentPage: 16,
      totalPages: 24,
      totalCh: 54,
      unread: 7,
      downloaded: true,
      hours: 31.4,
      lastReadDays: 0,
      lastReadLabel: "2h ago",
      trendingRank: 1,
      tracker: "AniList · Ch. 47",
      bestTeam: "CinderScans",
      synopsis: "An exiled royal guard carries the shattered silver crown across ash-choked provinces to bind the last cinder shrines before winter falls over the capital.",
    },
    {
      id: "tidebound",
      title: "Tidebound",
      chapterTitle: "Low Water Signal",
      author: "SEO HA-RIN",
      authorNormal: "Seo Ha-rin",
      cover: "assets/covers/tidebound.jpg",
      source: "Genesis JS · HarborScans",
      sourceKey: "HarborScans",
      siteUrl: "harborscans.example/series/tidebound",
      status: "Ongoing",
      genres: ["Mystery", "Drama"],
      themes: ["Maritime"],
      uploadBucket: "Today",
      recentlyAddedDays: 5,
      nsfw: false,
      inLibrary: true,
      libraries: ["Reading", "Webtoons", "Ongoing"],
      readCh: 81,
      currentCh: 82,
      currentPage: 19,
      totalPages: 34,
      totalCh: 85,
      unread: 4,
      downloaded: true,
      hours: 26.8,
      lastReadDays: 1,
      lastReadLabel: "Yesterday",
      trendingRank: 2,
      tracker: "AniList · Ch. 81",
      bestTeam: "HarborOfficial",
      synopsis: "Every storm tide brings wreckage from vessels that have not yet sailed. A lighthouse keeper's daughter maps warnings hidden in the fog.",
    },
    {
      id: "neon-ronin",
      title: "Neon Ronin",
      chapterTitle: "Ghost Substation",
      author: "R. TAKAHASHI",
      authorNormal: "R. Takahashi",
      cover: "assets/covers/neon-ronin.jpg",
      source: "Suwayomi · Keiyoushi",
      sourceKey: "MangaDex",
      siteUrl: "mangadex.org/title/neon-ronin",
      status: "Ongoing",
      genres: ["Cyberpunk", "Action"],
      themes: ["Noir"],
      uploadBucket: "Last 7 days",
      recentlyAddedDays: 9,
      nsfw: true,
      inLibrary: true,
      libraries: ["Reading", "Ongoing"],
      readCh: 30,
      currentCh: 31,
      currentPage: 8,
      totalPages: 24,
      totalCh: 36,
      unread: 6,
      downloaded: false,
      hours: 14.2,
      lastReadDays: 2,
      lastReadLabel: "2d ago",
      trendingRank: null,
      tracker: "MAL · Ch. 30",
      bestTeam: "WardNineTL",
      synopsis: "In rain-flooded Ward 9, a courier with an illegal high-frequency blade hunts the syndicate that erased his clan's neural ledger.",
    },
    {
      id: "moonlit-cafe",
      title: "Moonlit Café",
      chapterTitle: "Cinnamon Toast",
      author: "N. HOSHINO",
      authorNormal: "N. Hoshino",
      cover: "assets/covers/moonlit-cafe.svg",
      source: "Local Files · CBZ",
      sourceKey: "Komga NAS",
      siteUrl: "komga.local/series/moonlit-cafe",
      status: "Ongoing",
      genres: ["Slice of Life", "Romance"],
      themes: ["Cozy"],
      uploadBucket: "Last 7 days",
      recentlyAddedDays: 12,
      nsfw: false,
      inLibrary: true,
      libraries: ["Cozy", "Reading"],
      readCh: 29,
      currentCh: 29,
      currentPage: 20,
      totalPages: 20,
      totalCh: 29,
      unread: 0,
      downloaded: true,
      hours: 11.5,
      lastReadDays: 3,
      lastReadLabel: "3d ago",
      trendingRank: 4,
      tracker: "AniList · Caught up",
      bestTeam: "Volume Rip",
      synopsis: "An after-midnight espresso counter on a quiet tram line serves insomniacs, night-shift bakers, and stray familiars.",
    },
    {
      id: "skyforge",
      title: "Skyforge",
      chapterTitle: "Turbine Graveyard",
      author: "M. VANCE & ITO",
      authorNormal: "M. Vance & Ito",
      cover: "assets/covers/skyforge.svg",
      source: "Suwayomi · MangaDex",
      sourceKey: "MangaDex",
      siteUrl: "mangadex.org/title/skyforge",
      status: "Ongoing",
      genres: ["Adventure", "Action"],
      themes: ["Post-Apocalyptic"],
      uploadBucket: "Last 30 days",
      recentlyAddedDays: 20,
      nsfw: false,
      inLibrary: true,
      libraries: ["Reading", "Ongoing"],
      readCh: 109,
      currentCh: 110,
      currentPage: 1,
      totalPages: 22,
      totalCh: 118,
      unread: 9,
      downloaded: true,
      hours: 24.0,
      lastReadDays: 35,
      lastReadLabel: "35d ago",
      trendingRank: null,
      tracker: "AniList · Ch. 109",
      bestTeam: "BrassWorks",
      synopsis: "Apprentice hull-wrights aboard a brass dreadnought salvage pre-collapse turbines drifting above the thermal cloud sea.",
    },
    {
      id: "starfall-academy",
      title: "Starfall Academy",
      chapterTitle: "Northern Astrolabe",
      author: "L. MIN-SEO",
      authorNormal: "L. Min-seo",
      cover: "assets/covers/starfall-academy.svg",
      source: "Genesis JS · HarborScans",
      sourceKey: "HarborScans",
      siteUrl: "harborscans.example/series/starfall-academy",
      status: "Ongoing",
      genres: ["Dark Fantasy", "Mystery"],
      themes: ["Magic School"],
      uploadBucket: "Today",
      recentlyAddedDays: 1,
      nsfw: false,
      inLibrary: false,
      libraries: ["Webtoons"],
      readCh: 0,
      currentCh: 1,
      currentPage: 1,
      totalPages: 38,
      totalCh: 45,
      unread: 45,
      downloaded: false,
      hours: 0.0,
      lastReadDays: 99,
      lastReadLabel: "Unopened",
      trendingRank: 3,
      tracker: "Plan to Read",
      bestTeam: "HarborOfficial",
      synopsis: "Charting falling astrolabes from the northern observatory tower earns scholarship cadets their first true star-sign.",
    },
    {
      id: "spring-letter",
      title: "Spring Letter",
      chapterTitle: "Final Margin Sketch",
      author: "AOIAZAWA",
      authorNormal: "Aoiazawa",
      cover: "assets/covers/spring-letter.svg",
      source: "Genesis JS · BloomPress",
      sourceKey: "BloomPress",
      siteUrl: "bloompress.example/series/spring-letter",
      status: "Completed",
      genres: ["Slice of Life", "Romance"],
      themes: ["Cozy"],
      uploadBucket: "Last 30 days",
      recentlyAddedDays: 40,
      nsfw: false,
      inLibrary: true,
      libraries: ["Completed", "Cozy"],
      readCh: 64,
      currentCh: 64,
      currentPage: 26,
      totalPages: 26,
      totalCh: 64,
      unread: 0,
      downloaded: true,
      hours: 19.5,
      lastReadDays: 14,
      lastReadLabel: "14d ago",
      trendingRank: null,
      tracker: "AniList · Completed",
      bestTeam: "BloomPress",
      synopsis: "Two quiet classmates trade unsigned margin sketches inside a borrowed library anthology across their final spring term.",
    },
    {
      id: "hollow-garden",
      title: "Hollow Garden",
      chapterTitle: "Glasshouse Ward",
      author: "Y. KURODA",
      authorNormal: "Y. Kuroda",
      cover: "assets/covers/hollow-garden.svg",
      source: "Komga · Home NAS",
      sourceKey: "Komga NAS",
      siteUrl: "komga.local/series/hollow-garden",
      status: "Ongoing",
      genres: ["Mystery", "Dark Fantasy"],
      themes: ["Botanical Horror"],
      uploadBucket: "Last 30 days",
      recentlyAddedDays: 16,
      nsfw: true,
      inLibrary: true,
      libraries: ["Reading"],
      readCh: 14,
      currentCh: 15,
      currentPage: 1,
      totalPages: 30,
      totalCh: 22,
      unread: 8,
      downloaded: false,
      hours: 6.8,
      lastReadDays: 42,
      lastReadLabel: "42d ago",
      trendingRank: null,
      tracker: "Unlinked",
      bestTeam: "Nightshade",
      synopsis: "Behind a sealed conservatory estate, medicinal orchids bloom with the memories of guests who entered during the quarantine.",
    },
    {
      id: "iron-verdict",
      title: "Iron Verdict",
      chapterTitle: "Cold Docket 19",
      author: "D. SHIRAI",
      authorNormal: "D. Shirai",
      cover: "assets/covers/iron-verdict.svg",
      source: "Komga · Home NAS",
      sourceKey: "Komga NAS",
      siteUrl: "komga.local/series/iron-verdict",
      status: "Ongoing",
      genres: ["Mystery"],
      themes: ["Noir"],
      uploadBucket: "Last 7 days",
      recentlyAddedDays: 11,
      nsfw: false,
      inLibrary: true,
      libraries: ["Reading", "Ongoing"],
      readCh: 51,
      currentCh: 52,
      currentPage: 9,
      totalPages: 24,
      totalCh: 52,
      unread: 1,
      downloaded: true,
      hours: 12.1,
      lastReadDays: 6,
      lastReadLabel: "6d ago",
      trendingRank: null,
      tracker: "MAL · Ch. 51",
      bestTeam: "DossierScans",
      synopsis: "A former municipal prosecutor reopens cold arson dockets in a rain-slick industrial port where every witness paid the same bailiff.",
    },
    {
      id: "wild-pitch",
      title: "Wild Pitch",
      chapterTitle: "Bottom of the Ninth",
      author: "T. SAWAMURA",
      authorNormal: "T. Sawamura",
      cover: "assets/covers/wild-pitch.svg",
      source: "OPDS · Public Archive",
      sourceKey: "MangaDex",
      siteUrl: "mangadex.org/title/wild-pitch",
      status: "Ongoing",
      genres: ["Sport"],
      themes: ["Cozy"],
      uploadBucket: "Last 30 days",
      recentlyAddedDays: 28,
      nsfw: false,
      inLibrary: false,
      libraries: ["Reading"],
      readCh: 74,
      currentCh: 75,
      currentPage: 1,
      totalPages: 21,
      totalCh: 90,
      unread: 16,
      downloaded: false,
      hours: 8.2,
      lastReadDays: 51,
      lastReadLabel: "51d ago",
      trendingRank: null,
      tracker: "MAL · Ch. 74",
      bestTeam: "BullpenSubs",
      synopsis: "A sidearm pitcher from a coastal vocational school challenges the national prefectural bracket with a three-person bullpen.",
    },
  ];

  const SOURCES = [
    { id: "mangadex", name: "MangaDex", repo: "Suwayomi · Keiyoushi", sourceKey: "MangaDex", lang: "EN", version: "V1.6.41", runtime: "SUWAYOMI", url: "mangadex.org", color: "#e85d26", nsfw: false },
    { id: "harbor", name: "HarborScans", repo: "Genesis JS", sourceKey: "HarborScans", lang: "EN", version: "V1.2.4", runtime: "JS RUNTIME", url: "harborscans.example", color: "#0ea5e9", nsfw: false },
    { id: "bloom", name: "BloomPress", repo: "Genesis JS", sourceKey: "BloomPress", lang: "EN, JP", version: "V1.1.0", runtime: "JS RUNTIME", url: "bloompress.example", color: "#ec4899", nsfw: false },
    { id: "komga", name: "Komga Home NAS", repo: "Self-Hosted", sourceKey: "Komga NAS", lang: "LAN", version: "V1.14.0", runtime: "KOMGA API", url: "komga.local", color: "#6366f1", nsfw: false },
    { id: "opds", name: "Public Archive OPDS", repo: "OPDS Catalog", sourceKey: "MangaDex", lang: "ALL", version: "V1.0.2", runtime: "OPDS", url: "opds.example", color: "#10b981", nsfw: false },
    { id: "wardnine", name: "WardNine Seinen", repo: "Keiyoushi", sourceKey: "MangaDex", lang: "EN", version: "V1.4.8", runtime: "SUWAYOMI", url: "wardnine.example", color: "#a855f7", nsfw: true },
  ];

  const MINI_HM = [
    [0, 1, 0, 0, 2, 1, 0],
    [0, 0, 2, 1, 0, 3, 2],
    [2, 1, 0, 3, 4, 2, 4],
    [3, 4, 1, 2, 4, 4, 3],
    [4, 0, 0, 1, 2, 0, 1],
    [0, 2, 3, 0, 1, 2, 0],
    [1, 0, 2, 2, 0, 0, 2],
    [0, 1, 0, 0, 1, 0, 0],
    [0, 0, 1, 2, 0, 1, 0],
    [2, 1, 0, 2, 3, 2, 1],
    [4, 4, 2, 1, 3, 2, 3],
    [2, 3, 4, 3, 2, 4, 3],
    [3, 4, 2, 4, 3, 4, 4],
  ];

  const FULL_HM = [
    [2, 0, 3, 2, 3, 2, 3],
    [0, 2, 0, 1, 0, 3, 1],
    [1, 0, 0, 2, 1, 0, 2],
    [2, 3, 4, 1, 4, 4, 2],
    [4, 4, 1, 3, 2, 3, 4],
    [1, 2, 3, 0, 2, 0, 0],
    [0, 0, 2, 1, 3, 2, 0],
    [0, 1, 0, 2, 0, 0, 1],
    [1, 0, 1, 0, 0, 2, 3],
    [2, 1, 2, 1, 3, 4, 2],
    [0, 2, 3, 4, 4, 3, 4],
    [3, 4, 0, 2, 4, 4, 3],
    [1, 0, 2, 0, 1, 2, 0],
    [2, 2, 1, 2, 0, 1, 1],
    [0, 1, 0, 1, 2, 0, 2],
    [2, 3, 2, 1, 3, 2, 3],
    [3, 2, 4, 3, 2, 4, 2],
    [2, 4, 3, 4, 3, 3, 4],
    [4, 3, 4, 4, 3, 4, 4],
  ];

  const SPARK = [38, 22, 45, 18, 62, 30, 52, 25, 40, 16, 48, 35, 58, 74];

  const HISTORY_TIMELINE = [
    {
      dateLabel: "TUE, DEC 8, 2026",
      entries: [
        { mangaId: "ashen-crown", ch: "Chapter 48", dur: "18m read" },
        { mangaId: "tidebound", ch: "Chapter 82", dur: "24m read" },
      ],
    },
    {
      dateLabel: "MON, DEC 7, 2026",
      entries: [
        { mangaId: "moonlit-cafe", ch: "Chapters 28–29", dur: "16m read" },
        { mangaId: "neon-ronin", ch: "Chapter 31", dur: "12m read" },
      ],
    },
  ];

  const params = new URLSearchParams(window.location.search);

  const state = {
    theme: params.get("theme") || "crimson",
    font: params.get("font") || "sans",
    nsfwMode: params.get("nsfw") || "blur",
    peekedIds: new Set(),
    addedIds: new Set(MANGA.filter((m) => m.inLibrary).map((m) => m.id)),
    bookmarkedPages: new Set(["ashen-crown:16"]),
    incognito: false,
    autoBestScanlation: true,
    formFactor: params.get("form") || "iphone",
    solo: params.get("solo") === "1",
    screen: params.get("screen") || "home",
    prevTab: "home",
    // Search & Sources
    browseSubTab: params.get("subtab") || "search",
    mainSourceId: "mangadex",
    installedSourceIds: new Set(SOURCES.map((s) => s.id)),
    removedSourceId: null,
    sourcesQuery: "",
    sourceModal: params.get("sourceModal") || null, // null | add | manage
    mainSource: "MangaDex", // All Sources | MangaDex | HarborScans | BloomPress | Komga NAS
    searchSort: "popular", // popular | latest
    searchLayout: "list",
    browseQuery: "",
    filterSheetOpen: params.get("filterSheet") === "open",
    filterDate: "Any time",
    filterStatus: "Any",
    filterGenres: new Set(),
    filterThemes: new Set(),
    lastSearches: ["Ashen Crown", "Tidebound"],
    // Library
    customCategories: ["Reading", "Completed", "Webtoons", "Cozy", "Ongoing"],
    libraryFilter: "All",
    libraryView: params.get("libview") || "cards",
    librarySearchOpen: false,
    libraryQuery: "",
    librarySort: "lastRead",
    librarySortAsc: false,
    catSheetOpen: params.get("catSheet") === "open",
    sortSheetOpen: params.get("sortSheet") === "open",
    newCatName: "",
    // Details
    selectedMangaId: params.get("manga") || "ashen-crown",
    nowReadingId: "ashen-crown",
    synopsisExpanded: false,
    chapterQueryOpen: false,
    chapterQuery: "",
    chapterSheetOpen: params.get("chapterSheet") === "open",
    selectedTeam: "auto", // auto | all | CinderScans | AshTranslators | ShadowMTL
    chapterSortDesc: true,
    chapterFilterUnread: false,
    chapterFilterDownloaded: false,
    chapterFilterBookmarked: false,
    webViewUrl: null,
    // Stats
    statsSubView: "bento",
    // Reader
    readerMode: "paged-rtl",
    readerRotation: "Follow Device",
    readerTapZones: true,
    readerBg: "Black", // Black | Dark Gray | White | Sepia
    readerSidePad: 0,
    readerCropBorders: false,
    readerAutoScroll: false,
    readerBrightness: 100,
    readerPage: 16,
    readerHud: "shown",
    readerSheet: params.get("readerSheet") || null, // null | settings | mode | more
    chapterDropdownOpen: false,
    // Settings / Import
    quickSheetOpen: false,
    teamSettingSheetOpen: false,
    settingsSheet: params.get("settingsSheet") || (params.get("import") === "open" ? "backup" : null), // null | appearance | reader | storage | sync | servers | tracking | privacy | backup | about
    importOpen: params.get("import") === "open",
    importFileName: "Tachimanga_Backup_2026-12-08.tmb",
    importStrategy: "smart",
    importError: "",
    conflicts: {
      progress: "local",
      duplicate: "merge",
      tracker: "local",
    },
    toast: null,
  };

  if (state.solo) {
    document.body.setAttribute("data-solo", "1");
  }

  const ICON = {
    signal: '<svg viewBox="0 0 18 12" fill="currentColor" aria-hidden="true"><rect x="1" y="8" width="2.5" height="4" rx="1"/><rect x="5.2" y="6" width="2.5" height="6" rx="1"/><rect x="9.4" y="3.5" width="2.5" height="8.5" rx="1"/><rect x="13.6" y="1" width="2.5" height="11" rx="1"/></svg>',
    wifi: '<svg viewBox="0 0 16 12" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true"><path d="M1.5 4.2a10.5 10.5 0 0 1 13 0"/><path d="M4.2 7a6.5 6.5 0 0 1 7.6 0"/><circle cx="8" cy="10.2" r="1.2" fill="currentColor" stroke="none"/></svg>',
    homeFill: '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M11.3 2.8a1.1 1.1 0 0 1 1.4 0l8 6.7c.2.2.3.5.3.8V20a1.5 1.5 0 0 1-1.5 1.5h-4.8v-5.8a1 1 0 0 0-1-1h-3.4a1 1 0 0 0-1 1v5.8H4.5A1.5 1.5 0 0 1 3 20v-9.7c0-.3.1-.6.3-.8l8-6.7z"/></svg>',
    homeLine: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 10.5 12 3l9 7.5"/><path d="M5 9.5V20a1 1 0 0 0 1 1h4.5v-6h3v6H18a1 1 0 0 0 1-1V9.5"/></svg>',
    libFill: '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><rect x="3.5" y="4" width="4.5" height="16.5" rx="1.2"/><rect x="9.6" y="4" width="4.5" height="16.5" rx="1.2"/><path d="M16.1 4.6a1.1 1.1 0 0 1 1.3-.8l2.2.5a1.1 1.1 0 0 1 .8 1.3l-3.3 14.3a1.1 1.1 0 0 1-1.3.8l-2.2-.5a1.1 1.1 0 0 1-.8-1.3l3.3-14.3z"/></svg>',
    libLine: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="4" y="4" width="4.2" height="16" rx="1"/><rect x="10" y="4" width="4.2" height="16" rx="1"/><path d="m16.6 4.4 3.5 15-3.2.8-3.5-15z"/></svg>',
    search: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="7"/><path d="m20 20-3.8-3.8"/></svg>',
    clockFill: '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 2.2a9.8 9.8 0 1 0 0 19.6 9.8 9.8 0 0 0 0-19.6zm.9 5.3v4.4l3.2 1.9a.9.9 0 0 1-.9 1.5l-3.7-2.2a.9.9 0 0 1-.4-.8V7.5a.9.9 0 1 1 1.8 0z"/></svg>',
    clockLine: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M12 7v5l3.2 2"/></svg>',
    gear: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09a1.65 1.65 0 0 0-1-1.51 1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09a1.65 1.65 0 0 0 1.51-1 1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 1.82.33h.08a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51h.08a1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82v.08a1.65 1.65 0 0 0 1.51 1H21a2 2 0 1 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1z"/></svg>',
    bell: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10.3 21a1.94 1.94 0 0 0 3.4 0"/></svg>',
    dlCircle: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M12 8v8"/><path d="m8.8 12.8 3.2 3.2 3.2-3.2"/></svg>',
    palette: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="13.5" cy="6.5" r="1"/><circle cx="17.5" cy="10.5" r="1"/><circle cx="8.5" cy="7.5" r="1"/><circle cx="6.5" cy="12.5" r="1"/><path d="M12 2a10 10 0 1 0 0 20 2.5 2.5 0 0 0 2.5-2.5c0-.6-.2-1.1-.6-1.5-.4-.4-.6-.9-.6-1.5a2.5 2.5 0 0 1 2.5-2.5H18a4 4 0 0 0 4-4c0-4.4-4.5-8-10-8z"/></svg>',
    play: '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><polygon points="6.5 4.5 19.5 12 6.5 19.5 6.5 4.5"/></svg>',
    flame: '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12.6 2.3c.4 3.2-1.8 5.1-1.8 7.8a3.6 3.6 0 0 0 6.8 1.6c.3-.7.4-1.5.2-2.4 1.8 1.4 3 3.7 3 6.2a8.8 8.8 0 1 1-17.6 0c0-4.4 3.4-7.8 9.4-13.2z"/></svg>',
    listCards: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3.5" y="4.5" width="4.5" height="6" rx="1"/><path d="M11 6h9.5"/><path d="M11 9.5h6.5"/><rect x="3.5" y="13.5" width="4.5" height="6" rx="1"/><path d="M11 15h9.5"/><path d="M11 18.5h6.5"/></svg>',
    grid2x2: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="4" y="4" width="6.8" height="6.8" rx="1.5"/><rect x="13.2" y="4" width="6.8" height="6.8" rx="1.5"/><rect x="4" y="13.2" width="6.8" height="6.8" rx="1.5"/><rect x="13.2" y="13.2" width="6.8" height="6.8" rx="1.5"/></svg>',
    folderPlus: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 20h16a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2z"/><path d="M12 10v6"/><path d="M9 13h6"/></svg>',
    sortArrows: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m7 15 3 3 3-3"/><path d="M10 18V6"/><path d="m17 9-3-3-3 3"/><path d="M14 6v12"/></svg>',
    filterLines: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 6h18"/><path d="M7 12h10"/><path d="M10 18h4"/></svg>',
    funnel: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><polygon points="22 3 2 3 10 12.46 10 19 14 21 14 12.46 22 3"/></svg>',
    tag: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20.6 13.4 13.4 20.6a2 2 0 0 1-2.8 0L3 13V3h10l7.6 7.6a2 2 0 0 1 0 2.8z"/><circle cx="7.5" cy="7.5" r="1.2" fill="currentColor"/></svg>',
    book: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M2 4.5A2.5 2.5 0 0 1 4.5 2H12v18H4.5A2.5 2.5 0 0 0 2 22.5v-18z"/><path d="M22 4.5A2.5 2.5 0 0 0 19.5 2H12v18h7.5a2.5 2.5 0 0 1 2.5 2.5v-18z"/></svg>',
    calendar: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4.5" width="18" height="16.5" rx="2.5"/><path d="M16 2.5v4"/><path d="M8 2.5v4"/><path d="M3 10h18"/></svg>',
    sparkle: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m12 3 1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9L12 3z"/><path d="m19 16 .9 2.1 2.1.9-2.1.9-.9 2.1-.9-2.1-2.1-.9 2.1-.9.9-2.1z"/></svg>',
    bolt: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><polygon points="13 2 3 14 12 14 11 22 21 10 12 10 13 2"/></svg>',
    chevron: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m9 18 6-6-6-6"/></svg>',
    chevDown: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m6 9 6 6 6-6"/></svg>',
    back: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m15 18-6-6 6-6"/></svg>',
    moreDots: '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><circle cx="6" cy="12" r="1.8"/><circle cx="12" cy="12" r="1.8"/><circle cx="18" cy="12" r="1.8"/></svg>',
    heart: '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z"/></svg>',
    heartLine: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" aria-hidden="true"><path d="M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z"/></svg>',
    eye: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7-10-7-10-7z"/><circle cx="12" cy="12" r="3"/></svg>',
    eyeOff: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M17.94 17.94A10.1 10.1 0 0 1 12 19c-6.4 0-10-7-10-7a18.4 18.4 0 0 1 5.06-5.94"/><path d="M9.9 4.24A9.1 9.1 0 0 1 12 4c6.4 0 10 8 10 8a18.5 18.5 0 0 1-2.16 3.19"/><path d="m1 1 22 22"/></svg>',
    upload: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 16V4"/><path d="m7 9 5-5 5 5"/><path d="M4 20h16"/></svg>',
    cloud: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M17.5 19H7a5 5 0 0 1-.5-9.97A7 7 0 0 1 20 10.5a4.5 4.5 0 0 1-2.5 8.5z"/></svg>',
    check: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 6 9 17l-5-5"/></svg>',
    plus: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 5v14"/><path d="M5 12h14"/></svg>',
    trash: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 6h18"/><path d="M8 6V4h8v2"/><path d="M19 6l-1 14H6L5 6"/></svg>',
    bookmark: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M19 21l-7-5-7 5V5a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2z"/></svg>',
    bookmarkFill: '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M19 21l-7-5-7 5V5a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2z"/></svg>',
    globe: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M3 12h18"/><path d="M12 3a13 13 0 0 1 0 18"/><path d="M12 3a13 13 0 0 0 0 18"/></svg>',
    server: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4" width="18" height="7" rx="2"/><rect x="3" y="13" width="18" height="7" rx="2"/><circle cx="7" cy="7.5" r="1" fill="currentColor"/><circle cx="7" cy="16.5" r="1" fill="currentColor"/></svg>',
    shield: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/></svg>',
    refresh: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 12a9 9 0 0 0-9-9 9.75 9.75 0 0 0-6.74 2.74L3 8"/><path d="M3 3v5h5"/><path d="M3 12a9 9 0 0 0 9 9 9.75 9.75 0 0 0 6.74-2.74L21 16"/><path d="M16 16h5v5"/></svg>',
    rotatePhone: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="6" y="4" width="10" height="16" rx="2"/><path d="M19 8v4h-4"/><path d="M18.5 11.5A7 7 0 0 0 12 6"/></svg>',
    tapHand: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M10 11V5a1.5 1.5 0 0 1 3 0v5"/><path d="M13 10a1.5 1.5 0 0 1 3 0v2"/><path d="M16 11a1.5 1.5 0 0 1 3 0v4.5a5.5 5.5 0 0 1-5.5 5.5h-1a5.5 5.5 0 0 1-4.8-2.8l-2-3.5a1.5 1.5 0 0 1 2.6-1.5l1.7 2.8"/></svg>',
    moon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 12.8A9 9 0 1 1 11.2 3 7 7 0 0 0 21 12.8z"/></svg>',
    paddingBox: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4" width="18" height="16" rx="2"/><path d="M7 4v16"/><path d="M17 4v16"/></svg>',
    crop: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 2v14a2 2 0 0 0 2 2h14"/><path d="M18 22V8a2 2 0 0 0-2-2H2"/></svg>',
    scrollCircle: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><polygon points="10 8 16 12 10 16 10 8" fill="currentColor" stroke="none"/></svg>',
    users: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M23 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/></svg>',
    readerModeDoc: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="6" y="3" width="12" height="18" rx="2"/><path d="M12 8v8"/><path d="m9.5 13.5 2.5 2.5 2.5-2.5"/></svg>',
    folder: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 20h16a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2z"/></svg>',
    star: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/></svg>',
    starFill: '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/></svg>',
    compass: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><polygon points="16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88 16.24 7.76"/></svg>',
    database: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><ellipse cx="12" cy="5" rx="9" ry="3"/><path d="M3 5v14a9 3 0 0 0 18 0V5"/><path d="M3 12a9 3 0 0 0 18 0"/></svg>',
    listCheck: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m3 7 2 2 4-4"/><path d="m3 17 2 2 4-4"/><path d="M13 6h8"/><path d="M13 12h8"/><path d="M13 18h8"/></svg>',
    info: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M12 16v-4"/><circle cx="12" cy="8" r="0.8" fill="currentColor" stroke="none"/></svg>',
  };

  function esc(s) {
    return String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  }

  function isDarkTheme() {
    return state.theme === "crimson" || state.theme === "midnight" || state.theme === "tide";
  }

  function pressCls(extra) {
    return `ui-press ${isDarkTheme() ? "ui-press--on-dark " : ""}ui-focus${extra ? " " + extra : ""}`;
  }

  function visibleMangaList() {
    if (state.nsfwMode === "hide") return MANGA.filter((m) => !m.nsfw);
    return MANGA;
  }

  function isBlurred(manga) {
    return manga.nsfw && state.nsfwMode === "blur" && !state.peekedIds.has(manga.id);
  }

  function getManga(id) {
    return MANGA.find((m) => m.id === id) || MANGA[0];
  }

  function currentModeLabel() {
    const found = READING_MODES.find((r) => r.id === state.readerMode);
    return found ? found.label : "Paged (right to left)";
  }

  function readerBgHex() {
    if (state.readerBg === "Dark Gray") return "#1b1b1f";
    if (state.readerBg === "White") return "#f5f5f7";
    if (state.readerBg === "Sepia") return "#ece2cc";
    return "#000000";
  }

  function renderShelfCard(m, subLine, progressPct, dropBadge) {
    const blurred = isBlurred(m);
    return `
      <button type="button" class="shelf-card ${pressCls("ui-press--surface")}"
              data-action="open-manga" data-id="${m.id}" data-blurred="${blurred}"
              aria-label="${blurred ? "18+ blurred title, tap to inspect" : esc(m.title)}">
        <div class="cover-box">
          <img src="${m.cover}" alt="${blurred ? "" : esc(m.title)} cover" loading="lazy" />
          ${dropBadge ? `<span class="update-drop-pill num">${esc(dropBadge)}</span>` : m.unread > 0 && !blurred ? `<span class="corner-pill num">${m.unread}</span>` : ""}
          ${m.nsfw && !blurred ? `<span class="pill-18" style="position:absolute;top:7px;right:7px;">18+</span>` : ""}
          ${
            blurred
              ? `<div class="nsfw-frosted-veil"><span class="pill-18">18+</span></div>`
              : ""
          }
        </div>
        <div class="shelf-title ${blurred ? "blur-title" : ""}">${esc(m.title)}</div>
        <div class="shelf-sub num">${esc(subLine)}</div>
        ${
          progressPct != null
            ? `<div class="slim-progress" style="height:3.5px;"><span style="width:${Math.max(8, progressPct)}%"></span></div>`
            : ""
        }
      </button>
    `;
  }

  function renderHomeScreen() {
    const list = visibleMangaList();
    const hero = getManga(state.nowReadingId);
    const heroPagePct = Math.round((hero.currentPage / hero.totalPages) * 100);
    const activeContinue = list.filter((m) => m.inLibrary && m.readCh > 0 && m.readCh < m.totalCh);
    const updatesList = list.filter((m) => m.unread > 0 && m.inLibrary);
    const stale = list.filter((m) => m.lastReadDays >= 30 && m.unread > 0);
    const quickDrops = [
      { manga: getManga("tidebound"), newCount: "1 new", chLabel: `Ch. 85 · Page 1 / 34`, initial: "T" },
      { manga: getManga("moonlit-cafe"), newCount: "2 new", chLabel: `Ch. 29 · Page 1 / 20`, initial: "M" },
    ];

    return `
      <div class="app-scroll app-scroll--compact-bottom">
        <section class="poster-hero" aria-label="Now reading highlight">
          <div class="poster-hero-bg" style="background-image:url('${hero.cover}');"></div>
          <div class="poster-hero-top">
            <div>
              <h1 class="poster-greeting">Good evening</h1>
              <div class="poster-date">Tuesday, December 8</div>
            </div>
            <div class="glass-actions">
              <button type="button" class="circle-glass-btn circle-glass-btn--over-art ${pressCls()}" data-action="toggle-quicksheet" aria-label="Switch theme and 18+ mode">
                ${ICON.palette}
              </button>
              <button type="button" class="circle-glass-btn circle-glass-btn--over-art ${pressCls()}" data-action="toast" data-msg="12 new chapter updates queued across 4 series." aria-label="Notifications">
                ${ICON.bell}
                <span class="count-pill-badge num">12</span>
              </button>
              <button type="button" class="circle-glass-btn circle-glass-btn--over-art ${pressCls()}" data-action="toast" data-msg="Downloads Hub: 14 offline chapters ready (1.4 GB)." aria-label="Downloads">
                ${ICON.dlCircle}
              </button>
            </div>
          </div>

          <div class="poster-resume-glass">
            <div role="button" tabindex="0" style="min-width:0;cursor:pointer;" data-action="open-manga" data-id="${hero.id}">
              <div style="font-size:11.5px;font-weight:600;color:rgba(255,255,255,0.72);letter-spacing:0.03em;">${esc(hero.author)}</div>
              <div style="font-size:17px;font-weight:700;line-height:1.2;margin-top:2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(hero.title)} · Ch. ${hero.currentCh}</div>
              <div style="display:flex;align-items:center;gap:10px;margin-top:8px;">
                <div class="slim-progress" style="flex:1;background:rgba(255,255,255,0.22);"><span style="width:${heroPagePct}%"></span></div>
                <span class="num" style="font-size:12px;font-weight:600;color:rgba(255,255,255,0.88);">${hero.currentPage}/${hero.totalPages}</span>
              </div>
            </div>
            <button type="button" class="white-play-btn ${pressCls()}" style="width:46px;height:46px;" data-action="open-reader" data-id="${hero.id}" aria-label="Resume ${esc(hero.title)}">
              ${ICON.play}
            </button>
          </div>
        </section>

        <div class="poster-sheet-rise">
          <div class="drop-row-stack">
            ${quickDrops
              .map(
                (d) => `
              <button type="button" class="drop-row ${pressCls("ui-press--surface")}" data-action="open-reader" data-id="${d.manga.id}">
                <div style="display:flex;align-items:center;gap:11px;min-width:0;">
                  <span style="width:34px;height:34px;border-radius:10px;background:var(--color-surface);box-shadow:var(--card-rim);display:grid;place-items:center;font-weight:700;font-size:13px;flex:none;">${d.initial}</span>
                  <div style="min-width:0;">
                    <div style="font-size:14.5px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(d.manga.title)}</div>
                    <div class="num" style="font-size:12px;color:var(--color-text-muted);">${esc(d.chLabel)}</div>
                  </div>
                </div>
                <div style="display:flex;align-items:center;gap:8px;flex:none;">
                  <span class="drop-badge-new num">${esc(d.newCount)}</span>
                  <span style="width:14px;height:14px;color:var(--color-text-subtle);display:grid;place-items:center;">${ICON.chevron}</span>
                </div>
              </button>
            `
              )
              .join("")}
          </div>

          <div class="home-activity-bento">
            <button type="button" class="mini-heatmap-card ${pressCls("ui-press--surface")}" data-action="nav" data-screen="stats" aria-label="Open 4-month reading activity stats">
              <div class="mini-hm-body">
                <div class="hm-day-labels" aria-hidden="true"><span>M</span><span>W</span><span>F</span></div>
                <div class="mini-hm-cols" aria-hidden="true">
                  ${MINI_HM.map((col) => `<div class="mini-hm-col">${col.map((l) => `<span class="hm-dot" data-l="${l}"></span>`).join("")}</div>`).join("")}
                </div>
              </div>
              <div class="hm-months" aria-hidden="true"><span>Sep</span><span>Oct</span><span>Nov</span><span>Dec</span></div>
            </button>

            <button type="button" class="streak-tile-card ${pressCls("ui-press--surface")}" data-action="nav" data-screen="stats" aria-label="14 day reading streak">
              <span class="flame-halo">${ICON.flame}</span>
              <span class="streak-tile-num num">14</span>
            </button>
          </div>

          <section class="section" aria-labelledby="sec-cont">
            <div class="section-head">
              <h2 class="section-title" id="sec-cont">Continue Reading</h2>
              <span class="section-count num">${activeContinue.length} active</span>
            </div>
            <div class="shelf-strip">
              ${activeContinue
                .map((m) =>
                  renderShelfCard(
                    m,
                    `Ch. ${m.currentCh} · Page ${m.currentPage} / ${m.totalPages}`,
                    Math.round((m.currentPage / m.totalPages) * 100),
                    null
                  )
                )
                .join("")}
            </div>
          </section>

          <section class="section" aria-labelledby="sec-upd">
            <div class="section-head">
              <h2 class="section-title" id="sec-upd">Updates</h2>
              <span class="section-count num">${updatesList.length} titles</span>
            </div>
            <div class="shelf-strip">
              ${updatesList
                .map((m) =>
                  renderShelfCard(
                    m,
                    `${m.lastReadLabel} · ${m.source.split(" · ")[1] || m.source}`,
                    null,
                    `+${m.unread}`
                  )
                )
                .join("")}
            </div>
          </section>

          <section class="section" aria-labelledby="sec-idle">
            <div class="section-head">
              <h2 class="section-title" id="sec-idle">Haven't Read in a While</h2>
              <span class="section-count">30+ days</span>
            </div>
            <div class="shelf-strip">
              ${stale
                .map((m) =>
                  renderShelfCard(
                    m,
                    `${m.lastReadLabel} · ${m.unread} unread`,
                    Math.round((m.readCh / m.totalCh) * 100),
                    null
                  )
                )
                .join("")}
            </div>
          </section>
        </div>
      </div>
    `;
  }

  function renderLibraryScreen() {
    const base = visibleMangaList().filter((m) => state.addedIds.has(m.id));
    const cats = ["All", ...state.customCategories];

    let filtered = base.filter((m) => {
      if (state.libraryFilter !== "All" && !m.libraries.includes(state.libraryFilter)) return false;
      if (state.libraryQuery.trim()) {
        const q = state.libraryQuery.toLowerCase();
        return m.title.toLowerCase().includes(q) || m.authorNormal.toLowerCase().includes(q) || m.source.toLowerCase().includes(q);
      }
      return true;
    });

    filtered = filtered.slice().sort((a, b) => {
      let cmp = 0;
      if (state.librarySort === "hours") cmp = b.hours - a.hours;
      else if (state.librarySort === "unread") cmp = b.unread - a.unread;
      else if (state.librarySort === "title") cmp = a.title.localeCompare(b.title);
      else if (state.librarySort === "recentAdd") cmp = a.recentlyAddedDays - b.recentlyAddedDays;
      else cmp = a.lastReadDays - b.lastReadDays;
      return state.librarySortAsc ? -cmp : cmp;
    });

    return `
      <header class="frosted-header-sheet">
        <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;">
          <h1 class="hero-heading">Library</h1>
          <div class="glass-actions">
            <button type="button" class="circle-glass-btn ${pressCls()}" style="width:36px;height:36px;" data-action="toggle-lib-search" aria-label="Search library">
              ${ICON.search}
            </button>
            <button type="button" class="circle-glass-btn ${pressCls()}" style="width:36px;height:36px;" data-action="cycle-nsfw" aria-label="Toggle 18+ filter" title="18+: ${state.nsfwMode}">
              ${state.nsfwMode === "hide" ? ICON.eyeOff : ICON.eye}
            </button>
            <button type="button" class="circle-glass-btn ${pressCls()}" style="width:36px;height:36px;" data-action="toast" data-msg="Downloads Hub: 14 chapters cached offline." aria-label="Downloads">
              ${ICON.dlCircle}
            </button>
            <div class="dual-glass-pill" style="height:36px;" role="group" aria-label="Library layout">
              <button type="button" style="width:32px;height:30px;" class="${pressCls()}" aria-pressed="${state.libraryView === "cards"}" data-action="set-lib-view" data-val="cards" aria-label="Rich card list">
                ${ICON.listCards}
              </button>
              <button type="button" style="width:32px;height:30px;" class="${pressCls()}" aria-pressed="${state.libraryView === "grid"}" data-action="set-lib-view" data-val="grid" aria-label="Cover grid">
                ${ICON.grid2x2}
              </button>
            </div>
          </div>
        </div>

        ${
          state.librarySearchOpen
            ? `<label class="glass-search ui-field" style="background:var(--color-surface-2);">
                ${ICON.search}
                <input type="search" id="lib-search" value="${esc(state.libraryQuery)}" placeholder="Filter library titles, authors, sources..." aria-label="Filter library" />
              </label>`
            : ""
        }

        <div class="cat-bar-row">
          <button type="button" class="circle-glass-btn ${pressCls()}" style="width:36px;height:36px;flex:none;" data-action="open-cat-sheet" aria-label="Create or edit categories" title="Create / edit categories">
            ${ICON.folderPlus}
          </button>
          <button type="button" class="circle-glass-btn ${pressCls()}" style="width:36px;height:36px;flex:none;" data-action="open-sort-sheet" aria-label="Sort library" title="Sort library">
            ${ICON.sortArrows}
          </button>
          <div class="cat-track" role="toolbar" aria-label="Custom libraries">
            ${cats
              .map(
                (c) => `
              <button type="button" class="cat-chip ${pressCls()}" aria-pressed="${state.libraryFilter === c}"
                      data-action="set-lib-filter" data-filter="${esc(c)}">
                ${esc(c)}
              </button>
            `
              )
              .join("")}
          </div>
        </div>
      </header>

      <div class="app-scroll">
        <div class="screen-body" style="padding-top:14px;">
          ${
            filtered.length === 0
              ? `<div class="bento-card" style="text-align:center;color:var(--color-text-muted);">No series in "${esc(state.libraryFilter)}" yet.</div>`
              : state.libraryView === "grid"
              ? `<div class="cover-grid-3">
                  ${filtered
                    .map((m) =>
                      renderShelfCard(
                        m,
                        m.readCh === 0 ? "Unopened" : `Ch. ${m.readCh}/${m.totalCh} · ${m.hours}h`,
                        m.readCh === 0 ? null : Math.round((m.readCh / m.totalCh) * 100),
                        null
                      )
                    )
                    .join("")}
                </div>`
              : `<div class="lib-card-stack">
                  ${filtered
                    .map((m) => {
                      const blurred = isBlurred(m);
                      const pct = Math.round((m.readCh / m.totalCh) * 100);
                      const isFinished = m.status === "Completed" && m.unread === 0;
                      const isCaughtUp = m.status !== "Completed" && m.unread === 0;
                      return `
                        <div class="lib-rich-card" data-blurred="${blurred}">
                          <button type="button" class="lib-card-cover ${pressCls("ui-press--surface")}" data-action="open-manga" data-id="${m.id}" aria-label="Open ${blurred ? "18+ series" : esc(m.title)}">
                            <img src="${m.cover}" alt="${blurred ? "" : esc(m.title)} cover" loading="lazy" />
                            ${blurred ? `<div class="nsfw-frosted-veil"><span class="pill-18">18+</span></div>` : m.nsfw ? `<span class="pill-18" style="position:absolute;top:6px;right:6px;">18+</span>` : ""}
                          </button>

                          <div class="lib-card-info" role="button" tabindex="0" data-action="open-manga" data-id="${m.id}">
                            <div class="lib-series-title ${blurred ? "blur-title" : ""}">${esc(m.title)}</div>
                            <div class="lib-series-author">${esc(m.authorNormal)}</div>
                            ${
                              isFinished
                                ? `<div class="num" style="font-size:12.5px;color:var(--color-text-muted);">${m.totalCh} chapters</div>
                                   <span class="status-chip status-chip--finished">Finished</span>`
                                : isCaughtUp
                                ? `<div class="num" style="font-size:12.5px;color:var(--color-text-muted);">${m.totalCh} chapters</div>
                                   <span class="status-chip status-chip--caughtup">Caught up</span>`
                                : m.readCh === 0
                                ? `<div class="num" style="font-size:12.5px;color:var(--color-text-muted);">${m.totalCh} chapters</div>
                                   <span class="status-chip status-chip--unopened">Unopened</span>`
                                : `<div style="display:flex;justify-content:space-between;align-items:center;margin-top:6px;margin-bottom:5px;gap:8px;">
                                     <span class="num" style="font-size:13px;font-weight:500;">Chapter ${m.readCh} / ${m.totalCh}</span>
                                     <span class="num" style="font-size:11.5px;color:var(--color-text-muted);font-weight:600;">${m.hours.toFixed(1)}h</span>
                                   </div>`
                            }
                            ${m.readCh > 0 ? `<div class="slim-progress"><span style="width:${pct}%"></span></div>` : ""}
                          </div>

                          <div class="lib-card-actions">
                            <button type="button" class="play-circle-btn ${pressCls()}" data-action="open-reader" data-id="${m.id}" aria-label="Resume ${esc(m.title)}">
                              ${ICON.play}
                            </button>
                            <button type="button" class="tag-circle-btn ${pressCls()}" data-action="open-cat-sheet" aria-label="Edit categories">
                              ${ICON.tag}
                            </button>
                          </div>
                        </div>
                      `;
                    })
                    .join("")}
                </div>`
          }
        </div>
      </div>
    `;
  }

  function activeFilterCount() {
    let n = 0;
    if (state.filterDate !== "Any time") n++;
    if (state.filterStatus !== "Any") n++;
    n += state.filterGenres.size + state.filterThemes.size;
    return n;
  }

  function renderBrowseScreen() {
    const list = visibleMangaList();
    const installedSources = SOURCES.filter((s) => state.installedSourceIds.has(s.id) && (state.nsfwMode !== "hide" || !s.nsfw));
    const mainSrcObj = installedSources.find((s) => s.id === state.mainSourceId) || installedSources[0] || SOURCES[0];
    const sq = state.sourcesQuery.trim().toLowerCase();
    const otherSources = installedSources.filter(
      (s) =>
        s.id !== mainSrcObj.id &&
        (!sq || s.name.toLowerCase().includes(sq) || s.repo.toLowerCase().includes(sq) || s.lang.toLowerCase().includes(sq))
    );
    const fCount = activeFilterCount();

    const results = list
      .filter((m) => {
        if (state.mainSource !== "All Sources" && m.sourceKey !== state.mainSource) return false;
        if (state.filterStatus !== "Any" && m.status !== state.filterStatus) return false;
        if (state.filterDate === "Today" && m.uploadBucket !== "Today") return false;
        if (state.filterDate === "Last 7 days" && !["Today", "Last 7 days"].includes(m.uploadBucket)) return false;
        if (state.filterDate === "Recently Added" && m.recentlyAddedDays > 10) return false;
        if (state.filterGenres.size > 0 && !m.genres.some((g) => state.filterGenres.has(g))) return false;
        if (state.filterThemes.size > 0 && !m.themes.some((t) => state.filterThemes.has(t))) return false;
        if (state.browseQuery.trim()) {
          const q = state.browseQuery.toLowerCase();
          return (
            m.title.toLowerCase().includes(q) ||
            m.authorNormal.toLowerCase().includes(q) ||
            m.genres.some((g) => g.toLowerCase().includes(q)) ||
            m.themes.some((t) => t.toLowerCase().includes(q))
          );
        }
        return true;
      })
      .sort((a, b) => {
        if (state.searchSort === "latest") return a.recentlyAddedDays - b.recentlyAddedDays;
        return (a.trendingRank || 99) - (b.trendingRank || 99);
      });

    return `
      <header class="hero-topbar" style="padding-bottom:10px;flex-direction:column;gap:11px;align-items:stretch;">
        <div style="display:flex;align-items:center;justify-content:space-between;gap:10px;">
          <div class="dual-title-tabs" role="tablist" aria-label="Search or Sources">
            <button type="button" role="tab" class="dual-title-btn" aria-selected="${state.browseSubTab === "search"}" data-action="set-browse-tab" data-val="search">Search</button>
            <button type="button" role="tab" class="dual-title-btn" aria-selected="${state.browseSubTab === "sources"}" data-action="set-browse-tab" data-val="sources">Sources</button>
          </div>
          ${
            state.browseSubTab === "search"
              ? `<button type="button" class="btn btn--sm btn--secondary ${pressCls()}" style="height:30px;font-size:12px;" data-action="cycle-main-source">Source: ${esc(state.mainSource)} ⌄</button>`
              : ""
          }
        </div>

        ${
          state.browseSubTab === "search"
            ? `<label class="glass-search ui-field">
                ${ICON.search}
                <input type="search" id="browse-search" value="${esc(state.browseQuery)}" placeholder="Search ${esc(state.mainSource)} (titles, tags, themes)..." aria-label="Search manga" />
              </label>
              <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;">
                <div class="seg-track-2" role="group" aria-label="Main source feed">
                  <button type="button" class="${pressCls()}" aria-pressed="${state.searchSort === "popular"}" data-action="set-search-sort" data-val="popular">Popular</button>
                  <button type="button" class="${pressCls()}" aria-pressed="${state.searchSort === "latest"}" data-action="set-search-sort" data-val="latest">Latest</button>
                </div>
                <div style="display:flex;align-items:center;gap:6px;">
                  <button type="button" class="circle-glass-btn ${pressCls()}" style="width:36px;height:36px;background:${fCount > 0 ? "var(--color-action-soft)" : "var(--color-surface-2)"};color:${fCount > 0 ? "var(--color-action-text)" : "var(--color-text)"};" data-action="open-filter-sheet" aria-label="Advanced search filters">
                    ${ICON.funnel}
                    ${fCount > 0 ? `<span class="count-pill-badge num">${fCount}</span>` : ""}
                  </button>
                  <div class="dual-glass-pill" style="height:36px;">
                    <button type="button" style="width:32px;height:30px;" class="${pressCls()}" aria-pressed="${state.searchLayout === "list"}" data-action="set-search-layout" data-val="list" aria-label="List view">${ICON.listCards}</button>
                    <button type="button" style="width:32px;height:30px;" class="${pressCls()}" aria-pressed="${state.searchLayout === "grid"}" data-action="set-search-layout" data-val="grid" aria-label="Grid view">${ICON.grid2x2}</button>
                  </div>
                </div>
              </div>`
            : ""
        }
      </header>

      <div class="app-scroll">
        <div class="screen-body" style="gap:14px;">
          ${
            state.browseSubTab === "sources"
              ? `
              <div class="source-section-head">
                <span class="source-section-label">YOUR LIBRARIES</span>
              </div>

              <button type="button" class="source-card ${pressCls("ui-press--surface")}" style="border:0;width:100%;text-align:left;cursor:pointer;" data-action="select-main-source-from-list" data-src="Komga NAS">
                <div class="source-card-row">
                  <span class="source-icon-sq" style="background:var(--color-surface-2);color:var(--color-text-muted);box-shadow:none;">
                    ${ICON.folder}
                  </span>
                  <div style="flex:1;min-width:0;">
                    <div style="font-size:15.5px;font-weight:600;">Local Manga</div>
                    <div style="font-size:12.5px;color:var(--color-text-muted);">Files on this device</div>
                  </div>
                  <span style="color:var(--color-text-subtle);width:16px;height:16px;display:grid;place-items:center;">${ICON.chevron}</span>
                </div>
              </button>

              <div class="source-section-head">
                <span class="source-section-label">REPO SOURCES</span>
                <div class="source-head-actions">
                  <button type="button" class="source-head-btn source-head-btn--add ${pressCls()}" data-action="open-source-modal" data-val="add">Add</button>
                  <button type="button" class="source-head-btn source-head-btn--manage ${pressCls()}" data-action="open-source-modal" data-val="manage">Manage</button>
                </div>
              </div>

              <label class="glass-search ui-field" style="background:var(--color-surface);">
                ${ICON.search}
                <input type="search" id="sources-filter-input" value="${esc(state.sourcesQuery)}" placeholder="Filter sources" aria-label="Filter sources" />
              </label>

              <div class="source-section-head">
                <span class="source-section-label">MAIN</span>
              </div>

              <div class="source-card">
                <div class="source-card-row">
                  <button type="button" style="display:flex;align-items:center;gap:12px;flex:1;min-width:0;border:0;background:transparent;padding:0;text-align:left;color:inherit;cursor:pointer;"
                          data-action="select-main-source-from-list" data-src="${esc(mainSrcObj.sourceKey)}">
                    <span class="source-icon-sq" style="background:${mainSrcObj.color};">${esc(mainSrcObj.name.slice(0, 2).toUpperCase())}</span>
                    <div style="min-width:0;">
                      <div style="font-size:16px;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(mainSrcObj.name)}</div>
                      <div style="font-size:12.5px;color:var(--color-text-muted);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(mainSrcObj.repo)}</div>
                    </div>
                  </button>
                  <button type="button" class="source-circle-btn ${pressCls()}" data-action="open-webview" data-url="${esc(mainSrcObj.url)}" aria-label="Open ${esc(mainSrcObj.name)} website">
                    ${ICON.compass}
                  </button>
                  <button type="button" class="source-circle-btn source-circle-btn--danger ${pressCls()}" data-action="remove-source" data-id="${esc(mainSrcObj.id)}" aria-label="Remove ${esc(mainSrcObj.name)}">
                    ${ICON.trash}
                  </button>
                  <button type="button" style="border:0;background:transparent;padding:0;color:var(--color-text-subtle);width:16px;height:16px;display:grid;place-items:center;cursor:pointer;"
                          data-action="select-main-source-from-list" data-src="${esc(mainSrcObj.sourceKey)}" aria-label="Browse ${esc(mainSrcObj.name)}">
                    ${ICON.chevron}
                  </button>
                </div>
                <div class="source-meta-badges">
                  <span class="source-badge source-badge--main">MAIN</span>
                  <span class="source-badge">${esc(mainSrcObj.lang)}</span>
                  <span class="source-badge num">${esc(mainSrcObj.version)}</span>
                  <span class="source-badge">${esc(mainSrcObj.runtime)}</span>
                </div>
              </div>

              <div class="source-section-head">
                <span class="source-section-label">INSTALLED</span>
              </div>

              <div style="display:flex;flex-direction:column;gap:10px;">
                ${
                  otherSources.length === 0
                    ? `<div class="bento-card" style="text-align:center;color:var(--color-text-muted);font-size:13px;">No other sources match "${esc(state.sourcesQuery)}".</div>`
                    : otherSources
                        .map(
                          (s) => `
                  <div class="source-card">
                    <div class="source-card-row">
                      <button type="button" style="display:flex;align-items:center;gap:12px;flex:1;min-width:0;border:0;background:transparent;padding:0;text-align:left;color:inherit;cursor:pointer;"
                              data-action="select-main-source-from-list" data-src="${esc(s.sourceKey)}">
                        <span class="source-icon-sq" style="background:${s.color};">${esc(s.name.slice(0, 2).toUpperCase())}</span>
                        <div style="min-width:0;">
                          <div style="font-size:15.5px;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;display:flex;align-items:center;gap:6px;">
                            <span style="overflow:hidden;text-overflow:ellipsis;">${esc(s.name)}</span>
                            ${s.nsfw ? `<span class="pill-18" style="padding:1px 6px;font-size:9.5px;">18+</span>` : ""}
                          </div>
                          <div class="num" style="font-size:12px;color:var(--color-text-muted);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(s.repo)} / ${esc(s.lang)} / ${esc(s.version)}</div>
                        </div>
                      </button>
                      <button type="button" class="source-circle-btn ${pressCls()}" data-action="pin-main-source" data-id="${esc(s.id)}" aria-label="Pin ${esc(s.name)} as Main source" title="Pin as Main">
                        ${ICON.star}
                      </button>
                      <button type="button" class="source-circle-btn source-circle-btn--danger ${pressCls()}" data-action="remove-source" data-id="${esc(s.id)}" aria-label="Remove ${esc(s.name)}">
                        ${ICON.trash}
                      </button>
                      <button type="button" class="source-circle-btn ${pressCls()}" data-action="open-webview" data-url="${esc(s.url)}" aria-label="Open ${esc(s.name)} website">
                        ${ICON.compass}
                      </button>
                      <button type="button" style="border:0;background:transparent;padding:0;color:var(--color-text-subtle);width:16px;height:16px;display:grid;place-items:center;cursor:pointer;"
                              data-action="select-main-source-from-list" data-src="${esc(s.sourceKey)}" aria-label="Browse ${esc(s.name)}">
                        ${ICON.chevron}
                      </button>
                    </div>
                  </div>
                `
                        )
                        .join("")
                }
              </div>
            `
              : `
              ${
                state.lastSearches.length > 0
                  ? `<div style="display:flex;flex-direction:column;gap:7px;">
                      <div style="display:flex;justify-content:space-between;align-items:center;">
                        <span style="font-size:12.5px;font-weight:600;color:var(--color-text-muted);">Last search</span>
                        <button type="button" style="border:0;background:transparent;color:var(--color-action-text);font-size:12px;font-weight:600;cursor:pointer;" data-action="clear-searches">Clear</button>
                      </div>
                      <div class="chip-wrap">
                        ${state.lastSearches.map((q) => `<button type="button" class="quick-chip ${pressCls()}" data-action="apply-search" data-val="${esc(q)}">${esc(q)}</button>`).join("")}
                      </div>
                    </div>`
                  : ""
              }

              <div style="display:flex;align-items:center;justify-content:space-between;">
                <span style="font-size:12.5px;font-weight:600;color:var(--color-text-muted);">${esc(state.mainSource)} · ${state.searchSort === "popular" ? "Popular" : "Latest"}</span>
                <span class="num" style="font-size:12px;color:var(--color-text-subtle);">${results.length} results</span>
              </div>

              ${
                results.length === 0
                  ? `<div class="bento-card" style="text-align:center;display:flex;flex-direction:column;gap:8px;align-items:center;">
                      <div style="font-weight:600;">No manga match these filters</div>
                      <button type="button" class="btn btn--sm btn--secondary ${pressCls()}" data-action="reset-filters">Reset Filters</button>
                    </div>`
                  : state.searchLayout === "grid"
                  ? `<div class="cover-grid-3">${results.map((m) => renderShelfCard(m, `${m.totalCh} ch · ${m.status}`, null, null)).join("")}</div>`
                  : `<div style="display:flex;flex-direction:column;gap:10px;">
                      ${results
                        .map((m) => {
                          const blurred = isBlurred(m);
                          const added = state.addedIds.has(m.id);
                          return `
                            <div class="search-result-card">
                              <button type="button" class="cover-box ${pressCls("ui-press--surface")}" style="width:58px;border-radius:9px;border:0;padding:0;" data-action="open-manga" data-id="${m.id}">
                                <img src="${m.cover}" alt="" style="${blurred ? "filter:blur(12px);transform:scale(1.15);" : ""}" />
                              </button>
                              <div role="button" tabindex="0" style="min-width:0;cursor:pointer;" data-action="open-manga" data-id="${m.id}">
                                <div class="${blurred ? "blur-title" : ""}" style="font-size:15px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(m.title)}</div>
                                <div style="font-size:12px;color:var(--color-text-muted);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(m.source)} · ${m.totalCh} ch</div>
                                <div style="font-size:11.5px;color:var(--color-text-subtle);margin-top:2px;">${esc([...m.genres, ...m.themes].join(" · "))}</div>
                              </div>
                              <div class="search-result-actions">
                                <button type="button" class="play-circle-btn ${pressCls()}" style="width:34px;height:34px;" data-action="open-reader" data-id="${m.id}" aria-label="Quick read ${esc(m.title)}">
                                  ${ICON.play}
                                </button>
                                <button type="button" class="add-plus-btn ${pressCls()}" data-added="${added}" data-action="toggle-add-lib" data-id="${m.id}" aria-label="${added ? "In library" : "Add to library"}">
                                  ${added ? ICON.check : ICON.plus}
                                </button>
                              </div>
                            </div>
                          `;
                        })
                        .join("")}
                    </div>`
              }
            `
          }
        </div>
      </div>
    `;
  }

  function renderStatsScreen() {
    const list = visibleMangaList();
    const ranked = list.slice().sort((a, b) => b.hours - a.hours);
    const topSeries = ranked[0] || MANGA[0];
    const maxSpark = Math.max(...SPARK);

    return `
      <header class="hero-topbar">
        <div>
          <h1 class="hero-heading">History</h1>
        </div>
        <div class="dual-glass-pill" role="group" aria-label="Stats view">
          <button type="button" class="${pressCls()}" aria-pressed="${state.statsSubView === "bento"}" data-action="set-stats-view" data-val="bento" aria-label="Bento overview">
            ${ICON.calendar}
          </button>
          <button type="button" class="${pressCls()}" aria-pressed="${state.statsSubView === "titles"}" data-action="set-stats-view" data-val="titles" aria-label="Hours per title">
            ${ICON.libLine}
          </button>
        </div>
      </header>

      <div class="app-scroll">
        <div class="screen-body" style="gap:14px;">
          <button type="button" class="recap-card ${pressCls("ui-press--surface")}" data-action="set-stats-view" data-val="titles">
            <div class="recap-mosaic">
              ${list
                .slice(0, 6)
                .map((m) => `<img src="${m.cover}" alt="" style="${isBlurred(m) ? "filter:blur(10px);" : ""}" />`)
                .join("")}
              <span class="recap-mosaic-badge">November 2026</span>
            </div>
            <div class="recap-footer">
              <div>
                <div class="num" style="font-size:17px;font-weight:700;">4,426 <span style="font-size:13px;font-weight:500;color:var(--color-text-muted);">pages</span></div>
                <div class="num" style="font-size:12px;color:var(--color-text-muted);">24h 15m · 148 chapters · 18 series</div>
              </div>
              <span style="width:16px;height:16px;color:var(--color-text-subtle);display:grid;place-items:center;">${ICON.chevron}</span>
            </div>
          </button>

          <div class="streak-banner-pill">
            <div style="display:flex;align-items:center;gap:12px;">
              <span class="flame-halo">${ICON.flame}</span>
              <div>
                <div style="font-size:15.5px;font-weight:700;">14-day reading streak</div>
                <div style="font-size:12px;color:var(--color-text-muted);" class="num">38m read today · 1 weekly freeze active</div>
              </div>
            </div>
          </div>

          ${
            state.statsSubView === "titles"
              ? `
              <div style="display:flex;align-items:center;justify-content:space-between;">
                <span style="font-size:13px;font-weight:600;color:var(--color-text-muted);">Hours spent per title</span>
                <button type="button" class="btn btn--sm btn--secondary ${pressCls()}" style="height:28px;font-size:12px;" data-action="set-stats-view" data-val="bento">Back to Bento</button>
              </div>
              <div class="lib-card-stack">
                ${ranked
                  .filter((m) => m.hours > 0)
                  .map((m) => {
                    const blurred = isBlurred(m);
                    const pct = Math.round((m.hours / topSeries.hours) * 100);
                    return `
                      <button type="button" class="bento-card ${pressCls("ui-press--surface")}" style="border:0;text-align:left;cursor:pointer;display:grid;grid-template-columns:52px minmax(0,1fr);gap:12px;align-items:center;padding:12px;"
                              data-action="open-manga" data-id="${m.id}">
                        <div class="cover-box" style="border-radius:8px;">
                          <img src="${m.cover}" alt="" style="${blurred ? "filter:blur(12px);transform:scale(1.15);" : ""}" />
                        </div>
                        <div style="min-width:0;display:flex;flex-direction:column;gap:5px;">
                          <div style="display:flex;justify-content:space-between;gap:8px;align-items:baseline;">
                            <span class="${blurred ? "blur-title" : ""}" style="font-size:15px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(m.title)}</span>
                            <span class="num" style="font-size:15px;font-weight:700;color:var(--color-action-text);">${m.hours.toFixed(1)}h</span>
                          </div>
                          <div class="num" style="font-size:12px;color:var(--color-text-muted);">${m.readCh} chapters · ${Math.round((m.hours * 60) / Math.max(1, m.readCh))} min/ch avg</div>
                          <div class="slim-progress"><span style="width:${pct}%"></span></div>
                        </div>
                      </button>
                    `;
                  })
                  .join("")}
              </div>
            `
              : `
              <div class="bento-2col">
                <button type="button" class="bento-tile ${pressCls("ui-press--surface")}" data-action="set-stats-view" data-val="titles">
                  <div class="bento-label-row">
                    <span class="bento-label-left">${ICON.clockLine}<span>Time read</span></span>
                    <span style="width:14px;height:14px;">${ICON.chevron}</span>
                  </div>
                  <div class="bento-big-val num" style="margin-top:6px;">154h 32m</div>
                  <div class="sparkline-bars" aria-hidden="true">
                    ${SPARK.map((v, idx) => `<span class="spark-bar ${idx === SPARK.length - 1 ? "spark-bar--today" : ""}" style="height:${Math.max(4, Math.round((v / maxSpark) * 22))}px;"></span>`).join("")}
                  </div>
                </button>

                <div class="bento-tile">
                  <div class="bento-label-row">
                    <span class="bento-label-left">${ICON.book}<span>Pages</span></span>
                  </div>
                  <div class="bento-big-val num">38.4k</div>
                </div>
              </div>

              <div class="bento-2col">
                <button type="button" class="bento-tile ${pressCls("ui-press--surface")}" data-action="open-manga" data-id="${topSeries.id}">
                  <div class="bento-fav-art"><img src="${topSeries.cover}" alt="" /></div>
                  <div class="bento-label-row">
                    <span class="bento-label-left">${ICON.sparkle}<span>Most read</span></span>
                  </div>
                  <div style="z-index:2;margin-top:10px;">
                    <div style="font-size:17.5px;font-weight:700;line-height:1.18;">${esc(topSeries.title)}</div>
                    <div class="num" style="font-size:12px;color:var(--color-action-text);font-weight:600;margin-top:3px;">${topSeries.hours.toFixed(1)} hrs</div>
                  </div>
                </button>

                <div class="bento-tile">
                  <div class="bento-label-row">
                    <span class="bento-label-left">${ICON.calendar}<span>Days read</span></span>
                  </div>
                  <div class="bento-big-val num">312</div>
                </div>
              </div>

              <div class="bento-3col">
                <div class="bento-tile bento-tile--compact">
                  <div class="bento-label-row"><span class="bento-label-left">${ICON.libLine}<span>Titles</span></span></div>
                  <div class="bento-mid-val num">214</div>
                </div>
                <div class="bento-tile bento-tile--compact">
                  <div class="bento-label-row"><span class="bento-label-left">${ICON.bolt}<span>Avg ch/day</span></span></div>
                  <div class="bento-mid-val num">5.4</div>
                </div>
                <div class="bento-tile bento-tile--compact">
                  <div class="bento-label-row"><span class="bento-label-left"><span style="width:13px;height:13px;display:inline-flex;">${ICON.flame}</span><span>Longest</span></span></div>
                  <div class="bento-mid-val num">56d</div>
                </div>
              </div>

              <div class="milestone-card">
                <span class="sparkle-badge">${ICON.sparkle}</span>
                <div style="font-size:13.5px;font-weight:600;line-height:1.32;">
                  You've read 9.4× more words than Moby-Dick so far.
                </div>
              </div>

              <div class="full-hm-card" role="img" aria-label="7-month reading contribution heatmap">
                <div class="full-hm-months" aria-hidden="true">
                  <span>Jun</span><span>Jul</span><span>Aug</span><span>Sep</span><span>Oct</span><span>Nov</span><span>Dec</span>
                </div>
                <div style="display:grid;grid-template-columns:14px minmax(0,1fr);gap:6px;align-items:center;" aria-hidden="true">
                  <div class="hm-day-labels" style="height:92px;"><span>M</span><span>W</span><span>F</span></div>
                  <div class="full-hm-cols">
                    ${FULL_HM.map((col) => `<div class="full-hm-col">${col.map((l) => `<span class="hm-dot" data-l="${l}"></span>`).join("")}</div>`).join("")}
                  </div>
                </div>
                <div class="hm-legend" aria-hidden="true">
                  <span style="background:var(--heat-0);"></span>
                  <span style="background:var(--heat-1);"></span>
                  <span style="background:var(--heat-2);"></span>
                  <span style="background:var(--heat-3);"></span>
                  <span style="background:var(--heat-4);"></span>
                </div>
              </div>

              <section class="section" aria-labelledby="sec-timeline">
                <div class="section-head">
                  <h2 class="section-title" id="sec-timeline">Reading History</h2>
                </div>
                ${HISTORY_TIMELINE.map(
                  (grp) => `
                  <div class="history-date-head">${ICON.calendar}<span>${esc(grp.dateLabel)}</span></div>
                  <div style="display:flex;flex-direction:column;gap:8px;">
                    ${grp.entries
                      .map((ent) => {
                        const m = getManga(ent.mangaId);
                        if (state.nsfwMode === "hide" && m.nsfw) return "";
                        const blurred = isBlurred(m);
                        return `
                          <button type="button" class="history-row ${pressCls("ui-press--surface")}" data-action="open-reader" data-id="${m.id}">
                            <div class="cover-box" style="width:44px;border-radius:8px;">
                              <img src="${m.cover}" alt="" style="${blurred ? "filter:blur(12px);" : ""}" />
                            </div>
                            <div style="min-width:0;">
                              <div class="${blurred ? "blur-title" : ""}" style="font-size:14.5px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(m.title)}</div>
                              <div class="num" style="font-size:12px;color:var(--color-text-muted);">${esc(ent.ch)} · ${esc(ent.dur)}</div>
                            </div>
                            <span class="play-circle-btn" style="width:32px;height:32px;">${ICON.play}</span>
                          </button>
                        `;
                      })
                      .join("")}
                  </div>
                `
                ).join("")}
              </section>
            `
          }
        </div>
      </div>
    `;
  }

  function renderMoreScreen() {
    const themeName = THEMES.find((t) => t.id === state.theme).name;
    const nsfwLabel = state.nsfwMode === "blur" ? "Blur 18+" : state.nsfwMode === "show" ? "Show All" : "Hide 18+";
    const repoCount = SOURCES.filter((s) => state.installedSourceIds.has(s.id) && (state.nsfwMode !== "hide" || !s.nsfw)).length;

    return `
      <header class="hero-topbar">
        <div>
          <h1 class="hero-heading">Settings</h1>
        </div>
      </header>

      <div class="app-scroll">
        <div class="screen-body" style="gap:16px;">
          <div class="ios-settings-group">
            <button type="button" class="ios-settings-row ${pressCls("ui-press--surface")}" data-action="open-settings-sheet" data-val="appearance">
              <span class="settings-row-left">${ICON.palette}<span>Appearance</span></span>
              <span class="settings-row-right"><span>${esc(themeName)}</span>${ICON.chevron}</span>
            </button>
            <button type="button" class="ios-settings-row ${pressCls("ui-press--surface")}" data-action="open-settings-sheet" data-val="reader">
              <span class="settings-row-left">${ICON.book}<span>Reader</span></span>
              <span class="settings-row-right"><span>${esc(currentModeLabel())}</span>${ICON.chevron}</span>
            </button>
            <button type="button" class="ios-settings-row ${pressCls("ui-press--surface")}" data-action="open-sources">
              <span class="settings-row-left">${ICON.globe}<span>Sources</span></span>
              <span class="settings-row-right"><span class="num">${repoCount} repos</span>${ICON.chevron}</span>
            </button>
            <button type="button" class="ios-settings-row ${pressCls("ui-press--surface")}" data-action="open-settings-sheet" data-val="storage">
              <span class="settings-row-left">${ICON.database}<span>Storage</span></span>
              <span class="settings-row-right"><span class="num">1.4 GB</span>${ICON.chevron}</span>
            </button>
            <button type="button" class="ios-settings-row ${pressCls("ui-press--surface")}" data-action="open-settings-sheet" data-val="sync">
              <span class="settings-row-left">${ICON.cloud}<span>Sync</span></span>
              <span class="settings-row-right"><span>iCloud · On</span>${ICON.chevron}</span>
            </button>
            <button type="button" class="ios-settings-row ${pressCls("ui-press--surface")}" data-action="open-settings-sheet" data-val="servers">
              <span class="settings-row-left">${ICON.server}<span>Komga &amp; Suwayomi</span></span>
              <span class="settings-row-right"><span>Connected</span>${ICON.chevron}</span>
            </button>
            <button type="button" class="ios-settings-row ${pressCls("ui-press--surface")}" data-action="open-settings-sheet" data-val="tracking">
              <span class="settings-row-left">${ICON.listCheck}<span>Tracking</span></span>
              <span class="settings-row-right"><span>AniList</span>${ICON.chevron}</span>
            </button>
            <button type="button" class="ios-settings-row ${pressCls("ui-press--surface")}" data-action="open-settings-sheet" data-val="privacy">
              <span class="settings-row-left">${ICON.shield}<span>18+ &amp; Privacy</span></span>
              <span class="settings-row-right"><span>${nsfwLabel}</span>${ICON.chevron}</span>
            </button>
          </div>

          <div class="settings-standalone-card" id="sec-backup">
            <button type="button" class="ios-settings-row ${pressCls("ui-press--surface")}" data-action="open-settings-sheet" data-val="backup">
              <span class="settings-row-left">${ICON.upload}<span>Backup &amp; Import (.tmb)</span></span>
              <span class="settings-row-right"><span>Ready</span>${ICON.chevron}</span>
            </button>
          </div>

          <div class="settings-standalone-card">
            <button type="button" class="ios-settings-row ${pressCls("ui-press--surface")}" data-action="open-settings-sheet" data-val="about">
              <span class="settings-row-left">${ICON.info}<span>About Genesis</span></span>
              <span class="settings-row-right"><span class="num">0.1.0</span>${ICON.chevron}</span>
            </button>
          </div>
        </div>
      </div>
    `;
  }

  function renderConflictBento() {
    return `
      <div class="conflict-bento" aria-label="Backup conflict resolution">
        <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:8px;">
          <div>
            <div style="font-weight:700;font-size:15px;">${esc(state.importFileName)}</div>
            <div class="num" style="font-size:12px;color:var(--color-text-muted);display:flex;gap:8px;flex-wrap:wrap;margin-top:2px;">
              <span>148 new</span>
              <span>62 merged</span>
              <span style="color:var(--color-action-text);font-weight:600;">3 conflicts</span>
            </div>
          </div>
          <span class="status-chip status-chip--unopened" style="margin:0;white-space:nowrap;flex:none;">SQLite .tmb</span>
        </div>

        <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:6px;">
          ${[
            { id: "smart", label: "Smart Merge" },
            { id: "keep", label: "Keep Mine" },
            { id: "backup", label: "Prefer Backup" },
          ]
            .map(
              (s) => `
            <button type="button" class="btn btn--sm ${state.importStrategy === s.id ? "btn--primary" : "btn--secondary"} ${pressCls()}"
                    data-action="set-strategy" data-val="${s.id}">${s.label}</button>
          `
            )
            .join("")}
        </div>

        <div style="display:flex;flex-direction:column;gap:6px;">
          <div style="display:flex;justify-content:space-between;font-size:12.5px;font-weight:600;">
            <span>1. Ashen Crown: Progress Regression</span>
            <span style="color:var(--color-text-muted);">7 ch behind</span>
          </div>
          <div class="conflict-pair">
            <button type="button" class="conflict-option ${pressCls()}" aria-pressed="${state.conflicts.progress === "local"}" data-action="pick-conflict" data-key="progress" data-val="local">
              <span style="font-weight:700;font-size:12.5px;">Keep Local</span>
              <span class="num" style="font-size:11.5px;color:var(--color-text-muted);">Ch. 48 · Page 16</span>
            </button>
            <button type="button" class="conflict-option ${pressCls()}" aria-pressed="${state.conflicts.progress === "backup"}" data-action="pick-conflict" data-key="progress" data-val="backup">
              <span style="font-weight:700;font-size:12.5px;">Use .tmb Backup</span>
              <span class="num" style="font-size:11.5px;color:var(--color-text-muted);">Ch. 41 · Read</span>
            </button>
          </div>
        </div>

        <div style="display:flex;flex-direction:column;gap:6px;">
          <div style="display:flex;justify-content:space-between;font-size:12.5px;font-weight:600;">
            <span>2. Tidebound: Cross-Source Match</span>
            <span style="color:var(--color-text-muted);">MD5 Alias</span>
          </div>
          <div class="conflict-pair">
            <button type="button" class="conflict-option ${pressCls()}" aria-pressed="${state.conflicts.duplicate === "merge"}" data-action="pick-conflict" data-key="duplicate" data-val="merge">
              <span style="font-weight:700;font-size:12.5px;">Union Chapters</span>
              <span class="num" style="font-size:11.5px;color:var(--color-text-muted);">Ch. 1–84 combined</span>
            </button>
            <button type="button" class="conflict-option ${pressCls()}" aria-pressed="${state.conflicts.duplicate === "separate"}" data-action="pick-conflict" data-key="duplicate" data-val="separate">
              <span style="font-weight:700;font-size:12.5px;">Keep Two Entries</span>
              <span style="font-size:11.5px;color:var(--color-text-muted);">JS + Suwayomi</span>
            </button>
          </div>
        </div>

        <button type="button" class="cta-continue-btn ${pressCls()}" style="margin-top:2px;border-radius:14px;" data-action="apply-import">
          ${ICON.check}
          <span>Apply Smart Merge (Auto-Snapshot)</span>
        </button>
      </div>
    `;
  }

  function renderDetailsScreen() {
    const m = getManga(state.selectedMangaId);
    const blurred = isBlurred(m);
    const added = state.addedIds.has(m.id);
    const activeTeam = state.selectedTeam === "auto" ? m.bestTeam : state.selectedTeam === "all" ? null : state.selectedTeam;
    const teamCycle = ["CinderScans", "AshTranslators", "ShadowMTL"];

    let chapters = [];
    for (let c = m.totalCh; c >= Math.max(1, m.totalCh - 10); c--) {
      const team = activeTeam || teamCycle[(m.totalCh - c) % teamCycle.length];
      const isBm = state.bookmarkedPages.has(`${m.id}:16`) && c === m.currentCh;
      chapters.push({
        num: c,
        read: c <= m.readCh,
        current: c === m.currentCh,
        downloaded: m.downloaded && c >= m.currentCh - 2,
        bookmarked: isBm,
        team,
        date: c === m.totalCh ? "Dec 8, 2026" : c === m.totalCh - 1 ? "Dec 6, 2026" : `${(m.totalCh - c) * 4}d ago`,
      });
    }

    chapters = chapters.filter((ch) => {
      if (state.chapterFilterUnread && ch.read) return false;
      if (state.chapterFilterDownloaded && !ch.downloaded) return false;
      if (state.chapterFilterBookmarked && !ch.bookmarked) return false;
      if (state.chapterQuery.trim() && !`ch. ${ch.num} ${ch.team}`.toLowerCase().includes(state.chapterQuery.toLowerCase())) return false;
      return true;
    });

    if (!state.chapterSortDesc) chapters.reverse();

    const tags = [...m.genres, ...m.themes];
    const hrsInt = Math.floor(m.hours);
    const minsInt = Math.round((m.hours - hrsInt) * 60);

    return `
      <div class="app-scroll app-scroll--compact-bottom">
        <div class="details-backdrop">
          <div class="details-backdrop-bg" style="background-image:url('${m.cover}');"></div>
          <div class="details-content">
            <div style="display:flex;justify-content:space-between;align-items:center;">
              <button type="button" class="circle-glass-btn circle-glass-btn--over-art ${pressCls()}" data-action="back" aria-label="Back">
                ${ICON.back}
              </button>
              <div class="joined-glass-capsule">
                <button type="button" class="${pressCls()}" data-action="toast" data-msg="Queued unread chapters for offline download." aria-label="Download chapters">
                  ${ICON.dlCircle}
                </button>
                <button type="button" class="${pressCls()}" data-action="open-chapter-sheet" aria-label="More options and scanlation team">
                  ${ICON.moreDots}
                </button>
              </div>
            </div>

            <!-- Hero Poster Block (IMG_1131.PNG) -->
            <div style="display:grid;grid-template-columns:108px minmax(0,1fr);gap:15px;align-items:start;margin-top:4px;">
              <div class="cover-box" style="box-shadow:0 12px 28px rgba(0,0,0,0.48);">
                <img src="${m.cover}" alt="${esc(m.title)} cover" style="${blurred ? "filter:blur(16px);transform:scale(1.15);" : ""}" />
              </div>
              <div style="display:flex;flex-direction:column;gap:4px;min-width:0;">
                <h1 class="${blurred ? "blur-title" : ""}" style="margin:0;font-size:21px;font-weight:700;line-height:1.18;letter-spacing:-0.02em;">${esc(m.title)}</h1>
                <div style="font-size:13.5px;color:var(--color-text-muted);font-weight:500;">${esc(m.authorNormal)}</div>
                <div style="font-size:12.5px;color:var(--color-text-muted);display:flex;align-items:center;gap:5px;margin-top:2px;">
                  <span style="width:13px;height:13px;display:inline-flex;">${ICON.clockLine}</span>
                  <span>${esc(m.status)} · ${esc(m.sourceKey)} (EN)</span>
                </div>
                <div class="num" style="font-size:12.5px;color:var(--color-text-muted);display:flex;align-items:center;gap:5px;">
                  <span style="width:13px;height:13px;display:inline-flex;">${ICON.book}</span>
                  <span>${hrsInt} h ${minsInt} m</span>
                </div>
                <button type="button" style="border:0;background:transparent;padding:0;text-align:left;font-size:11.5px;color:var(--color-text-subtle);word-break:break-all;cursor:pointer;margin-top:2px;" data-action="open-webview" data-url="${esc(m.siteUrl)}">
                  https://${esc(m.siteUrl)}
                </button>
              </div>
            </div>

            <div style="display:flex;justify-content:center;">
              <button type="button" class="btn btn--sm ${pressCls()}" style="background:transparent;color:var(--color-text);" data-action="global-search-title" data-title="${esc(m.title)}">
                ${ICON.search}
                <span>Global Search</span>
              </button>
            </div>

            <!-- 3-Column Action Bar (IMG_1131.PNG) -->
            <div class="details-action-bar">
              <button type="button" class="details-action-btn ${pressCls()}" data-action="toggle-add-lib" data-id="${m.id}">
                <span style="color:${added ? "var(--color-action-text)" : "var(--color-text-muted)"};display:inline-flex;">${added ? ICON.heart : ICON.heartLine}</span>
                <span>${added ? "In library" : "Add to library"}</span>
              </button>
              <button type="button" class="details-action-btn ${pressCls()}" data-action="toast" data-msg="Tracker synced: ${esc(m.tracker)}">
                <span style="color:var(--color-text-muted);display:inline-flex;">${ICON.refresh}</span>
                <span>Tracking</span>
              </button>
              <button type="button" class="details-action-btn ${pressCls()}" data-action="open-webview" data-url="${esc(m.siteUrl)}">
                <span style="color:var(--color-text-muted);display:inline-flex;">${ICON.globe}</span>
                <span>Web View</span>
              </button>
            </div>
          </div>
        </div>

        <div class="screen-body" style="gap:14px;">
          <!-- Expandable Description + Tag Chips -->
          <div>
            <button type="button" class="reader-sheet-row" style="padding:2px 0;" data-action="toggle-synopsis">
              <span style="font-size:13.5px;color:var(--color-text-muted);line-height:1.45;${state.synopsisExpanded ? "" : "display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;"}">
                ${esc(m.synopsis)}
              </span>
              <span style="width:16px;height:16px;color:var(--color-text-muted);flex:none;transform:${state.synopsisExpanded ? "rotate(180deg)" : "none"};">${ICON.chevDown}</span>
            </button>
            <div style="display:flex;gap:7px;overflow-x:auto;padding-top:10px;scrollbar-width:none;">
              ${tags.map((t) => `<button type="button" class="outline-tag-chip ${pressCls()}" data-action="search-tag" data-tag="${esc(t)}">${esc(t)}</button>`).join("")}
            </div>
          </div>

          <button type="button" class="cta-continue-btn ${pressCls()}" data-action="open-reader" data-id="${m.id}">
            <span class="num">${m.readCh === 0 ? "Start reading Ch. 1" : `Continue reading Ch. ${m.currentCh}`}</span>
          </button>

          <!-- Chapters Header + Scanlation Team Indicator + Search/Download/Filter Icons -->
          <section class="section" style="gap:6px;">
            <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;">
              <div>
                <h2 class="section-title num">${m.totalCh} Chapters</h2>
                <button type="button" style="border:0;background:transparent;padding:0;font-size:12px;color:var(--color-action-text);font-weight:600;cursor:pointer;" data-action="open-chapter-sheet">
                  Team: ${state.selectedTeam === "auto" ? `Auto · ${esc(m.bestTeam)}` : state.selectedTeam === "all" ? "All Teams" : esc(state.selectedTeam)} ⌄
                </button>
              </div>
              <div style="display:flex;align-items:center;gap:4px;">
                <button type="button" class="circle-glass-btn ${pressCls()}" style="width:34px;height:34px;background:transparent;box-shadow:none;" data-action="toggle-ch-search" aria-label="Search chapters">
                  ${ICON.search}
                </button>
                <button type="button" class="circle-glass-btn ${pressCls()}" style="width:34px;height:34px;background:transparent;box-shadow:none;" data-action="toast" data-msg="Downloading ${chapters.length} matching chapters." aria-label="Download chapters">
                  ${ICON.dlCircle}
                </button>
                <button type="button" class="circle-glass-btn ${pressCls()}" style="width:34px;height:34px;background:transparent;box-shadow:none;" data-action="open-chapter-sheet" aria-label="Filter chapters and scanlation teams">
                  ${ICON.filterLines}
                </button>
              </div>
            </div>

            ${
              state.chapterQueryOpen
                ? `<label class="glass-search ui-field" style="height:36px;margin:4px 0;">
                    ${ICON.search}
                    <input type="search" id="ch-search" value="${esc(state.chapterQuery)}" placeholder="Filter chapters or team..." aria-label="Filter chapters" />
                  </label>`
                : ""
            }

            <div>
              ${chapters
                .map(
                  (ch) => `
                <button type="button" class="chapter-row-flat ${pressCls("ui-press--surface")}" style="${ch.read ? "opacity:0.54;" : ""}"
                        data-action="open-reader" data-id="${m.id}" data-ch="${ch.num}">
                  <div style="min-width:0;">
                    <div class="num" style="font-size:14.5px;font-weight:600;">Ch. ${ch.num}</div>
                    <div class="num" style="font-size:12px;color:var(--color-text-muted);margin-top:2px;">
                      ${esc(ch.date)}${ch.current ? ` · Page: ${m.currentPage}` : ""} · ${esc(ch.team)}
                    </div>
                  </div>
                  <span style="width:20px;height:20px;color:${ch.downloaded ? "var(--color-action-text)" : "var(--color-text-muted)"};flex:none;">${ICON.dlCircle}</span>
                </button>
              `
                )
                .join("")}
            </div>
          </section>
        </div>
      </div>
    `;
  }

  function renderMangaPageSVG(pageNum, title) {
    return `
      <svg class="reader-canvas-svg" viewBox="0 0 393 852" preserveAspectRatio="xMidYMid slice" role="img" aria-label="${esc(title)} sample manga page ${pageNum}">
        <defs>
          <pattern id="rd-tone" width="5" height="5" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
            <circle cx="2.5" cy="2.5" r="1.15" fill="#18181b" fill-opacity="0.28"/>
          </pattern>
        </defs>
        <rect width="393" height="852" fill="#f5f1e6"/>
        <!-- Top Sky / Citadel Panel -->
        <polygon points="10,12 383,12 383,266 10,236" fill="#18181c" stroke="#111" stroke-width="3.5"/>
        <circle cx="295" cy="112" r="46" fill="#d93648" opacity="0.92"/>
        <path d="M18 232 L 116 122 L 192 184 L 268 102 L 380 202 L 380 264 L 10 236 Z" fill="#0d0d10"/>
        <rect x="24" y="96" width="160" height="56" rx="26" fill="#ffffff" stroke="#111" stroke-width="2.4"/>
        <text x="104" y="121" text-anchor="middle" fill="#111" font-size="11.5" font-weight="700" font-family="sans-serif">THE THIRD SHRINE</text>
        <text x="104" y="138" text-anchor="middle" fill="#111" font-size="11.5" font-weight="700" font-family="sans-serif">IS STILL BURNING.</text>

        <!-- Middle Left Screentone Knight Panel -->
        <polygon points="10,248 228,266 210,554 10,554" fill="#ece7da" stroke="#111" stroke-width="3.5"/>
        <polygon points="10,248 228,266 210,554 10,554" fill="url(#rd-tone)"/>
        <path d="M54 554 L 78 364 Q 116 328 154 364 L 178 554 Z" fill="#18181b"/>
        <circle cx="116" cy="332" r="30" fill="#18181b"/>
        <path d="M90 322 L 142 322 L 134 298 L 116 312 L 98 298 Z" fill="#d4d4d8" stroke="#111" stroke-width="1.8"/>

        <!-- Middle Right Action Burst Panel -->
        <polygon points="240,268 383,280 383,554 222,554" fill="#ffffff" stroke="#111" stroke-width="3.5"/>
        <line x1="242" y1="278" x2="306" y2="412" stroke="#111" stroke-width="1.6"/>
        <line x1="380" y1="286" x2="310" y2="412" stroke="#111" stroke-width="1.6"/>
        <line x1="380" y1="396" x2="314" y2="412" stroke="#111" stroke-width="1.6"/>
        <line x1="230" y1="534" x2="302" y2="416" stroke="#111" stroke-width="1.6"/>
        <ellipse cx="305" cy="408" rx="60" ry="44" fill="#ffffff" stroke="#111" stroke-width="2.4"/>
        <text x="305" y="403" text-anchor="middle" fill="#111" font-size="11.5" font-weight="700" font-family="sans-serif">HOLD THE</text>
        <text x="305" y="420" text-anchor="middle" fill="#111" font-size="11.5" font-weight="700" font-family="sans-serif">EAST GATE!</text>

        <!-- Bottom Wide Horizon Panel -->
        <rect x="10" y="568" width="373" height="270" fill="#141418" stroke="#111" stroke-width="3.5"/>
        <path d="M10 742 Q 190 660 383 734 L 383 838 L 10 838 Z" fill="#272730"/>
        <rect x="234" y="592" width="128" height="48" rx="22" fill="#ffffff" stroke="#111" stroke-width="2.4"/>
        <text x="298" y="620" text-anchor="middle" fill="#111" font-size="12" font-weight="700" font-family="sans-serif">PAGE ${pageNum}</text>
      </svg>
    `;
  }

  function renderReaderOverlay() {
    const m = getManga(state.selectedMangaId);
    const bmKey = `${m.id}:${state.readerPage}`;
    const isBookmarked = state.bookmarkedPages.has(bmKey);
    const activeTeam = state.selectedTeam === "auto" ? m.bestTeam : state.selectedTeam === "all" ? m.bestTeam : state.selectedTeam;
    const chapterNums = [];
    for (let c = m.totalCh; c >= Math.max(1, m.totalCh - 7); c--) chapterNums.push(c);

    return `
      <div class="reader-view" data-hud="${state.readerHud}" style="--reader-bg:${readerBgHex()};--reader-side-pad:${state.readerSidePad}%;">
        <div class="reader-canvas" data-action="toggle-hud" style="filter:brightness(${state.readerBrightness / 100});" title="Tap center to hide/show HUD">
          ${renderMangaPageSVG(state.readerPage, m.title)}
        </div>

        <!-- Minimal Top HUD (Arrow-only Back, Ch. + Team Pill, More ...) -->
        <div class="reader-hud-top">
          <button type="button" class="circle-glass-btn circle-glass-btn--over-art ${pressCls()}" data-action="close-reader" aria-label="Back to series">
            ${ICON.back}
          </button>

          <button type="button" class="reader-ch-pill ${pressCls()}" data-action="toggle-ch-dropdown">
            <div style="text-align:center;">
              <div class="num" style="font-size:13.5px;font-weight:700;line-height:1.15;">Ch. ${m.currentCh}</div>
              <div style="font-size:10.5px;color:rgba(255,255,255,0.68);line-height:1.1;">${esc(activeTeam)}</div>
            </div>
            ${ICON.chevDown}
          </button>

          <button type="button" class="circle-glass-btn circle-glass-btn--over-art ${pressCls()}" data-action="open-reader-sheet" data-sheet="more" aria-label="Chapter web actions">
            ${ICON.moreDots}
          </button>
        </div>

        ${
          state.chapterDropdownOpen
            ? `<div class="chapter-dropdown" role="menu" aria-label="Jump to chapter">
                ${chapterNums
                  .map(
                    (c) => `
                  <button type="button" role="menuitem" aria-current="${c === m.currentCh}" data-action="jump-chapter" data-ch="${c}">
                    <span class="num">Chapter ${c}</span>
                    <span style="opacity:0.7;font-size:11.5px;">${c <= m.readCh ? "Read" : c === m.currentCh ? "Current" : "New"}</span>
                  </button>
                `
                  )
                  .join("")}
              </div>`
            : ""
        }

        <!-- Minimal Bottom HUD (NO reading-mode bar here; Bookmark + Gear + Scrubber only) -->
        <div class="reader-hud-bottom-wrap">
          <div class="reader-aux-row">
            <button type="button" class="circle-glass-btn circle-glass-btn--over-art ${pressCls()}" style="background:${isBookmarked ? "var(--color-action)" : "rgba(24,24,28,0.78)"};" data-action="toggle-bookmark" aria-label="Bookmark page">
              ${isBookmarked ? ICON.bookmarkFill : ICON.bookmark}
            </button>
            <button type="button" class="circle-glass-btn circle-glass-btn--over-art ${pressCls()}" style="background:rgba(24,24,28,0.78);" data-action="open-reader-sheet" data-sheet="settings" aria-label="Reader settings">
              ${ICON.gear}
            </button>
          </div>

          <div class="reader-scrubber-row">
            <button type="button" class="circle-glass-btn circle-glass-btn--over-art ${pressCls()}" style="width:40px;height:40px;background:rgba(24,24,28,0.78);" data-action="step-chapter" data-dir="-1" aria-label="Previous chapter">
              ${ICON.back}
            </button>
            <div class="reader-scrubber-pill">
              <span class="num" style="font-size:12px;font-weight:600;width:22px;">${state.readerPage}</span>
              <input type="range" id="reader-slider" min="1" max="${m.totalPages}" value="${state.readerPage}"
                     style="flex:1;accent-color:var(--color-action);direction:${state.readerMode.includes("rtl") || state.readerMode === "default" ? "rtl" : "ltr"};"
                     aria-label="Page scrubber" />
              <span class="num" style="font-size:12px;font-weight:600;width:22px;text-align:right;">${m.totalPages}</span>
            </div>
            <button type="button" class="circle-glass-btn circle-glass-btn--over-art ${pressCls()}" style="width:40px;height:40px;background:rgba(24,24,28,0.78);" data-action="step-chapter" data-dir="1" aria-label="Next chapter">
              ${ICON.chevron}
            </button>
          </div>
        </div>

        ${state.readerSheet === "settings" ? renderReaderSettingsSheet(m) : ""}
        ${state.readerSheet === "mode" ? renderReadingModeDialog() : ""}
        ${state.readerSheet === "more" ? renderReaderMorePopover(m) : ""}
      </div>
    `;
  }

  function renderReaderSettingsSheet(m) {
    return `
      <div class="modal-scrim" data-action="close-reader-sheet">
        <div class="quick-sheet quick-sheet--dark" onclick="event.stopPropagation()" aria-label="Reader settings">
          <div class="sheet-grabber"></div>

          <button type="button" class="reader-sheet-row ${pressCls("ui-press--on-dark")}" data-action="open-reader-sheet" data-sheet="mode">
            <div class="reader-sheet-row-left">
              ${ICON.readerModeDoc}
              <div>
                <div style="font-size:15px;font-weight:600;">Reading Mode</div>
                <div style="font-size:12.5px;color:#a1a1aa;">${esc(currentModeLabel())}</div>
              </div>
            </div>
            <span style="width:16px;height:16px;color:#a1a1aa;">${ICON.chevron}</span>
          </button>

          <button type="button" class="reader-sheet-row ${pressCls("ui-press--on-dark")}" data-action="cycle-rotation">
            <div class="reader-sheet-row-left">
              ${ICON.rotatePhone}
              <div>
                <div style="font-size:15px;font-weight:600;">Rotation</div>
                <div style="font-size:12.5px;color:#a1a1aa;">${esc(state.readerRotation)}</div>
              </div>
            </div>
          </button>

          <div class="reader-sheet-row">
            <div class="reader-sheet-row-left">
              ${ICON.tapHand}
              <div>
                <div style="font-size:15px;font-weight:600;">Tap zones</div>
                <div style="font-size:12.5px;color:#a1a1aa;">${state.readerTapZones ? "Enabled (left / right edges)" : "Disabled"}</div>
              </div>
            </div>
            <button type="button" class="ui-switch ui-focus" role="switch" aria-checked="${state.readerTapZones}" aria-label="Toggle tap zones" data-action="toggle-tapzones"></button>
          </div>

          <button type="button" class="reader-sheet-row ${pressCls("ui-press--on-dark")}" data-action="cycle-reader-bg">
            <div class="reader-sheet-row-left">
              ${ICON.moon}
              <div>
                <div style="font-size:15px;font-weight:600;">Background color</div>
                <div style="font-size:12.5px;color:#a1a1aa;">${esc(state.readerBg)}</div>
              </div>
            </div>
          </button>

          <div style="display:flex;flex-direction:column;gap:8px;padding:4px 0;">
            <div style="display:flex;align-items:center;justify-content:space-between;">
              <div class="reader-sheet-row-left">
                ${ICON.paddingBox}
                <span style="font-size:15px;font-weight:600;">Side padding</span>
              </div>
              <button type="button" class="circle-glass-btn ui-press ui-press--on-dark ui-focus" style="width:30px;height:30px;background:transparent;box-shadow:none;color:#d4d4dc;" data-action="reset-sidepad" aria-label="Reset side padding">
                ${ICON.refresh}
              </button>
            </div>
            <div style="display:flex;align-items:center;gap:12px;padding-left:34px;">
              <input type="range" id="reader-sidepad" min="0" max="25" value="${state.readerSidePad}" style="flex:1;accent-color:#8b95ff;" aria-label="Side padding percentage" />
              <span class="num" style="font-size:13px;color:#a1a1aa;width:34px;text-align:right;">${state.readerSidePad}%</span>
            </div>
          </div>

          <div class="reader-sheet-row">
            <div class="reader-sheet-row-left">
              ${ICON.crop}
              <span style="font-size:15px;font-weight:600;">Crop borders</span>
            </div>
            <button type="button" class="ui-switch ui-focus" role="switch" aria-checked="${state.readerCropBorders}" aria-label="Crop borders" data-action="toggle-crop"></button>
          </div>

          <div class="reader-sheet-row">
            <div class="reader-sheet-row-left">
              ${ICON.scrollCircle}
              <div>
                <div style="font-size:15px;font-weight:600;">Autoscroll</div>
                <div style="font-size:12.5px;color:#a1a1aa;">${state.readerAutoScroll ? "Active" : "Disabled"}</div>
              </div>
            </div>
            <button type="button" class="ui-switch ui-focus" role="switch" aria-checked="${state.readerAutoScroll}" aria-label="Autoscroll" data-action="toggle-autoscroll"></button>
          </div>

          <button type="button" class="reader-sheet-row ${pressCls("ui-press--on-dark")}" data-action="open-webview" data-url="${esc(m.siteUrl)}/chapter-${m.currentCh}">
            <div class="reader-sheet-row-left">
              ${ICON.globe}
              <div>
                <div style="font-size:15px;font-weight:600;">Open Chapter on Website</div>
                <div style="font-size:12px;color:#a1a1aa;">https://${esc(m.siteUrl)}/chapter-${m.currentCh}</div>
              </div>
            </div>
          </button>
        </div>
      </div>
    `;
  }

  function renderReadingModeDialog() {
    return `
      <div class="modal-scrim modal-scrim--center" data-action="open-reader-sheet" data-sheet="settings">
        <div class="radio-dialog" onclick="event.stopPropagation()" role="dialog" aria-label="Reading Mode">
          <h2 style="margin:0 0 8px;font-size:20px;font-weight:700;">Reading Mode</h2>
          ${READING_MODES.map(
            (rm) => `
            <button type="button" class="radio-option-row" role="radio" aria-checked="${state.readerMode === rm.id}" data-action="pick-reading-mode" data-val="${rm.id}">
              <div style="display:flex;align-items:center;gap:14px;">
                <span class="radio-circle"></span>
                <div>
                  <div style="font-size:15px;font-weight:500;">${esc(rm.label)}</div>
                  ${rm.sub ? `<div style="font-size:12.5px;color:#a1a1aa;">${esc(rm.sub)}</div>` : ""}
                </div>
              </div>
              <span style="width:18px;height:18px;opacity:0.75;">${ICON.readerModeDoc}</span>
            </button>
          `
          ).join("")}
          <div style="display:flex;justify-content:flex-end;margin-top:6px;">
            <button type="button" class="btn btn--sm" style="background:transparent;color:#8b95ff;" data-action="open-reader-sheet" data-sheet="settings">Cancel</button>
          </div>
        </div>
      </div>
    `;
  }

  function renderReaderMorePopover(m) {
    return `
      <div class="modal-scrim" style="background:rgba(0,0,0,0.45);" data-action="close-reader-sheet">
        <div class="popover-menu-card" onclick="event.stopPropagation()" role="menu">
          <button type="button" role="menuitem" data-action="open-webview" data-url="${esc(m.siteUrl)}/chapter-${m.currentCh}">
            ${ICON.globe}
            <span>Open Chapter on Website</span>
          </button>
          <button type="button" role="menuitem" data-action="toast" data-msg="Saved Page ${state.readerPage} to Photos.">
            ${ICON.dlCircle}
            <span>Save Current Page</span>
          </button>
          <button type="button" role="menuitem" data-action="open-reader-sheet" data-sheet="settings">
            ${ICON.gear}
            <span>Reader Settings</span>
          </button>
        </div>
      </div>
    `;
  }

  function renderModals() {
    if (state.sourceModal) {
      return `
        <div class="modal-scrim" data-action="close-source-modal">
          <div class="quick-sheet" onclick="event.stopPropagation()" aria-label="${state.sourceModal === "add" ? "Add Repository" : "Manage Repositories"}">
            <div class="sheet-grabber"></div>
            <div style="display:flex;justify-content:space-between;align-items:center;">
              <h2 style="margin:0;font-size:18px;font-weight:700;">${state.sourceModal === "add" ? "Add Source Repo" : "Manage Repositories"}</h2>
              <button type="button" class="btn btn--sm btn--secondary ${pressCls()}" data-action="close-source-modal">Done</button>
            </div>
            ${
              state.sourceModal === "add"
                ? `<div style="display:flex;flex-direction:column;gap:10px;">
                    <label class="glass-search ui-field" style="background:var(--color-surface-2);">
                      <input type="url" placeholder="https://example.org/index.min.json or Suwayomi URL..." aria-label="Repository URL" />
                    </label>
                    <div class="bento-card" style="background:var(--color-surface-2);font-size:12.5px;color:var(--color-text-muted);line-height:1.45;">
                      Genesis ships with zero bundled repos. Paste a Genesis JS index, Suwayomi server address, Komga URL, or OPDS catalog to install sources.
                    </div>
                    <button type="button" class="cta-continue-btn ${pressCls()}" data-action="toast" data-msg="Repository verified & added.">Verify &amp; Add Repo</button>
                  </div>`
                : `<div style="display:flex;flex-direction:column;gap:8px;">
                    ${["Suwayomi Bridge · 192.168.1.40", "Genesis JS Official Spec", "Komga Home NAS · 312 vols", "Public OPDS Catalog"]
                      .map(
                        (r) => `<div style="padding:11px 12px;border-radius:14px;background:var(--color-surface-2);display:flex;justify-content:space-between;align-items:center;font-size:13.5px;font-weight:600;">
                          <span>${r}</span>
                          <span style="color:var(--color-success);font-size:12px;">Active</span>
                        </div>`
                      )
                      .join("")}
                  </div>`
            }
          </div>
        </div>
      `;
    }

    if (state.settingsSheet) {
      const s = state.settingsSheet;
      const fontLabel = state.font === "rounded" ? "SF Rounded" : state.font === "serif" ? "New York Serif" : "SF Pro";
      let sheetTitle = "Settings";
      let sheetBody = "";

      if (s === "appearance") {
        sheetTitle = "Appearance";
        sheetBody = `
          <div style="display:flex;justify-content:space-between;align-items:baseline;">
            <span style="font-size:14px;font-weight:600;">Theme Palette</span>
            <span style="font-size:12px;color:var(--color-text-muted);">${esc(THEMES.find((t) => t.id === state.theme).note)}</span>
          </div>
          <div class="theme-grid" role="group" aria-label="Color theme">
            ${THEMES.map(
              (t) => `
              <button type="button" class="theme-swatch-btn ${pressCls()}" aria-pressed="${state.theme === t.id}"
                      data-action="set-theme" data-pick-theme="${t.id}">
                <span class="swatch-orb" style="background:${t.bg};--orb-accent:${t.accent};--orb-bg:${t.bg};"></span>
                <span>${t.name}</span>
              </button>
            `
            ).join("")}
          </div>
          <button type="button" class="ios-settings-row ${pressCls("ui-press--surface")}" style="padding:12px 14px;border-radius:14px;background:var(--color-surface-2);border:0;" data-action="cycle-font">
            <span style="font-weight:600;font-size:14px;">Reader &amp; UI Font</span>
            <span class="settings-row-right"><span>${fontLabel}</span>${ICON.chevron}</span>
          </button>
        `;
      } else if (s === "reader") {
        sheetTitle = "Default Reader Preferences";
        sheetBody = `
          <div style="display:flex;align-items:center;justify-content:space-between;gap:12px;">
            <div>
              <div style="font-size:14.5px;font-weight:600;">Auto-Select Best Scanlation Team</div>
              <div style="font-size:12px;color:var(--color-text-muted);">Ranks verified groups &amp; completeness automatically while keeping per-series override</div>
            </div>
            <button type="button" class="ui-switch ui-focus" role="switch" aria-checked="${state.autoBestScanlation}" aria-label="Auto-select best scanlation team" data-action="toggle-auto-team"></button>
          </div>
          <div style="display:flex;align-items:center;justify-content:space-between;gap:12px;">
            <div>
              <div style="font-size:14.5px;font-weight:600;">Tap Zones</div>
              <div style="font-size:12px;color:var(--color-text-muted);">Left / right edge tap navigation</div>
            </div>
            <button type="button" class="ui-switch ui-focus" role="switch" aria-checked="${state.readerTapZones}" aria-label="Toggle tap zones" data-action="toggle-tapzones"></button>
          </div>
          <button type="button" class="ios-settings-row ${pressCls("ui-press--surface")}" style="padding:12px 14px;border-radius:14px;background:var(--color-surface-2);border:0;" data-action="cycle-rotation">
            <span style="font-weight:600;font-size:14px;">Rotation</span>
            <span class="settings-row-right"><span>${esc(state.readerRotation)}</span>${ICON.chevron}</span>
          </button>
          <button type="button" class="cta-continue-btn ${pressCls()}" data-action="open-reader-settings">Open Live Reader Controls</button>
        `;
      } else if (s === "storage") {
        sheetTitle = "Storage & Downloads";
        sheetBody = `
          <div class="bento-card" style="background:var(--color-surface-2);display:flex;flex-direction:column;gap:8px;">
            <div style="display:flex;justify-content:space-between;font-size:14px;font-weight:600;"><span>Downloaded Chapters (14)</span><span class="num">1.18 GB</span></div>
            <div style="display:flex;justify-content:space-between;font-size:14px;font-weight:600;"><span>Image Cache</span><span class="num">220 MB</span></div>
            <div class="slim-progress"><span style="width:38%"></span></div>
          </div>
          <button type="button" class="btn btn--secondary ${pressCls()}" data-action="toast" data-msg="Cleared 220 MB image cache.">Clear Image Cache</button>
        `;
      } else if (s === "sync") {
        sheetTitle = "Cloud & Cross-Device Sync";
        sheetBody = `
          <div class="bento-card" style="background:var(--color-surface-2);display:flex;flex-direction:column;gap:6px;">
            <div style="font-size:14.5px;font-weight:700;">iCloud Drive + WebDAV Backup Sync</div>
            <div style="font-size:12.5px;color:var(--color-text-muted);">Last snapshot synced 4 minutes ago. Note: automatic CloudKit CKSyncEngine activates on paid Developer Team builds; manual iCloud Drive &amp; WebDAV work on free sideloading.</div>
          </div>
          <button type="button" class="cta-continue-btn ${pressCls()}" data-action="toast" data-msg="Synced snapshot to iCloud Drive.">Sync Snapshot Now</button>
        `;
      } else if (s === "servers") {
        sheetTitle = "Komga, Kavita & Suwayomi";
        sheetBody = `
          <div class="bento-card" style="background:var(--color-surface-2);display:flex;flex-direction:column;gap:8px;">
            <div style="display:flex;justify-content:space-between;"><strong>Suwayomi Server</strong><span style="color:var(--color-success);font-weight:600;">18 ms</span></div>
            <div style="font-size:12px;color:var(--color-text-muted);">http://192.168.1.40:4567 · GraphQL bridge active</div>
          </div>
          <div class="bento-card" style="background:var(--color-surface-2);display:flex;flex-direction:column;gap:8px;">
            <div style="display:flex;justify-content:space-between;"><strong>Komga Home NAS</strong><span style="color:var(--color-success);font-weight:600;">312 vols</span></div>
            <div style="font-size:12px;color:var(--color-text-muted);">http://komga.local:25600 · Authenticated</div>
          </div>
        `;
      } else if (s === "tracking") {
        sheetTitle = "Trackers";
        sheetBody = `
          <div style="display:flex;flex-direction:column;gap:8px;">
            ${[
              ["AniList", "Connected · Two-way chapter & status sync"],
              ["MyAnimeList", "Connected · OAuth PKCE"],
              ["Kitsu", "Not linked"],
              ["MangaUpdates", "Not linked"],
            ]
              .map(
                ([name, note]) => `<div style="padding:11px 12px;border-radius:14px;background:var(--color-surface-2);display:flex;justify-content:space-between;align-items:center;">
                  <div><div style="font-weight:700;font-size:14px;">${name}</div><div style="font-size:12px;color:var(--color-text-muted);">${note}</div></div>
                </div>`
              )
              .join("")}
          </div>
        `;
      } else if (s === "privacy") {
        sheetTitle = "18+ Content & Privacy";
        sheetBody = `
          <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:6px;">
            ${["blur", "show", "hide"]
              .map(
                (m) => `
              <button type="button" class="btn btn--sm ${state.nsfwMode === m ? "btn--primary" : "btn--secondary"} ${pressCls()}"
                      data-action="set-nsfw" data-val="${m}">${m === "blur" ? "Blur 18+" : m === "show" ? "Show 18+" : "Hide 18+"}</button>
            `
              )
              .join("")}
          </div>
          <div style="display:flex;align-items:center;justify-content:space-between;gap:12px;">
            <div>
              <div style="font-size:14.5px;font-weight:600;">Incognito Reading</div>
              <div style="font-size:12px;color:var(--color-text-muted);">Pauses reading history, sessions &amp; streak timers</div>
            </div>
            <button type="button" class="ui-switch ui-focus" role="switch" aria-checked="${state.incognito}" aria-label="Incognito reading" data-action="toggle-incognito"></button>
          </div>
        `;
      } else if (s === "backup") {
        sheetTitle = "Backup & Tachimanga (.tmb)";
        sheetBody = `
          <div class="dropzone" id="backup-dropzone">
            <span class="flame-halo">${ICON.upload}</span>
            <div style="font-weight:700;font-size:14.5px;">Drop .tmb, .tachibk, or .genesisbk here</div>
            <div style="font-size:12px;color:var(--color-text-muted);">Compatible with Tachimanga SQLite &amp; Mihon backups</div>
            ${state.importError ? `<div style="color:var(--color-danger);font-size:12px;font-weight:600;">${esc(state.importError)}</div>` : ""}
            <label class="btn btn--sm btn--secondary ${pressCls()}" style="cursor:pointer;">
              <span>Choose File</span>
              <input type="file" id="backup-file-input" accept=".tmb,.tachibk,.gz,.zip,.genesisbk" style="display:none;" />
            </label>
          </div>
          ${renderConflictBento()}
        `;
      } else if (s === "about") {
        sheetTitle = "About Genesis";
        sheetBody = `
          <div class="bento-card" style="background:var(--color-surface-2);display:flex;flex-direction:column;gap:6px;">
            <div style="font-size:16px;font-weight:700;">Genesis 0.1.0 (iOS 18+)</div>
            <div style="font-size:12.5px;color:var(--color-text-muted);">Pure Swift + UIKit/SwiftUI · Content-neutral reader with JavaScriptCore, Suwayomi GraphQL, Komga/OPDS, SQLite/GRDB, and Tachimanga/Mihon backup interop.</div>
          </div>
        `;
      }

      return `
        <div class="modal-scrim" data-action="close-settings-sheet">
          <div class="quick-sheet" onclick="event.stopPropagation()" aria-label="${esc(sheetTitle)}">
            <div class="sheet-grabber"></div>
            <div style="display:flex;justify-content:space-between;align-items:center;">
              <h2 style="margin:0;font-size:18px;font-weight:700;">${esc(sheetTitle)}</h2>
              <button type="button" class="btn btn--sm btn--secondary ${pressCls()}" data-action="close-settings-sheet">Done</button>
            </div>
            ${sheetBody}
          </div>
        </div>
      `;
    }

    if (state.quickSheetOpen) {
      return `
        <div class="modal-scrim" data-action="close-quicksheet">
          <div class="quick-sheet" onclick="event.stopPropagation()">
            <div class="sheet-grabber"></div>
            <div style="display:flex;justify-content:space-between;align-items:center;">
              <span style="font-weight:700;font-size:16px;">Themes & 18+ Mode</span>
              <button type="button" class="btn btn--sm btn--secondary ${pressCls()}" data-action="close-quicksheet">Done</button>
            </div>
            <div class="theme-grid">
              ${THEMES.map(
                (t) => `
                <button type="button" class="theme-swatch-btn ${pressCls()}" aria-pressed="${state.theme === t.id}"
                        data-action="set-theme" data-pick-theme="${t.id}">
                  <span class="swatch-orb" style="background:${t.bg};--orb-accent:${t.accent};--orb-bg:${t.bg};"></span>
                  <span>${t.name}</span>
                </button>
              `
              ).join("")}
            </div>
            <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:6px;">
              ${["blur", "show", "hide"]
                .map(
                  (m) => `
                <button type="button" class="btn btn--sm ${state.nsfwMode === m ? "btn--primary" : "btn--secondary"} ${pressCls()}"
                        data-action="set-nsfw" data-val="${m}">${m === "blur" ? "Blur 18+" : m === "show" ? "Show 18+" : "Hide 18+"}</button>
              `
                )
                .join("")}
            </div>
          </div>
        </div>
      `;
    }

    if (state.catSheetOpen) {
      return `
        <div class="modal-scrim" data-action="close-cat-sheet">
          <div class="quick-sheet" onclick="event.stopPropagation()" aria-label="Create and edit categories">
            <div class="sheet-grabber"></div>
            <div style="display:flex;justify-content:space-between;align-items:center;">
              <h2 style="margin:0;font-size:18px;font-weight:700;">Categories</h2>
              <button type="button" class="btn btn--sm btn--secondary ${pressCls()}" data-action="close-cat-sheet">Done</button>
            </div>
            <div style="display:flex;gap:8px;">
              <label class="glass-search ui-field" style="flex:1;background:var(--color-surface-2);">
                <input type="text" id="new-cat-input" value="${esc(state.newCatName)}" placeholder="New category name (e.g. Seinen)..." aria-label="New category name" />
              </label>
              <button type="button" class="btn btn--sm btn--primary ${pressCls()}" style="height:42px;border-radius:14px;" data-action="create-category">+ Create</button>
            </div>
            <div style="display:flex;flex-direction:column;gap:8px;">
              ${state.customCategories
                .map(
                  (c) => `
                <div style="display:flex;align-items:center;justify-content:space-between;padding:10px 12px;border-radius:14px;background:var(--color-surface-2);">
                  <span style="font-weight:600;font-size:14px;">${esc(c)}</span>
                  <button type="button" class="circle-glass-btn ${pressCls()}" style="width:30px;height:30px;background:transparent;box-shadow:none;color:var(--color-danger);" data-action="delete-category" data-val="${esc(c)}" aria-label="Delete ${esc(c)}">
                    ${ICON.trash}
                  </button>
                </div>
              `
                )
                .join("")}
            </div>
          </div>
        </div>
      `;
    }

    if (state.sortSheetOpen) {
      const opts = [
        { id: "lastRead", label: "Last Read" },
        { id: "hours", label: "Time Spent Reading" },
        { id: "unread", label: "Unread Count" },
        { id: "title", label: "Title (A–Z)" },
        { id: "recentAdd", label: "Recently Added" },
      ];
      return `
        <div class="modal-scrim" data-action="close-sort-sheet">
          <div class="quick-sheet" onclick="event.stopPropagation()" aria-label="Sort library">
            <div class="sheet-grabber"></div>
            <div style="display:flex;justify-content:space-between;align-items:center;">
              <h2 style="margin:0;font-size:18px;font-weight:700;">Sort Library</h2>
              <button type="button" class="btn btn--sm btn--secondary ${pressCls()}" data-action="toggle-sort-dir">${state.librarySortAsc ? "Ascending ↑" : "Descending ↓"}</button>
            </div>
            <div style="display:flex;flex-direction:column;gap:6px;">
              ${opts
                .map(
                  (o) => `
                <button type="button" class="conflict-option ${pressCls()}" aria-pressed="${state.librarySort === o.id}" data-action="pick-lib-sort" data-val="${o.id}">
                  <span style="font-weight:600;font-size:14px;">${o.label}</span>
                </button>
              `
                )
                .join("")}
            </div>
          </div>
        </div>
      `;
    }

    if (state.filterSheetOpen) {
      const dates = ["Any time", "Today", "Last 7 days", "Last 30 days", "Recently Added"];
      const statuses = ["Any", "Ongoing", "Completed"];
      const genres = ["Dark Fantasy", "Action", "Mystery", "Cyberpunk", "Slice of Life", "Romance", "Adventure", "Sport"];
      const themes = ["Post-Apocalyptic", "Knights", "Maritime", "Noir", "Magic School", "Cozy", "Botanical Horror"];

      return `
        <div class="modal-scrim" data-action="close-filter-sheet">
          <div class="quick-sheet" onclick="event.stopPropagation()" aria-label="Search filters">
            <div class="sheet-grabber"></div>
            <div style="display:flex;justify-content:space-between;align-items:center;">
              <h2 style="margin:0;font-size:18px;font-weight:700;">Filter Search (${esc(state.mainSource)})</h2>
              <button type="button" style="border:0;background:transparent;color:var(--color-action-text);font-weight:600;cursor:pointer;" data-action="reset-filters">Reset</button>
            </div>

            <div style="display:flex;flex-direction:column;gap:7px;">
              <span style="font-size:12.5px;font-weight:600;color:var(--color-text-muted);">Upload Date & Recency</span>
              <div class="chip-wrap">
                ${dates.map((d) => `<button type="button" class="quick-chip ${pressCls()}" aria-pressed="${state.filterDate === d}" data-action="set-f-date" data-val="${d}">${d}</button>`).join("")}
              </div>
            </div>

            <div style="display:flex;flex-direction:column;gap:7px;">
              <span style="font-size:12.5px;font-weight:600;color:var(--color-text-muted);">Publication Status</span>
              <div class="chip-wrap">
                ${statuses.map((s) => `<button type="button" class="quick-chip ${pressCls()}" aria-pressed="${state.filterStatus === s}" data-action="set-f-status" data-val="${s}">${s}</button>`).join("")}
              </div>
            </div>

            <div style="display:flex;flex-direction:column;gap:7px;">
              <span style="font-size:12.5px;font-weight:600;color:var(--color-text-muted);">Tags & Genres</span>
              <div class="chip-wrap">
                ${genres.map((g) => `<button type="button" class="quick-chip ${pressCls()}" aria-pressed="${state.filterGenres.has(g)}" data-action="toggle-f-genre" data-val="${g}">${g}</button>`).join("")}
              </div>
            </div>

            <div style="display:flex;flex-direction:column;gap:7px;">
              <span style="font-size:12.5px;font-weight:600;color:var(--color-text-muted);">Themes</span>
              <div class="chip-wrap">
                ${themes.map((t) => `<button type="button" class="quick-chip ${pressCls()}" aria-pressed="${state.filterThemes.has(t)}" data-action="toggle-f-theme" data-val="${t}">${t}</button>`).join("")}
              </div>
            </div>

            <button type="button" class="cta-continue-btn ${pressCls()}" data-action="close-filter-sheet">Apply Filters</button>
          </div>
        </div>
      `;
    }

    if (state.chapterSheetOpen) {
      return `
        <div class="modal-scrim" data-action="close-chapter-sheet">
          <div class="quick-sheet" onclick="event.stopPropagation()" aria-label="Chapters and Scanlation Teams">
            <div class="sheet-grabber"></div>
            <div style="display:flex;justify-content:space-between;align-items:center;">
              <h2 style="margin:0;font-size:18px;font-weight:700;">Chapters & Scanlation Team</h2>
              <button type="button" class="btn btn--sm btn--secondary ${pressCls()}" data-action="close-chapter-sheet">Done</button>
            </div>

            <div style="display:flex;flex-direction:column;gap:6px;">
              <span style="font-size:12.5px;font-weight:600;color:var(--color-text-muted);">Translation / Scanlation Team</span>
              ${SCANLATION_TEAMS.map(
                (t) => `
                <button type="button" class="conflict-option ${pressCls()}" aria-pressed="${state.selectedTeam === t.id}" data-action="pick-team" data-val="${esc(t.id)}">
                  <span style="font-weight:700;font-size:13.5px;">${esc(t.label)}</span>
                  <span style="font-size:12px;color:var(--color-text-muted);">${esc(t.note)}</span>
                </button>
              `
              ).join("")}
            </div>

            <div style="display:flex;flex-direction:column;gap:7px;">
              <span style="font-size:12.5px;font-weight:600;color:var(--color-text-muted);">Filter & Sort Chapters</span>
              <div class="chip-wrap">
                <button type="button" class="quick-chip ${pressCls()}" aria-pressed="${state.chapterSortDesc}" data-action="toggle-ch-sort">${state.chapterSortDesc ? "Newest First ↓" : "Oldest First ↑"}</button>
                <button type="button" class="quick-chip ${pressCls()}" aria-pressed="${state.chapterFilterUnread}" data-action="toggle-ch-unread">Unread only</button>
                <button type="button" class="quick-chip ${pressCls()}" aria-pressed="${state.chapterFilterDownloaded}" data-action="toggle-ch-dl">Downloaded</button>
                <button type="button" class="quick-chip ${pressCls()}" aria-pressed="${state.chapterFilterBookmarked}" data-action="toggle-ch-bm">Bookmarked</button>
              </div>
            </div>
          </div>
        </div>
      `;
    }

    if (state.teamSettingSheetOpen) {
      return `
        <div class="modal-scrim" data-action="toggle-team-setting-sheet">
          <div class="quick-sheet" onclick="event.stopPropagation()" aria-label="Scanlation team preferences">
            <div class="sheet-grabber"></div>
            <div style="display:flex;justify-content:space-between;align-items:center;">
              <h2 style="margin:0;font-size:18px;font-weight:700;">Scanlation Preferences</h2>
              <button type="button" class="btn btn--sm btn--secondary ${pressCls()}" data-action="toggle-team-setting-sheet">Done</button>
            </div>
            <div style="display:flex;align-items:center;justify-content:space-between;gap:12px;">
              <div>
                <div style="font-size:14.5px;font-weight:600;">Auto-Select Best Team</div>
                <div style="font-size:12px;color:var(--color-text-muted);">Picks the highest-ranked, most complete release automatically while allowing per-manga override</div>
              </div>
              <button type="button" class="ui-switch ui-focus" role="switch" aria-checked="${state.autoBestScanlation}" aria-label="Auto-select best scanlation team" data-action="toggle-auto-team"></button>
            </div>
          </div>
        </div>
      `;
    }

    if (state.webViewUrl) {
      return `
        <div class="modal-scrim" data-action="close-webview">
          <div class="quick-sheet" onclick="event.stopPropagation()" aria-label="Open on Website">
            <div class="sheet-grabber"></div>
            <div style="display:flex;justify-content:space-between;align-items:center;">
              <div style="display:flex;align-items:center;gap:8px;min-width:0;">
                ${ICON.globe}
                <span style="font-size:14px;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">https://${esc(state.webViewUrl)}</span>
              </div>
              <button type="button" class="btn btn--sm btn--secondary ${pressCls()}" data-action="close-webview">Done</button>
            </div>
            <div class="bento-card" style="background:var(--color-surface-2);display:flex;flex-direction:column;gap:8px;">
              <div style="font-weight:700;font-size:14.5px;">In-App SFSafariViewController Preview</div>
              <div style="font-size:12.5px;color:var(--color-text-muted);">Opens the original source page using your source session cookies so you can view comments, resolve site checks, or read directly on the web.</div>
            </div>
          </div>
        </div>
      `;
    }

    return "";
  }

  function renderStudioInspector() {
    const active = state.screen;
    return `
      <div>
        <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;">
          <h2 style="margin:0;font-size:16px;font-weight:700;">Genesis v4 — Complete Flow</h2>
          <span style="padding:3px 10px;border-radius:99px;background:#22222a;font-size:11px;font-weight:600;color:#d4d4dc;white-space:nowrap;flex:none;">iOS 26</span>
        </div>
        <div style="font-size:12px;color:#9ea0ab;margin-top:4px;">Full-screen minimalist reader, dimmed modal sheets, scanlation team picker, & multi-facet search.</div>
      </div>

      <div style="display:flex;flex-direction:column;gap:8px;">
        <span style="font-size:12px;font-weight:600;color:#a1a1aa;">1. Live Theme Palette</span>
        <div class="theme-grid">
          ${THEMES.map(
            (t) => `
            <button type="button" class="theme-swatch-btn ui-press ui-press--on-dark ui-focus" aria-pressed="${state.theme === t.id}"
                    data-action="set-theme" data-pick-theme="${t.id}">
              <span class="swatch-orb" style="background:${t.bg};--orb-accent:${t.accent};--orb-bg:${t.bg};"></span>
              <span>${t.name}</span>
            </button>
          `
          ).join("")}
        </div>
      </div>

      <div style="display:flex;flex-direction:column;gap:8px;">
        <span style="font-size:12px;font-weight:600;color:#a1a1aa;">2. 18+ Content Filter</span>
        <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:6px;">
          ${["blur", "show", "hide"]
            .map(
              (m) => `
            <button type="button" class="btn btn--sm ui-press ui-press--on-dark ui-focus"
                    style="background:${state.nsfwMode === m ? "var(--color-action)" : "#1e1e25"};color:${state.nsfwMode === m ? "var(--color-on-action)" : "#d4d4dc"};"
                    data-action="set-nsfw" data-val="${m}">${m === "blur" ? "Blur 18+" : m === "show" ? "Show 18+" : "Hide 18+"}</button>
          `
            )
            .join("")}
        </div>
      </div>

      <div style="display:flex;flex-direction:column;gap:8px;">
        <span style="font-size:12px;font-weight:600;color:#a1a1aa;">3. Jump to Screen & Sheets</span>
        <div style="display:grid;grid-template-columns:repeat(2,1fr);gap:6px;">
          ${[
            { act: "nav", sc: "home", lbl: "Poster Home", on: active === "home" },
            { act: "nav", sc: "library", lbl: "Library & Cats", on: active === "library" },
            { act: "open-search", sc: "browse", lbl: "Search + Filters", on: active === "browse" && state.browseSubTab === "search" },
            { act: "open-sources", sc: "browse", lbl: "Sources Hub", on: active === "browse" && state.browseSubTab === "sources" },
            { act: "open-manga", id: "ashen-crown", lbl: "Manga Details", on: active === "details" },
            { act: "open-reader", id: "ashen-crown", lbl: "Minimal Reader", on: active === "reader" && !state.readerSheet },
            { act: "open-reader-settings", sc: "reader", lbl: "Reader Settings", on: active === "reader" && state.readerSheet === "settings" },
            { act: "nav", sc: "stats", lbl: "History & Recap", on: active === "stats" },
            { act: "nav", sc: "more", lbl: "Settings", on: active === "more" && state.settingsSheet !== "backup" },
            { act: "open-import-demo", sc: "more", lbl: ".tmb Conflict UI", on: active === "more" && state.settingsSheet === "backup" },
          ]
            .map(
              (b) => `
            <button type="button" class="btn btn--sm ui-press ui-press--on-dark ui-focus"
                    style="background:${b.on ? "var(--color-action)" : "#1e1e25"};color:${b.on ? "var(--color-on-action)" : "#d4d4dc"};"
                    data-action="${b.act}" data-screen="${b.sc || ""}" data-id="${b.id || ""}">${b.lbl}</button>
          `
            )
            .join("")}
        </div>
      </div>

      <div style="display:flex;flex-direction:column;gap:8px;">
        <span style="font-size:12px;font-weight:600;color:#a1a1aa;">4. Device Form Factor</span>
        <div style="display:grid;grid-template-columns:repeat(2,1fr);gap:6px;">
          <button type="button" class="btn btn--sm ui-press ui-press--on-dark ui-focus"
                  style="background:${state.formFactor === "iphone" ? "var(--color-action)" : "#1e1e25"};color:${state.formFactor === "iphone" ? "var(--color-on-action)" : "#d4d4dc"};"
                  data-action="set-form" data-val="iphone">iPhone 16 Pro</button>
          <button type="button" class="btn btn--sm ui-press ui-press--on-dark ui-focus"
                  style="background:${state.formFactor === "ipad" ? "var(--color-action)" : "#1e1e25"};color:${state.formFactor === "ipad" ? "var(--color-on-action)" : "#d4d4dc"};"
                  data-action="set-form" data-val="ipad">iPad Canvas</button>
        </div>
      </div>
    `;
  }

  function renderNowReadingBar() {
    const m = getManga(state.nowReadingId);
    const pct = Math.round((m.currentPage / m.totalPages) * 100);
    return `
      <div class="now-reading-bar" aria-label="Now reading">
        <button type="button" class="mini-bar-thumb ${pressCls()}" data-action="open-manga" data-id="${m.id}" aria-label="Inspect ${esc(m.title)}">
          <img src="${m.cover}" alt="" />
        </button>
        <button type="button" class="mini-bar-info" data-action="open-reader" data-id="${m.id}">
          <div style="display:flex;justify-content:space-between;align-items:baseline;gap:8px;">
            <span style="font-size:13px;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(m.title)} <span style="font-weight:500;color:var(--color-text-muted);">Ch. ${m.currentCh}</span></span>
            <span class="num" style="font-size:11.5px;color:var(--color-text-muted);flex:none;">${m.currentPage}/${m.totalPages}</span>
          </div>
          <div class="slim-progress" style="height:4px;"><span style="width:${pct}%"></span></div>
        </button>
        <button type="button" class="white-play-btn ${pressCls()}" data-action="open-reader" data-id="${m.id}" aria-label="Resume ${esc(m.title)}">
          ${ICON.play}
        </button>
      </div>
    `;
  }

  function render() {
    document.documentElement.setAttribute("data-theme", state.theme);
    document.body.setAttribute("data-form", state.formFactor);
    document.body.setAttribute("data-font", state.font);

    const activeTab = state.screen === "details" || state.screen === "reader" ? state.prevTab : state.screen;
    const overArt = state.screen === "home" || state.screen === "details" || state.screen === "reader";
    const showMiniBar =
      state.screen === "library" ||
      state.screen === "stats" ||
      (state.screen === "browse" && state.browseSubTab === "search");

    let screenHTML = "";
    if (state.screen === "home") screenHTML = renderHomeScreen();
    else if (state.screen === "library") screenHTML = renderLibraryScreen();
    else if (state.screen === "browse") screenHTML = renderBrowseScreen();
    else if (state.screen === "stats") screenHTML = renderStatsScreen();
    else if (state.screen === "more") screenHTML = renderMoreScreen();
    else screenHTML = renderDetailsScreen();

    const appStage = document.getElementById("device-stage");
    appStage.innerHTML = `
      <div class="ios-statusbar ${overArt ? "ios-statusbar--over-art" : ""}" aria-hidden="true">
        <span class="num">23:54</span>
        <div class="ios-status-right">
          ${ICON.signal}
          ${ICON.wifi}
          <span class="battery-pill num"><span>98</span></span>
        </div>
      </div>
      <div class="app-root">
        <main class="app-main">
          ${screenHTML}
        </main>

        ${showMiniBar ? renderNowReadingBar() : ""}

        <nav class="app-tabbar" aria-label="Primary tabs">
          <button type="button" class="tab-btn ${pressCls()}" aria-current="${activeTab === "home" ? "page" : "false"}" aria-label="Home" data-action="nav" data-screen="home">
            ${activeTab === "home" ? ICON.homeFill : ICON.homeLine}
          </button>
          <button type="button" class="tab-btn ${pressCls()}" aria-current="${activeTab === "library" ? "page" : "false"}" aria-label="Library" data-action="nav" data-screen="library">
            ${activeTab === "library" ? ICON.libFill : ICON.libLine}
          </button>
          <button type="button" class="tab-btn ${pressCls()}" aria-current="${activeTab === "browse" ? "page" : "false"}" aria-label="Search and Sources" data-action="nav" data-screen="browse">
            ${ICON.search}
          </button>
          <button type="button" class="tab-btn ${pressCls()}" aria-current="${activeTab === "stats" ? "page" : "false"}" aria-label="History and Stats" data-action="nav" data-screen="stats">
            ${activeTab === "stats" ? ICON.clockFill : ICON.clockLine}
          </button>
          <button type="button" class="tab-btn ${pressCls()}" aria-current="${activeTab === "more" ? "page" : "false"}" aria-label="Settings" data-action="nav" data-screen="more">
            ${ICON.gear}
          </button>
        </nav>

        ${state.screen === "reader" ? renderReaderOverlay() : ""}
        ${renderModals()}
        ${
          state.toast
            ? `<div class="toast-banner" style="bottom:${showMiniBar ? "150px" : "84px"};" role="status">
                <span>${esc(state.toast.text)}</span>
                ${
                  state.toast.undo
                    ? `<button type="button" class="btn btn--sm btn--primary ${pressCls()}" style="height:28px;" data-action="undo-import">Undo</button>`
                    : `<button type="button" class="btn btn--sm btn--secondary ${pressCls()}" style="height:28px;" data-action="dismiss-toast">OK</button>`
                }
              </div>`
            : ""
        }
      </div>
    `;

    const rail = document.getElementById("studio-rail");
    if (rail) rail.innerHTML = renderStudioInspector();

    const bindInput = (id, assign) => {
      const el = document.getElementById(id);
      if (!el) return;
      el.addEventListener("input", (e) => {
        assign(e.target.value);
        const pos = e.target.selectionStart;
        render();
        const next = document.getElementById(id);
        if (next) {
          next.focus();
          if (typeof next.setSelectionRange === "function") next.setSelectionRange(pos, pos);
        }
      });
    };

    bindInput("lib-search", (v) => (state.libraryQuery = v));
    bindInput("browse-search", (v) => (state.browseQuery = v));
    bindInput("sources-filter-input", (v) => (state.sourcesQuery = v));
    bindInput("ch-search", (v) => (state.chapterQuery = v));
    bindInput("new-cat-input", (v) => (state.newCatName = v));

    const slider = document.getElementById("reader-slider");
    if (slider) {
      slider.addEventListener("input", (e) => {
        state.readerPage = Number(e.target.value);
        const cur = getManga(state.selectedMangaId);
        cur.currentPage = state.readerPage;
        render();
      });
    }

    const sidepad = document.getElementById("reader-sidepad");
    if (sidepad) {
      sidepad.addEventListener("input", (e) => {
        state.readerSidePad = Number(e.target.value);
        render();
      });
    }

    wireDropZone();
  }

  function handleBackupFile(file) {
    if (!file) return;
    const ok = /\.(tmb|tachibk|gz|zip|genesisbk)$/i.test(file.name);
    if (!ok) {
      state.importError = `Rejected "${file.name}" — expected .tmb, .tachibk, or .genesisbk.`;
      render();
      return;
    }
    state.importError = "";
    state.importFileName = file.name;
    state.importOpen = true;
    render();
  }

  function wireDropZone() {
    const dz = document.getElementById("backup-dropzone");
    const inp = document.getElementById("backup-file-input");
    if (inp) {
      inp.addEventListener("change", () => {
        if (inp.files && inp.files[0]) handleBackupFile(inp.files[0]);
      });
    }
    if (!dz) return;
    dz.addEventListener("dragover", (e) => {
      e.preventDefault();
      dz.setAttribute("data-drag", "over");
    });
    dz.addEventListener("dragleave", () => dz.removeAttribute("data-drag"));
    dz.addEventListener("drop", (e) => {
      e.preventDefault();
      dz.removeAttribute("data-drag");
      if (e.dataTransfer && e.dataTransfer.files && e.dataTransfer.files[0]) {
        handleBackupFile(e.dataTransfer.files[0]);
      }
    });
  }

  window.addEventListener("dragover", (e) => e.preventDefault());
  window.addEventListener("drop", (e) => e.preventDefault());

  function showToast(text, undo) {
    state.toast = { text, undo: Boolean(undo) };
    render();
  }

  function handleAction(el) {
    const act = el.getAttribute("data-action");
    if (!act) return;

    if (act === "nav") {
      const target = el.getAttribute("data-screen");
      state.prevTab = target;
      state.screen = target;
      render();
    } else if (act === "open-search") {
      state.prevTab = "browse";
      state.screen = "browse";
      state.browseSubTab = "search";
      render();
    } else if (act === "open-sources") {
      state.prevTab = "browse";
      state.screen = "browse";
      state.browseSubTab = "sources";
      state.settingsSheet = null;
      render();
    } else if (act === "set-browse-tab") {
      state.browseSubTab = el.getAttribute("data-val");
      render();
    } else if (act === "open-source-modal") {
      state.sourceModal = el.getAttribute("data-val");
      render();
    } else if (act === "close-source-modal") {
      state.sourceModal = null;
      render();
    } else if (act === "pin-main-source") {
      const id = el.getAttribute("data-id");
      const srcObj = SOURCES.find((s) => s.id === id);
      if (srcObj) {
        state.mainSourceId = srcObj.id;
        state.mainSource = srcObj.sourceKey;
        showToast(`Pinned ${srcObj.name} as Main source`, false);
      }
    } else if (act === "remove-source") {
      const id = el.getAttribute("data-id");
      const srcObj = SOURCES.find((s) => s.id === id);
      if (srcObj && state.installedSourceIds.size > 1) {
        state.installedSourceIds.delete(id);
        state.removedSourceId = id;
        if (state.mainSourceId === id) {
          const next = SOURCES.find((s) => state.installedSourceIds.has(s.id));
          if (next) {
            state.mainSourceId = next.id;
            state.mainSource = next.sourceKey;
          }
        }
        showToast(`Removed ${srcObj.name}`, true);
      } else {
        showToast("Keep at least one active source installed.", false);
      }
    } else if (act === "open-settings-sheet") {
      state.settingsSheet = el.getAttribute("data-val");
      render();
    } else if (act === "close-settings-sheet") {
      state.settingsSheet = null;
      render();
    } else if (act === "cycle-main-source") {
      const list = ["MangaDex", "HarborScans", "BloomPress", "Komga NAS", "All Sources"];
      state.mainSource = list[(list.indexOf(state.mainSource) + 1) % list.length];
      render();
    } else if (act === "select-main-source-from-list") {
      state.mainSource = el.getAttribute("data-src");
      state.browseSubTab = "search";
      render();
    } else if (act === "set-search-sort") {
      state.searchSort = el.getAttribute("data-val");
      render();
    } else if (act === "set-search-layout") {
      state.searchLayout = el.getAttribute("data-val");
      render();
    } else if (act === "open-filter-sheet") {
      state.filterSheetOpen = true;
      render();
    } else if (act === "close-filter-sheet") {
      state.filterSheetOpen = false;
      render();
    } else if (act === "set-f-date") {
      state.filterDate = el.getAttribute("data-val");
      render();
    } else if (act === "set-f-status") {
      state.filterStatus = el.getAttribute("data-val");
      render();
    } else if (act === "toggle-f-genre") {
      const g = el.getAttribute("data-val");
      if (state.filterGenres.has(g)) state.filterGenres.delete(g);
      else state.filterGenres.add(g);
      render();
    } else if (act === "toggle-f-theme") {
      const t = el.getAttribute("data-val");
      if (state.filterThemes.has(t)) state.filterThemes.delete(t);
      else state.filterThemes.add(t);
      render();
    } else if (act === "reset-filters") {
      state.filterDate = "Any time";
      state.filterStatus = "Any";
      state.filterGenres.clear();
      state.filterThemes.clear();
      state.browseQuery = "";
      render();
    } else if (act === "apply-search") {
      state.browseQuery = el.getAttribute("data-val");
      render();
    } else if (act === "clear-searches") {
      state.lastSearches = [];
      state.browseQuery = "";
      render();
    } else if (act === "search-tag") {
      const tag = el.getAttribute("data-tag");
      state.prevTab = "browse";
      state.screen = "browse";
      state.browseSubTab = "search";
      state.mainSource = "All Sources";
      state.filterGenres.clear();
      state.filterThemes.clear();
      state.browseQuery = tag;
      render();
    } else if (act === "global-search-title") {
      state.prevTab = "browse";
      state.screen = "browse";
      state.browseSubTab = "search";
      state.mainSource = "All Sources";
      state.browseQuery = el.getAttribute("data-title");
      render();
    } else if (act === "toggle-add-lib") {
      const id = el.getAttribute("data-id");
      const m = getManga(id);
      if (state.addedIds.has(id)) {
        state.addedIds.delete(id);
        m.inLibrary = false;
        showToast(`Removed ${m.title} from Library`, false);
      } else {
        state.addedIds.add(id);
        m.inLibrary = true;
        showToast(`Added ${m.title} to Library`, false);
      }
    } else if (act === "open-manga") {
      if (state.screen !== "details" && state.screen !== "reader") state.prevTab = state.screen;
      state.selectedMangaId = el.getAttribute("data-id");
      state.screen = "details";
      render();
    } else if (act === "back") {
      state.screen = state.prevTab || "home";
      render();
    } else if (act === "toggle-synopsis") {
      state.synopsisExpanded = !state.synopsisExpanded;
      render();
    } else if (act === "toggle-ch-search") {
      state.chapterQueryOpen = !state.chapterQueryOpen;
      render();
    } else if (act === "open-chapter-sheet") {
      state.chapterSheetOpen = true;
      render();
    } else if (act === "close-chapter-sheet") {
      state.chapterSheetOpen = false;
      render();
    } else if (act === "pick-team") {
      state.selectedTeam = el.getAttribute("data-val");
      render();
    } else if (act === "toggle-ch-sort") {
      state.chapterSortDesc = !state.chapterSortDesc;
      render();
    } else if (act === "toggle-ch-unread") {
      state.chapterFilterUnread = !state.chapterFilterUnread;
      render();
    } else if (act === "toggle-ch-dl") {
      state.chapterFilterDownloaded = !state.chapterFilterDownloaded;
      render();
    } else if (act === "toggle-ch-bm") {
      state.chapterFilterBookmarked = !state.chapterFilterBookmarked;
      render();
    } else if (act === "open-webview") {
      state.webViewUrl = el.getAttribute("data-url");
      render();
    } else if (act === "close-webview") {
      state.webViewUrl = null;
      render();
    } else if (act === "open-reader") {
      const id = el.getAttribute("data-id");
      const ch = el.getAttribute("data-ch");
      if (id) {
        state.selectedMangaId = id;
        state.nowReadingId = id;
        const m = getManga(id);
        if (ch) m.currentCh = Number(ch);
        state.readerPage = m.currentPage || 1;
      }
      if (state.screen !== "details" && state.screen !== "reader") state.prevTab = state.screen;
      state.readerHud = "shown";
      state.readerSheet = null;
      state.chapterDropdownOpen = false;
      state.screen = "reader";
      render();
    } else if (act === "open-reader-settings") {
      state.selectedMangaId = state.nowReadingId;
      state.readerHud = "shown";
      state.readerSheet = "settings";
      state.screen = "reader";
      render();
    } else if (act === "close-reader") {
      state.chapterDropdownOpen = false;
      state.readerSheet = null;
      state.screen = "details";
      render();
    } else if (act === "toggle-hud") {
      if (state.chapterDropdownOpen) {
        state.chapterDropdownOpen = false;
      } else {
        state.readerHud = state.readerHud === "shown" ? "hidden" : "shown";
      }
      render();
    } else if (act === "toggle-ch-dropdown") {
      state.chapterDropdownOpen = !state.chapterDropdownOpen;
      render();
    } else if (act === "jump-chapter") {
      const m = getManga(state.selectedMangaId);
      m.currentCh = Number(el.getAttribute("data-ch"));
      state.readerPage = 1;
      m.currentPage = 1;
      state.chapterDropdownOpen = false;
      render();
    } else if (act === "step-chapter") {
      const dir = Number(el.getAttribute("data-dir"));
      const m = getManga(state.selectedMangaId);
      m.currentCh = Math.max(1, Math.min(m.totalCh, m.currentCh + dir));
      state.readerPage = 1;
      m.currentPage = 1;
      render();
    } else if (act === "toggle-bookmark") {
      const m = getManga(state.selectedMangaId);
      const key = `${m.id}:${state.readerPage}`;
      if (state.bookmarkedPages.has(key)) state.bookmarkedPages.delete(key);
      else state.bookmarkedPages.add(key);
      render();
    } else if (act === "open-reader-sheet") {
      state.readerSheet = el.getAttribute("data-sheet");
      render();
    } else if (act === "close-reader-sheet") {
      state.readerSheet = null;
      render();
    } else if (act === "pick-reading-mode") {
      state.readerMode = el.getAttribute("data-val");
      state.readerSheet = "settings";
      render();
    } else if (act === "cycle-rotation") {
      const opts = ["Follow Device", "Locked Portrait", "Locked Landscape"];
      state.readerRotation = opts[(opts.indexOf(state.readerRotation) + 1) % opts.length];
      render();
    } else if (act === "toggle-tapzones") {
      state.readerTapZones = !state.readerTapZones;
      render();
    } else if (act === "cycle-reader-bg") {
      const opts = ["Black", "Dark Gray", "White", "Sepia"];
      state.readerBg = opts[(opts.indexOf(state.readerBg) + 1) % opts.length];
      render();
    } else if (act === "reset-sidepad") {
      state.readerSidePad = 0;
      render();
    } else if (act === "toggle-crop") {
      state.readerCropBorders = !state.readerCropBorders;
      render();
    } else if (act === "toggle-autoscroll") {
      state.readerAutoScroll = !state.readerAutoScroll;
      render();
    } else if (act === "set-theme") {
      state.theme = el.getAttribute("data-pick-theme");
      render();
    } else if (act === "cycle-font") {
      const order = ["sans", "rounded", "serif"];
      state.font = order[(order.indexOf(state.font) + 1) % order.length];
      render();
    } else if (act === "set-nsfw") {
      state.nsfwMode = el.getAttribute("data-val");
      render();
    } else if (act === "cycle-nsfw") {
      const order = ["blur", "show", "hide"];
      state.nsfwMode = order[(order.indexOf(state.nsfwMode) + 1) % order.length];
      showToast(`18+ mode: ${state.nsfwMode === "blur" ? "Blur cover & title" : state.nsfwMode === "show" ? "Show all" : "Hide 18+"}`, false);
    } else if (act === "toggle-peek") {
      const id = el.getAttribute("data-id");
      if (state.peekedIds.has(id)) state.peekedIds.delete(id);
      else state.peekedIds.add(id);
      render();
    } else if (act === "set-lib-filter") {
      state.libraryFilter = el.getAttribute("data-filter");
      render();
    } else if (act === "set-lib-view") {
      state.libraryView = el.getAttribute("data-val");
      render();
    } else if (act === "toggle-lib-search") {
      state.librarySearchOpen = !state.librarySearchOpen;
      render();
    } else if (act === "open-cat-sheet") {
      state.catSheetOpen = true;
      render();
    } else if (act === "close-cat-sheet") {
      state.catSheetOpen = false;
      render();
    } else if (act === "create-category") {
      const name = state.newCatName.trim();
      if (name && !state.customCategories.includes(name)) {
        state.customCategories.push(name);
        state.newCatName = "";
        showToast(`Created category "${name}"`, false);
      } else {
        render();
      }
    } else if (act === "delete-category") {
      const name = el.getAttribute("data-val");
      state.customCategories = state.customCategories.filter((c) => c !== name);
      if (state.libraryFilter === name) state.libraryFilter = "All";
      render();
    } else if (act === "open-sort-sheet") {
      state.sortSheetOpen = true;
      render();
    } else if (act === "close-sort-sheet") {
      state.sortSheetOpen = false;
      render();
    } else if (act === "pick-lib-sort") {
      state.librarySort = el.getAttribute("data-val");
      render();
    } else if (act === "toggle-sort-dir") {
      state.librarySortAsc = !state.librarySortAsc;
      render();
    } else if (act === "set-stats-view") {
      state.statsSubView = el.getAttribute("data-val");
      render();
    } else if (act === "toggle-quicksheet" || act === "close-quicksheet") {
      state.quickSheetOpen = !state.quickSheetOpen;
      render();
    } else if (act === "toggle-team-setting-sheet") {
      state.teamSettingSheetOpen = !state.teamSettingSheetOpen;
      render();
    } else if (act === "toggle-auto-team") {
      state.autoBestScanlation = !state.autoBestScanlation;
      render();
    } else if (act === "toggle-incognito") {
      state.incognito = !state.incognito;
      render();
    } else if (act === "set-form") {
      state.formFactor = el.getAttribute("data-val");
      render();
    } else if (act === "toggle-import-preview") {
      state.importOpen = !state.importOpen;
      render();
    } else if (act === "open-import-demo") {
      state.prevTab = "more";
      state.screen = "more";
      state.importOpen = true;
      state.settingsSheet = "backup";
      render();
    } else if (act === "set-strategy") {
      state.importStrategy = el.getAttribute("data-val");
      render();
    } else if (act === "pick-conflict") {
      state.conflicts[el.getAttribute("data-key")] = el.getAttribute("data-val");
      render();
    } else if (act === "apply-import") {
      state.importOpen = false;
      state.settingsSheet = null;
      state.removedSourceId = null;
      showToast("Imported 210 .tmb titles · Safety backup created", true);
    } else if (act === "undo-import") {
      state.toast = null;
      if (state.removedSourceId) {
        state.installedSourceIds.add(state.removedSourceId);
        state.removedSourceId = null;
        showToast("Restored removed source.", false);
      } else {
        showToast("Restored pre-import library snapshot.", false);
      }
    } else if (act === "dismiss-toast") {
      state.toast = null;
      render();
    } else if (act === "toast") {
      showToast(el.getAttribute("data-msg"), false);
    }
  }

  document.addEventListener("click", (e) => {
    const target = e.target.closest && e.target.closest("[data-action]");
    if (target) handleAction(target);
  });

  document.addEventListener("keydown", (e) => {
    if (e.key === "Enter" || e.key === " ") {
      const target = e.target.closest && e.target.closest('[role="button"][data-action]');
      if (target) {
        e.preventDefault();
        handleAction(target);
      }
    }
  });

  if (window.BetterUI) {
    window.BetterUI.init(document);
  }
  render();
})();
