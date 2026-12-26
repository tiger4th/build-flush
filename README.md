**English** | [日本語](README.ja.md)

# BuildFlush

[![Release](https://img.shields.io/github/v/release/tiger4th/build-flush?style=flat)](https://github.com/tiger4th/build-flush/releases/latest)
[![CI](https://github.com/tiger4th/build-flush/actions/workflows/ci.yml/badge.svg)](https://github.com/tiger4th/build-flush/actions/workflows/ci.yml)
[![Platform](https://img.shields.io/badge/platform-macOS%2012%2B-lightgrey?style=flat&logo=apple)](https://github.com/tiger4th/build-flush/releases/latest)
[![License](https://img.shields.io/github/license/tiger4th/build-flush?style=flat)](LICENSE)
[![Buy Me A Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-ffdd00?style=flat&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/tiger4th)

A Flutter desktop app for macOS that safely inspects and cleans developer caches accumulated across mobile and Flutter development (Xcode, iOS Simulator, CocoaPods, SPM, Gradle, Android SDK, Flutter, Homebrew, and Node.js).

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/dashboard-dark-en.png">
    <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/dashboard-light-en.png">
    <img src="docs/screenshots/dashboard-light-en.png" alt="BuildFlush Dashboard" width="840">
  </picture>
</p>

## Features

- **Storage Usage Visualization**: Displays total and available Mac storage alongside detected developer caches (automatically deduplicating overlapping simulator sizes) and selected reclaimable space in a multi-segment bar.
- **4-Level Impact Labels**: Categorizes every target as `Recommended`, `Rebuild`, `Redownload`, or `Caution` so you can select items safely.
- **Automatic Latest-Version Protection**: Keeps the latest N versions (configurable) for DeviceSupport, Gradle Wrapper / Daemon logs, Android Studio caches/logs, Xcode DocumentationCache, FVM (also protects channel names and `default`), Xcode Archives, iOS Simulator runtimes, and Android NDK.
- **Command Preview Before Execution**: Shows syntax-highlighted CLI commands in the confirmation dialog with copy support.
- **Ecosystem Icons, Filtering & Sorting**: Supports Xcode / Android / Flutter / CLI icons and ecosystem filtering, incremental search, impact filters, `Hide 0 MB`, and sorting by `Impact`, `Size`, or `Ecosystem`.
- **Auto-Detection & Multiple Project Root Folders**: Automatically detects common parent directories (e.g., `~/Developer`, `~/git`) and lets you add, remove, or restore auto-detection for multiple Flutter project roots in Settings.
- **Multilingual UI**: Switch between English, Japanese, and System language.
- **Theme Switching**: Supports Light, Dark, and System appearance modes.
- **Breakdown Expansion & Per-Path Exclusion**: Expand multi-path cards to inspect individual sizes, reveal paths in Finder, or exclude specific items.
- **Trash Mode**: Option to move files and directories to `~/.Trash` instead of permanently deleting them (does not apply to CLI-based cleanup commands).
- **Running Tool Detection**: Detects running `Xcode`, `Android Studio`, `Gradle Daemon`, and `Android Emulator` processes and warns on both cards and confirmation dialogs.
- **Persistent Settings**: Saves Trash Mode, keep-latest count, Flutter project root folders, language, and theme to `~/Library/Application Support/build_flush/settings.json`.
- **Keyboard Shortcuts**: `⌘R` (rescan), `⌘A` (select all, outside search field), `⌘⌫` (open batch cleanup confirmation, outside search field).
- **Progress & Cancellation**: Displays `X / N` progress during batch cleanup and lets you safely stop remaining items.

## Screenshots

### Confirmation Dialog (Command Preview)

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/confirm-dialog-dark-en.png">
    <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/confirm-dialog-light-en.png">
    <img src="docs/screenshots/confirm-dialog-light-en.png" alt="BuildFlush Confirmation Dialog" width="760">
  </picture>
</p>

### Settings

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-dark-en.png">
    <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/settings-light-en.png">
    <img src="docs/screenshots/settings-light-en.png" alt="BuildFlush Settings" width="760">
  </picture>
</p>

## Installation & First Launch (GitHub Releases)

### Requirements
- macOS 12 (Monterey) or later (Universal Binary for Apple Silicon and Intel)

### Steps
1. Download `BuildFlush-vX.Y.Z-macos.dmg` from GitHub Releases.
2. *(Optional)* Verify the SHA-256 checksum:
   ```bash
   shasum -a 256 -c BuildFlush-vX.Y.Z-macos.dmg.sha256
   ```
3. Open the downloaded `.dmg` and drag `BuildFlush.app` into the `Applications` folder.

> **Code Signing, Notarization & Sandbox**
>
> BuildFlush is distributed without an Apple Developer ID signature or notarization. In addition, macOS App Sandbox is disabled so the app can inspect and clean developer cache directories across Xcode, Gradle, Flutter, and related tools.

If macOS Gatekeeper blocks the app on first launch ("cannot be opened because the developer cannot be verified" or "is damaged and can't be opened"), allow it using either method below:

- **Remove the quarantine attribute in Terminal (recommended)**:
  ```bash
  xattr -cr /Applications/BuildFlush.app
  ```
- **Allow via System Settings**:
  Open **System Settings > Privacy & Security** and click **Open Anyway** next to `BuildFlush.app`.

## Supported Caches (28 Items)

### Recommended (No Regeneration)
| Item | Primary Path / Command |
| --- | --- |
| iOS DeviceSupport (old symbol data) | `~/Library/Developer/Xcode/iOS DeviceSupport` |
| Unavailable iOS Simulators & old dyld caches | `xcrun simctl delete unavailable` + `~/Library/Developer/CoreSimulator/Caches` |
| Gradle Wrapper (old Gradle versions) | `~/.gradle/wrapper/dists` |
| Gradle Daemon logs (old versions) | `~/.gradle/daemon` |
| Android Studio old caches & logs | `~/Library/Caches/Google/AndroidStudio*`, `~/Library/Logs/Google/AndroidStudio*` |
| Xcode DocumentationCache | `~/Library/Caches/com.apple.dt.XCode/DocumentationCache` |
| Xcode / CoreSimulator logs | `~/Library/Developer/Xcode/iOS Device Logs`, `~/Library/Logs/CoreSimulator` |
| Homebrew cache | `brew cleanup -s` (`~/Library/Caches/Homebrew`) |

### Rebuild Needed (Regenerated on Next Build)
| Item | Primary Path / Command |
| --- | --- |
| Xcode DerivedData | `~/Library/Developer/Xcode/DerivedData/*` |
| Xcode Previews (SwiftUI preview caches) | `xcrun simctl --set previews delete all` + `~/Library/Developer/Xcode/UserData/Previews` |
| Android build caches | `~/.android/cache`, `~/.android/build-cache` |
| Flutter `.dart_tool/build/` | `<projectsRoot>/**/.dart_tool/build` (`package_config.json` is preserved) |
| Flutter `android/.gradle/` | `<projectsRoot>/**/android/.gradle` |

### Redownload Needed (Re-fetches Packages)
| Item | Primary Path / Command |
| --- | --- |
| CocoaPods cache | `pod cache clean --all` / `~/Library/Caches/CocoaPods` |
| CocoaPods Spec repo cache | `~/.cocoapods/repos/*` |
| Swift Package Manager (SPM) cache | `~/Library/Caches/org.swift.swiftpm` |
| Android Gradle cache | `~/.gradle/caches` |
| Dart / Flutter package cache | `dart pub cache clean -f` (`~/.pub-cache`) |
| npm / Yarn / pnpm caches | `~/.npm/_cacache`, `~/Library/Caches/Yarn`, `~/Library/pnpm/store` |

### Caution (Review Paths, History & Data Reset)
| Item | Primary Path / Command |
| --- | --- |
| Flutter `build/` directories | `<projectsRoot>/**/build` |
| Flutter `ios/Pods` & `macos/Pods` | `<projectsRoot>/**/{ios,macos}/Pods` |
| FVM (old Flutter SDK versions) | `~/fvm/versions/*` |
| Xcode Archives (past build archives) | `~/Library/Developer/Xcode/Archives/*` |
| iOS Simulator runtimes (old OS images) | `xcrun simctl runtime list / delete` |
| iOS Simulator caches & data | `xcrun simctl erase all` (`~/Library/Developer/CoreSimulator/Devices`) |
| Android SDK old NDK versions | `<ANDROID_SDK>/ndk/*` |
| Android SDK unused system images | `<ANDROID_SDK>/system-images/*` |
| Android Emulator (AVD) snapshots & caches | `~/.android/avd/*.avd/{snapshots, cache.img*}` |

## Development & Build

### Prerequisites
- macOS
- Flutter SDK (Dart `^3.13.3`)

### Commands
```bash
# Install dependencies
flutter pub get

# Run macOS app
flutter run -d macos

# Static analysis
flutter analyze

# Run tests
flutter test

# Build release app for macOS
flutter build macos --release
```

## Directory Structure

```text
lib/
├── main.dart                          # Application entrypoint
├── l10n/
│   ├── app_en.arb                     # English localization resources
│   ├── app_ja.arb                     # Japanese localization resources
│   ├── app_localizations*.dart        # Generated localization classes
│   └── l10n_helper.dart               # Localization lookup helpers
├── models/
│   ├── app_settings.dart              # Persistent settings model
│   └── cache_item.dart                # Cache item, impact level, and running tool models
├── screens/
│   └── dashboard_screen.dart          # State management and dashboard layout
├── services/
│   ├── cache_category_catalog.dart    # Category definitions, command generation, related rescans
│   ├── cache_cleaner_service.dart     # Scanning, cleaning, and running tool detection service
│   ├── file_system_operations.dart    # Isolate file operations (sizing, deleting, trashing, scanning)
│   ├── process_runner.dart            # External process execution abstraction (for DI)
│   ├── settings_service.dart          # Local JSON settings persistence service
│   └── version_comparator.dart        # Natural and version comparison utilities
└── widgets/
    ├── cache_item_card.dart           # Cache item card with expansion and per-path selection
    ├── confirm_clean_dialog.dart      # Confirmation dialog
    ├── dashboard_footer.dart          # Footer (selected total, batch action, progress, cancel)
    ├── ecosystem_icon.dart            # Ecosystem icon widget
    ├── highlighted_command_line.dart  # Command line syntax highlighting
    ├── settings_dialog.dart           # Settings dialog
    └── storage_summary_header.dart    # Header and multi-segment storage bar
```

## Disclaimer

BuildFlush deletes developer caches, temporary files, and simulator data. Although it includes safety measures such as automatic protection of recent versions, command previews prior to execution, and Trash Mode, **please always review the previewed targets and commands before running cleanup and back up any important data (such as Xcode Archives or simulator data)**. This software is provided "as is" at your own risk; the author assumes no liability for any damages or data loss resulting from its use.

## Support

If BuildFlush helps free up space on your Mac, consider supporting its development with a coffee!

[![Buy Me A Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-ffdd00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/tiger4th)

## License

[MIT License](LICENSE)
