# BookFinder

[中文](README.md)

A multi-source e-book search and download client built for Chinese readers and E-Ink devices, shipping in two editions:

- **Android Edition (`v0.2.1`, build `0074`)**: Flutter client derived from OpenlibExtended (AGPL-3.0) shipping both the full Material 3 Expressive UI and a pure-native Android 2D E-Ink **Lite Mode** backed by a headless `FlutterEngine`, covering modern phones/tablets as well as 512 MB–1 GB low-RAM / GPU-less E-Ink readers (KPW3/4/5, Kobo on Android, Nook GlowLight, etc.).
- **Xteink X4 Pro Edition (XTApp build `0031`)**: Standalone Lua implementation (MIT) tailored for the Xteink X4 Pro with touch and hardware-key navigation.

This is not an official Z-Library or catalog app. It does not host books or distribute shared accounts. Only access material you are entitled to use.

---

## Android Edition (`v0.2.1` · build `0074`)

### Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/home.png" width="180" alt="Home" /><br /><sub>Home & Trending</sub></td>
    <td align="center"><img src="docs/screenshots/rankings.png" width="180" alt="Rankings" /><br /><sub>Rankings & Sources</sub></td>
    <td align="center"><img src="docs/screenshots/search-results.png" width="180" alt="Search Results" /><br /><sub>Multi-Source Search</sub></td>
    <td align="center"><img src="docs/screenshots/book-detail.png" width="180" alt="Book Details" /><br /><sub>Details & Download</sub></td>
    <td align="center"><img src="docs/screenshots/settings.png" width="180" alt="Settings" /><br /><sub>Sources & Settings</sub></td>
  </tr>
</table>

### Highlights

- **Concurrent Multi-Source Search (Full Files + Chapter-Merged EPUB/TXT)**:
  - Enabled by default on fresh install: **Z-Library**, **Library Genesis**, **CopyManga**, **SFACG**, **Biquge (multi-mirror)**, and **Quanben**.
  - Optional (Settings -> Sources): **Haodoo**, **KGbook**, **WeLib**, **Yabook**, **Wenku8**, **Novelia**, **Ixdzs8**, **Dingdian888**, **Sudugu**, **Shuhaige**, and **Linovelib**.
  - Simplified/Traditional Chinese sync search enabled by default, tappable source filter chips on both Search Results and Download History, live countdown + auto-retry on rate-limited sources, and batch/in-place chapter update checks.
- **Full Paginated Rankings & Source Recommendations**:
  - WeRead, Douban (full **Top 250**), Fanqie, SFACG (Month/Reward/Sales), CopyManga, Novelia (Hot/Wenku), JJWXC, 17K, Qimao, Zongheng, and direct source recommendations, paginated at 20 items/page (up to 250 for Top 250, 100 for other rankings).
- **Separate Mirror Updates & Speed Testing**:
  - Dedicated **Mirror Updates** (Z-Library / LibGen / WeLib) and **Speed Test** pages with persisted last-working-host priority, circuit breaking, and safe cross-origin `302` redirect handling.
- **Persistent Download Queue & Hidden History Manifest**:
  - Active downloads (including chaptered books with persistent chapter disk cache) automatically restore and resume after crashes or in-place upgrades.
  - Maintains a hidden `.bookfinder_history.json` in the chosen storage folder (both filesystem and Android SAF) so history and chapter sync state survive re-installs.
- **Secure Credentials & Quota Handling**:
  - Z-Library session credentials and custom proxy passwords are encrypted via Android Keystore (never stored in plaintext SQLite preferences or logs, and cookies are never attached to CDN downloads).
- **Color, E-Ink & Native Lite Mode**:
  - **Color mode (Full)**: Material 3 Expressive capsule search bars, shared-element `Hero` cover & title transitions into detail screens, smooth list/tab transitions, and Android predictive back gestures.
  - **E-Ink mode (Full)**: High-contrast monochrome palette, zero motion & zero indeterminate progress animations, compact result cards, collapsed source chips, and horizontal/vertical swipe + hardware-key paging.
  - **Native E-Ink Lite Mode (auto-enabled on `< 1.5 GB` RAM / `isLowRamDevice` / SwiftShader GPU-less devices)**: Pure Android 2D Views + headless `FlutterEngine` sharing 100% of search, download, Z-Library account, and library logic — sub-2s cold start, instant tap feedback, Volume/PageUp/PageDown hardware paging, and one-tap switching between **Lite** and **Full** in onboarding & Settings.
  - **Low-Spec Performance Mode & In-App Update Checker**: Tighter 10 MB / 20-item image cache, downsampled covers, 2-source search concurrency with 450 ms UI throttling, lazy startup probing, disabled background WebView by default on low-RAM devices, and GitHub Releases update checking in About / Settings.

### Download and Install

Download the APK matching your device ABI from [Releases · v0.2.1](https://github.com/tongfei11/BookFinder/releases/tag/v0.2.1):

| Artifact | Target Devices |
| --- | --- |
| `BookFinder-0.2.1+74-arm64-v8a.apk` | **Recommended** for most modern Android phones, tablets, and 64-bit E-Ink readers |
| `BookFinder-0.2.1+74-armeabi-v7a.apk` | Older 32-bit Android devices and E-Ink readers (KPW3, Kobo, Nook, etc.) |
| `BookFinder-0.2.1+74-x86_64.apk` | x86_64 emulators or tablets |
| `SHA256SUMS.txt` | SHA-256 checksums for all APKs |

> `v0.2.0` introduces a new release signing certificate. Uninstall `v0.1.x` or Debug builds before installing; re-selecting your previous storage folder automatically re-imports existing books.

### Build & Test (Android)

```sh
flutter pub get
flutter gen-l10n
dart analyze lib/ test/
flutter test
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/app/outputs/symbols
```

---

## Xteink X4 Pro Edition (XTApp build `0031`)

### Features

- Website search, book details and explicit download actions, EPUB/TXT format selection.
- Server discovery, account sessions retained when switching servers, live account quota.
- Download waiting time, downloaded-file list, open and delete.
- E-ink friendly black-and-white lists, hardware-key/swipe detail paging, fixed action footer.
- Follows the system language: Chinese for `zh` and `zh-TW`, English fallback for all others. Book titles, authors and descriptions remain in their original language.

### Download and Install

Download **BookFinder-0031.xtapp** from [Releases](https://github.com/tongfei11/BookFinder/releases). Put the reader into USB mode, copy it to the SD card, safely eject, then tap the package in the reader's file manager to install.

Requires Gancao firmware. Reader opening was verified on X4 Pro firmware 26112101. English physical-device layout testing is pending. The package is built and self-checked by Studio's encrypted packager. Source code is in `xtapp/`.

### First Use (XTApp)

1. Tap **Check server** at the bottom of the home screen to try the built-in original-domain candidates. If unavailable, tap **Check mirror** to refresh and check addresses from the directory below.
2. Tap **Log in** at the top right and enter your own Z-Library email and password. After login, the button becomes **Account**, and the home screen shows your download quota.
3. Enter a title, author or ISBN on the home screen and tap **Search**. Use page buttons or hardware keys to browse the list.
4. Tap **View** to inspect details, then tap **Download** at the bottom. Choose a format if multiple formats are available.
5. Open **Downloads** from the home screen to open a file in the system reader or delete it with confirmation.

### Server and Mirror Sources (XTApp)

| Home button | Source and behavior |
| --- | --- |
| Check server | Tries built-in original-domain candidates, including `https://z-lib.gd`. See [xtapp/mirrors.lua](xtapp/mirrors.lua). |
| Check mirror | Reads [dongyubin/Awesome-Zlibrary](https://github.com/dongyubin/Awesome-Zlibrary) at runtime, extracts accessible mainland-China mirrors, caches and checks them. |

Protocol research references [heartleo/zlib](https://github.com/heartleo/zlib); this client is independently implemented in Lua.

### Limits & Offline Tests (XTApp)

- Direct downloads are limited to **8 MiB** by the current firmware; download status shows elapsed waiting time rather than simulated percentages.
- Run the six offline regression scripts in `tests/` with `uv run --no-project --with lupa python tests/<script>.py`.

---

## Licensing

- **Android Flutter client** (`lib/`, `android/`, `test/`, derived from OpenlibExtended): **AGPL-3.0** — see [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md).
- **XTApp client** (`xtapp/`, `tests/`): **MIT** — see [NOTICE.md](NOTICE.md).
