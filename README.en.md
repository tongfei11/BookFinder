# BookFinder

[中文](README.md)

BookFinder searches multiple e-book catalogs and downloads books for use with external readers. It is available for Android, Windows, and macOS and as a separate XTApp for the Xteink X4 Pro.

BookFinder is independent of the listed catalogs. It provides no books or shared accounts. Access only material you are authorized to use.

## BookFinder v0.3.0 (build 0101)

Download the Windows x64 ZIP or universal macOS ZIP (Apple silicon and Intel) from [Releases](https://github.com/tongfei11/BookFinder/releases/tag/v0.3.0). Extract before running.

Use Wi-Fi transfer only on trusted networks. Devices that can reach the HTTP address can upload and download books without a code. Leave the transfer page to stop sharing. On macOS, credentials are stored in a local plaintext file with permissions 0600.

### Android

**Requires Android 7.0 (API 24) or later.** Kindle and Kobo e-readers require a compatible Android ROM. Their stock firmware cannot run the APK. Compatibility varies by model and ROM.

### Installation

Choose an APK from [GitHub Releases](https://github.com/tongfei11/BookFinder/releases/tag/v0.3.0) that matches your Android system architecture. Each APK includes both interfaces.

| Artifact | Architecture |
| --- | --- |
| `BookFinder-0.3.0+101-arm64-v8a.apk` | 64-bit ARM |
| `BookFinder-0.3.0+101-armeabi-v7a.apk` | 32-bit ARM |
| `BookFinder-0.3.0+101-x86_64.apk` | 64-bit x86 |
| `SHA256SUMS.txt` | SHA-256 checksums for all packages |

### Display modes

All three modes are available in the same APK. Choose Full for color or E Ink mode, or select Lite for the native Android interface.

| Mode | Display and controls |
| --- | --- |
| Color (Full) | Material 3 interface with cover art and animated transitions for phones and tablets. |
| E Ink (Full) | High contrast, reduced animation, and full-page navigation by swipe or hardware keys. |
| Lite | Native Android lists for low-memory devices. Use on-screen buttons, volume keys or Page Up/Down to turn pages. |

Full mode supports Simplified Chinese, Traditional Chinese and English. Choose a language in Settings or follow the system language. Lite mode uses the same language setting and follows the system language by default.

### Features

- **Search** — Query 17 configurable sources, including Z-Library, Library Genesis and SF Light Novels. Search simplified and traditional Chinese in parallel and filter results by source.
- **Discovery** — Browse recommendations and rankings from WeRead, Douban Books (including Top 250), Fanqie and other services.
- **Downloads** — Download complete books or combine chapters into EPUB or TXT files. Full mode also supports incremental chapter updates.
- **Library** — Manage downloads, view source information and open books in external readers. Full mode can restore history from the original download folder.
- **Sources and accounts** — Refresh mirror lists, test latency, manage Z-Library sign-in and view the remaining download quota.
- **Updates** — Check GitHub Releases from About and open the download page.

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
