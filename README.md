# Genesis (iOS 18+ Manga Reader)

A clean-room, Pure Swift **iOS 18+** manga reader built around **Liquid Glass & Bento UI**, SQLite/GRDB persistence, offline `.cbz`/`.zip` reading, and **Tachimanga (`.tmb`) + Eclipse (`.eclipsebk`)** backup import with conflict resolution.

## Workspace Layout
- `Packages/GenesisCore/` — Pure Swift 6 library (`GRDB`, `ZIPFoundation`, `CryptoKit`) containing data models, migrations, local `.cbz` page reader, `TachiyomiSourceHash`, and `.tmb` / `.eclipsebk` importers + unit tests (`swift test`).
- `GenesisApp/` — iOS 18+ SwiftUI app (`Home`, `Library`, `Search | Sources`, `Manga Details`, minimalist edge-to-edge `Reader`, `History`, and `Settings` + `.tmb`/`.eclipsebk` Smart Merge UI).
- `project.yml` — XcodeGen specification (`com.genesis.manga`, iOS 18.0, Swift 6.0).
- `.github/workflows/ios-build.yml` — macOS CI workflow that runs `GenesisCoreTests`, generates `Genesis.xcodeproj`, compiles a Release `.app`, and exports `Genesis-unsigned.ipa`.
- `design-showcase/` — Interactive browser UI prototype & visual regression harness.
- `docs/DESIGN_DOCUMENT.md` & `DESIGN.md` — Application architecture & design tokens.

---

## Build & Sideload onto Your iPhone 13 Pro (From Windows, No Mac Required)

### 1. Push to GitHub to Build `Genesis-unsigned.ipa`
1. Create a new repository on GitHub (e.g. `genesis-ios`). Keep it **Public** for unlimited free macOS GitHub Actions minutes, or **Private** (uses ~200 free macOS min/month).
2. From `d:\AntiGrav\Manga IOS App`, push your `main` branch:
   ```powershell
   git add .
   git commit -m "Phase 0: Genesis iOS 18 Pure Swift scaffold"
   git branch -M main
   git remote add origin https://github.com/<YOUR_USERNAME>/<YOUR_REPO>.git
   git push -u origin main
   ```
3. On GitHub, open the **Actions** tab → **Build Unsigned Genesis IPA** → wait ~4–6 minutes for the green check → download the **`Genesis-unsigned-ipa`** artifact and unzip **`Genesis-unsigned.ipa`**.

### 2. Install onto Your iPhone 13 Pro from Windows
Using your **Free Apple ID** (with **Sideloadly** or **SideStore**):
1. Install Apple's classic (non-Microsoft Store) **iTunes** and **iCloud** desktop installers on Windows so Apple USB device drivers are available.
2. Install **Sideloadly** on Windows, plug your **iPhone 13 Pro** in via USB (tap **Trust** on the iPhone).
3. Drag **`Genesis-unsigned.ipa`** into Sideloadly, enter your Apple ID, and click **Start**.
4. On your iPhone 13 Pro:
   - Enable **Settings → Privacy & Security → Developer Mode** (requires a quick reboot if not already on).
   - Trust your developer profile under **Settings → General → VPN & Device Management**.
5. Launch **Genesis**!

> **Note on Free Apple ID sideloading:** Sideloaded apps refresh every **7 days** (you can switch to **SideStore** later for wireless refreshes right from your iPhone). Automatic iCloud CloudKit sync activates later if you build with a paid \$99/yr Apple Developer account; manual `.tmb`, `.eclipsebk`, `.cbz`, and Files backups work immediately on a Free Apple ID.

---

## Testing Your Real Backups & Local Manga on iPhone
- Copy a `.tmb`, `.eclipsebk`, or `.cbz` file to **Files app → On My iPhone → Genesis** (or via AirDrop / iTunes File Sharing).
- Open **Genesis → Settings → Backup & Import (.tmb / .eclipsebk)** to run a dry-run preview + Smart Merge conflict check, or **Search/Sources → Sources → Local Manga** to open a `.cbz` file directly in the full-screen reader.
