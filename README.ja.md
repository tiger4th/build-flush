[English](README.md) | **日本語**

# BuildFlush

[![Release](https://img.shields.io/github/v/release/tiger4th/build-flush?style=flat)](https://github.com/tiger4th/build-flush/releases/latest)
[![CI](https://github.com/tiger4th/build-flush/actions/workflows/ci.yml/badge.svg)](https://github.com/tiger4th/build-flush/actions/workflows/ci.yml)
[![Platform](https://img.shields.io/badge/platform-macOS%2012%2B-lightgrey?style=flat&logo=apple)](https://github.com/tiger4th/build-flush/releases/latest)
[![License](https://img.shields.io/github/license/tiger4th/build-flush?style=flat)](LICENSE)
[![Buy Me A Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-ffdd00?style=flat&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/tiger4th)

macOS 上のモバイル / Flutter 開発で蓄積しやすいキャッシュ（Xcode・iOS Simulator・CocoaPods・SPM・Gradle・Android SDK・Flutter・Homebrew・Node.js）を安全に可視化・一括整理する Flutter デスクトップアプリです。

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/dashboard-dark-ja.png">
    <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/dashboard-light-ja.png">
    <img src="docs/screenshots/dashboard-light-ja.png" alt="BuildFlush ダッシュボード" width="840">
  </picture>
</p>

## 主な機能

- **ストレージ使用状況の可視化**: Mac 本体の総容量・空き容量と、検出済み開発キャッシュ（シミュレータ間の重複計上を自動排除）・選択中サイズの割合をマルチセグメントバーで表示します。
- **4 段階の影響度ラベル**: 各項目を `推奨・再生成なし` / `次回ビルド時のみ再生成` / `パッケージ再取得が発生` / `要確認（履歴・データ初期化）` に分類し、安全に選択できます。
- **最新バージョンの自動保護**: DeviceSupport・Gradle Wrapper / Daemon ログ・Android Studio キャッシュ/ログ・Xcode DocumentationCache・FVM（チャンネル名および `default` も保護）・Xcode Archives・iOS シミュレータランタイム・Android NDK などで最新 N 件（設定変更可）を自動保護します。
- **実行コマンドの事前プレビュー**: 確認ダイアログで実際に実行するコマンドをシンタックスハイライト表示し、コピーも可能です。
- **エコシステム別の表示・フィルタ・並び替え**: Xcode / Android / Flutter / CLI のアイコン表示とエコシステムフィルタ、インクリメンタル検索、影響度フィルタ、`0 MB を隠す`、`推奨度順` / `サイズ順` / `エコシステム順` の並び替えに対応しています。
- **Flutter プロジェクト親フォルダの自動検出・複数対応**: `~/Developer` や `~/git` などの定番フォルダを自動検出し、設定ダイアログから複数フォルダの追加・削除や自動検出への復元ができます。
- **多言語対応**: English / 日本語 / システム言語の切り替えに対応しています。
- **外観テーマ切替**: ライト / ダーク / システム設定の切り替えに対応しています。
- **内訳展開と個別選択**: 複数パスが検出されたカードを展開し、サイズ確認・Finder 表示・特定パスの除外ができます。
- **ゴミ箱移動モード**: ファイル・フォルダ削除時に完全削除せず `~/.Trash` へ移動するモードを切り替えられます（CLI コマンドによる削除は対象外）。
- **起動中ツールの事前チェック**: `Xcode` / `Android Studio` / `Gradle Daemon` / `Android エミュレータ` の起動を検出し、カードと確認ダイアログで警告します。
- **設定の永続化**: `~/Library/Application Support/build_flush/settings.json` にゴミ箱モード・保護件数・Flutter プロジェクト親フォルダ・表示言語・テーマを自動保存します。
- **キーボードショートカット**: `⌘R`（再スキャン）、`⌘A`（すべて選択、検索欄フォーカス外）、`⌘⌫`（一括クリーンアップ確認、検索欄フォーカス外）。
- **進捗表示と中断**: 一括実行中は `X / N` の進捗表示と「中断」ボタンで残りの処理を安全に停止できます。

## スクリーンショット

### 実行確認ダイアログ（コマンドプレビュー）

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/confirm-dialog-dark-ja.png">
    <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/confirm-dialog-light-ja.png">
    <img src="docs/screenshots/confirm-dialog-light-ja.png" alt="BuildFlush 実行確認ダイアログ" width="760">
  </picture>
</p>

### 設定ダイアログ

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-dark-ja.png">
    <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/settings-light-ja.png">
    <img src="docs/screenshots/settings-light-ja.png" alt="BuildFlush 設定ダイアログ" width="760">
  </picture>
</p>

## インストール・初回起動（GitHub Releases）

### 対応 OS
- macOS 12 (Monterey) 以降（Universal Binary: Apple Silicon / Intel 両対応）

### 手順
1. GitHub Releases から `BuildFlush-vX.Y.Z-macos.dmg` をダウンロードします。
2. （任意）チェックサムを検証します。
   ```bash
   shasum -a 256 -c BuildFlush-vX.Y.Z-macos.dmg.sha256
   ```
3. ダウンロードした `.dmg` を開き、`BuildFlush.app` を `Applications` フォルダへドラッグ＆ドロップします。

> **署名・公証および Sandbox について**
>
> 本アプリは Apple Developer ID による署名・公証（Notarization）を行っていません。また、Xcode・Gradle・Flutter 等の各種開発者キャッシュを読み書きするため、macOS App Sandbox を無効にしています。

初回起動時に macOS の Gatekeeper によって「開発元を確認できないため開けません」または「壊れているため開けません」と表示された場合は、以下のいずれかの方法で起動を許可してください。

- **ターミナルで隔離属性を削除する（推奨）**:
  ```bash
  xattr -cr /Applications/BuildFlush.app
  ```
- **システム設定から許可する**:
  「システム設定 > プライバシーとセキュリティ」を開き、ブロックされた `BuildFlush.app` の横にある「このまま開く」をクリックします。

## 対象キャッシュ一覧（全 28 項目）

### 推奨・再生成なし
| 項目 | 主な対象パス / コマンド |
| --- | --- |
| iOS DeviceSupport（古い実機シンボルデータ） | `~/Library/Developer/Xcode/iOS DeviceSupport` |
| 不要な iOS シミュレータ・古い dyld キャッシュ削除 | `xcrun simctl delete unavailable` + `~/Library/Developer/CoreSimulator/Caches` |
| Gradle Wrapper（古い Gradle 本体バージョン） | `~/.gradle/wrapper/dists` |
| Gradle Daemon ログ（古いバージョン） | `~/.gradle/daemon` |
| Android Studio 古いキャッシュ・ログ | `~/Library/Caches/Google/AndroidStudio*`, `~/Library/Logs/Google/AndroidStudio*` |
| Xcode DocumentationCache | `~/Library/Caches/com.apple.dt.XCode/DocumentationCache` |
| Xcode / CoreSimulator ログ | `~/Library/Developer/Xcode/iOS Device Logs`, `~/Library/Logs/CoreSimulator` |
| Homebrew キャッシュ | `brew cleanup -s` (`~/Library/Caches/Homebrew`) |

### 次回ビルド時のみ再生成
| 項目 | 主な対象パス / コマンド |
| --- | --- |
| Xcode DerivedData | `~/Library/Developer/Xcode/DerivedData/*` |
| Xcode Previews（SwiftUI プレビューキャッシュ） | `xcrun simctl --set previews delete all` + `~/Library/Developer/Xcode/UserData/Previews` |
| Android ビルドキャッシュ | `~/.android/cache`, `~/.android/build-cache` |
| Flutter プロジェクトの `.dart_tool/build/` | `<projectsRoot>/**/.dart_tool/build`（`package_config.json` は保護） |
| Flutter プロジェクトの `android/.gradle/` | `<projectsRoot>/**/android/.gradle` |

### パッケージ再取得が発生
| 項目 | 主な対象パス / コマンド |
| --- | --- |
| CocoaPods キャッシュ | `pod cache clean --all` / `~/Library/Caches/CocoaPods` |
| CocoaPods Spec リポジトリキャッシュ | `~/.cocoapods/repos/*` |
| Swift Package Manager (SPM) キャッシュ | `~/Library/Caches/org.swift.swiftpm` |
| Android Gradle キャッシュ | `~/.gradle/caches` |
| Dart / Flutter パッケージキャッシュ | `dart pub cache clean -f` (`~/.pub-cache`) |
| npm / Yarn / pnpm キャッシュ | `~/.npm/_cacache`, `~/Library/Caches/Yarn`, `~/Library/pnpm/store` |

### 要確認（対象パス・履歴・データ初期化）
| 項目 | 主な対象パス / コマンド |
| --- | --- |
| Flutter プロジェクトの `build/` ディレクトリ | `<projectsRoot>/**/build` |
| Flutter プロジェクトの `ios/Pods`・`macos/Pods` | `<projectsRoot>/**/{ios,macos}/Pods` |
| FVM（古い Flutter SDK バージョン） | `~/fvm/versions/*` |
| Xcode Archives（過去のビルドアーカイブ） | `~/Library/Developer/Xcode/Archives/*` |
| iOS シミュレータランタイム（古い OS イメージ） | `xcrun simctl runtime list / delete` |
| iOS シミュレータのキャッシュ・データ | `xcrun simctl erase all` (`~/Library/Developer/CoreSimulator/Devices`) |
| Android SDK 古い NDK バージョン | `<ANDROID_SDK>/ndk/*` |
| Android SDK 未使用システムイメージ | `<ANDROID_SDK>/system-images/*` |
| Android エミュレータ (AVD) スナップショット・キャッシュ | `~/.android/avd/*.avd/{snapshots, cache.img*}` |

## 開発・実行方法

### 動作環境
- macOS
- Flutter SDK（Dart `^3.13.3`）

### コマンド
```bash
# 依存パッケージ取得
flutter pub get

# macOS アプリ起動
flutter run -d macos

# 静的解析
flutter analyze

# テスト実行
flutter test

# macOS リリースビルド
flutter build macos --release
```

## ディレクトリ構成

```text
lib/
├── main.dart                          # アプリエントリポイント
├── l10n/
│   ├── app_en.arb                     # 英語リソース
│   ├── app_ja.arb                     # 日本語リソース
│   ├── app_localizations*.dart        # 生成されたローカライズコード
│   └── l10n_helper.dart               # ローカライズ取得ヘルパー
├── models/
│   ├── app_settings.dart              # 永続化設定モデル
│   └── cache_item.dart                # キャッシュ項目・影響度・起動中ツールモデル
├── screens/
│   └── dashboard_screen.dart          # 状態管理とダッシュボード画面構成
├── services/
│   ├── cache_category_catalog.dart    # カテゴリ定義・コマンド生成・連動再スキャン
│   ├── cache_cleaner_service.dart     # スキャン・削除・起動中ツール検出サービス
│   ├── file_system_operations.dart    # Isolate 用ファイル操作（サイズ計測・削除・ゴミ箱移動・探索）
│   ├── process_runner.dart            # 外部プロセス実行の抽象化（DI 用）
│   ├── settings_service.dart          # ローカル JSON 設定永続化サービス
│   └── version_comparator.dart        # 自然順・バージョン比較ユーティリティ
└── widgets/
    ├── cache_item_card.dart           # キャッシュ項目カード（内訳展開・個別選択対応）
    ├── confirm_clean_dialog.dart      # 実行確認ダイアログ
    ├── dashboard_footer.dart          # フッター（選択合計・一括実行・進捗・中断）
    ├── ecosystem_icon.dart            # エコシステム別アイコンウィジェット
    ├── highlighted_command_line.dart  # コマンド行シンタックスハイライト
    ├── settings_dialog.dart           # 設定ダイアログ
    └── storage_summary_header.dart    # ヘッダー・ストレージ使用状況バー
```

## 免責事項

本アプリは開発用キャッシュや一時ファイル・シミュレータデータ等を削除します。安全に配慮した設計（最新バージョンの自動保護、確認ダイアログでのコマンド事前プレビュー、ゴミ箱移動モード等）を行っていますが、**実行前に必ず削除対象とプレビュー内容をご確認のうえ、必要なデータ（特に Xcode Archives やシミュレータ内のデータなど）は事前にバックアップしてください**。本アプリの利用によって生じたいかなる損害についても、開発者は責任を負いません。ご自身の責任のもとでご利用ください。

## 開発を支援する

BuildFlush が Mac のストレージ整理にお役に立ったら、コーヒー 1 杯分の応援をいただけると嬉しいです。

[![Buy Me A Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-ffdd00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/tiger4th)

## ライセンス

[MIT License](LICENSE)
