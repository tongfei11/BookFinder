# BookFinder

[中文](README.md)

A multi-source e-book search and download client built for Chinese readers and E-Ink devices, shipping in two editions:

- **Android Edition (`v0.1.0`, build `0018`)**: Flutter client derived from OpenlibExtended (AGPL-3.0), supporting both color phones/tablets and monochrome/color E-Ink readers with a focused "search -> download -> open in external reader" workflow.
- **Xteink X4 Pro Edition (XTApp build `0031`)**: Standalone Lua implementation (MIT) tailored for the Xteink X4 Pro with touch and hardware-key navigation.

This is not an official Z-Library or catalog app. It does not host books or distribute shared accounts. Only access material you are entitled to use.

---

## Android Edition (`v0.1.0` · build `0018`)

### Highlights

- **Concurrent Multi-Source Search**:
  - Enabled by default: **Z-Library**, **LibGen**, **Haodoo**, **KGbook**, and **Ixdzs8** (automatically extracts `.txt` from downloaded `.zip` archives).
  - Optional (Settings -> Edit): **WeLib** (seeded with `welib.gl` + interactive browser captcha handoff) and **Yabook** (`yabook.blog`, tagged as cloud-drive with browser open & copy-link actions).
  - Simplified/Traditional Chinese sync search and tappable source filter chips.
- **Mirror Aggregation & Local Probing**:
  - Combines `open-slum.org`, backup catalogues, `Awesome-Zlibrary`, and pinned custom mirrors.
  - Progressive local probing, persisted last-working host priority, circuit breaking, and safe cross-origin `302` redirect handling (stripping credentials on untrusted hosts).
- **Z-Library Account & Quota**:
  - Credentials encrypted with Android Keystore (never logged or attached to CDN downloads).
  - Live remaining quota display and actionable handling for `429` rate limits, `517` blocks, and interactive browser verification.
- **Dual-Display & External Readers**:
  - **Color mode**: Material 3 UI with System/Light/Dark themes, Chinese trending recommendations, and WeRead/Douban/Fanqie rankings.
  - **E-Ink mode**: High-contrast monochrome palette, animations disabled, paging and hardware page-turn keys, optional covers, and throttled progress updates.
  - Android SAF directory picker (no broad all-files permission required) and direct handoff to external e-book readers.

### Download and Install

Download the APK matching your device ABI from [Releases · android-v0.1.0](https://github.com/tongfei11/BookFinder/releases/tag/android-v0.1.0):

| Artifact | Target Devices |
| --- | --- |
| `BookFinder-android-v0.1.0-arm64-v8a.apk` | **Recommended** for most modern Android phones, tablets, and 64-bit E-Ink readers |
| `BookFinder-android-v0.1.0-armeabi-v7a.apk` | Older 32-bit Android devices and E-Ink readers |
| `BookFinder-android-v0.1.0-x86_64.apk` | x86_64 emulators or tablets |
| `SHA256SUMS.txt` | SHA-256 checksums for all APKs |

> If you previously installed a Debug-signed test build, uninstall it first before installing this formally signed release. Future official releases can upgrade in place.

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
