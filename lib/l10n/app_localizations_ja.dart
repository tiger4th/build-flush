// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'BuildFlush';

  @override
  String get appBadge => 'macOS Developer Cleaner';

  @override
  String get appTagline =>
      'Xcode・iOS Simulator・CocoaPods・Gradle・Flutter の開発キャッシュを安全に可視化＆一括削除';

  @override
  String get trashModeBadge => 'ゴミ箱モード';

  @override
  String get settingsTooltip => '設定';

  @override
  String get rescanTooltip => '再スキャン (⌘R)';

  @override
  String get rescanLabel => '再スキャン';

  @override
  String get scanningLabel => 'スキャン中...';

  @override
  String get storageTitle => 'Mac ストレージ状況 (Macintosh HD)';

  @override
  String storageSummary(String available, String total, String usedPercent) {
    return '空き容量: $available / 総容量: $total （使用率 $usedPercent%）';
  }

  @override
  String get storageLoading => 'ストレージ情報を取得中...';

  @override
  String storageTooltipOtherUsed(String size) {
    return 'その他の使用領域: $size';
  }

  @override
  String storageTooltipUnselectedCache(String size) {
    return '開発キャッシュ（未選択）: $size';
  }

  @override
  String storageTooltipSelectedCache(String size) {
    return '選択中の削除対象キャッシュ: $size';
  }

  @override
  String legendOtherUsed(String size) {
    return 'その他の使用済み: $size';
  }

  @override
  String get legendOtherUsedUnknown => 'その他の使用済み: --';

  @override
  String legendDetectedCacheWithPct(
    String size,
    String totalPct,
    String usedPct,
  ) {
    return '対象キャッシュ合計: $size（総容量の $totalPct% / 使用領域の $usedPct%）';
  }

  @override
  String legendDetectedCache(String size) {
    return '対象キャッシュ合計: $size';
  }

  @override
  String legendSelected(String size) {
    return '選択中: $size';
  }

  @override
  String legendAvailable(String size) {
    return '空き: $size';
  }

  @override
  String toolbarTitleAll(int count) {
    return 'クリーンアップ対象項目 ($count)';
  }

  @override
  String toolbarTitleFiltered(int visible, int total) {
    return 'クリーンアップ対象項目 ($visible / $total)';
  }

  @override
  String get selectRecommended => '推奨項目のみ選択';

  @override
  String get selectAll => 'すべて選択';

  @override
  String get deselectAll => '選択解除';

  @override
  String get searchHint => '項目名・パスで検索...';

  @override
  String get filterAll => 'すべて';

  @override
  String get filterRecommended => '推奨';

  @override
  String get filterRebuild => '再ビルド';

  @override
  String get filterRedownload => '再取得';

  @override
  String get filterCaution => '要確認';

  @override
  String get hideZeroSize => '0 MB を隠す';

  @override
  String get sortImpactOrder => '推奨度順';

  @override
  String get sortSizeDesc => 'サイズ順';

  @override
  String get sortEcosystemOrder => 'エコシステム順';

  @override
  String get ecosystemXcode => 'Xcode';

  @override
  String get ecosystemAndroid => 'Android';

  @override
  String get ecosystemFlutter => 'Flutter';

  @override
  String get ecosystemCliTools => 'CLI';

  @override
  String get filterAllEcosystems => '全エコシステム';

  @override
  String get emptyFilterResult => '条件に一致する項目がありません';

  @override
  String get resetFilters => 'フィルタをリセット';

  @override
  String get changeFolderButton => '対象フォルダ変更';

  @override
  String get manageFoldersButton => 'フォルダ設定';

  @override
  String get projectsFolderNotSetHint => '未設定（設定からフォルダを追加）';

  @override
  String projectsFolderMultipleHint(String firstPattern, int extraCount) {
    return '$firstPattern（他 $extraCount フォルダ）';
  }

  @override
  String get pickProjectsFolderTitle => 'Flutter プロジェクトが含まれる親フォルダを選択';

  @override
  String get openInFinderTooltip => 'Finder で開く';

  @override
  String breakdownLabel(int active, int total) {
    return '内訳 ($active/$total)';
  }

  @override
  String get calculatingLabel => '計算中...';

  @override
  String get deletingLabel => '削除中...';

  @override
  String get deleteButton => '削除';

  @override
  String runningToolBadge(String tool) {
    return '$tool 起動中';
  }

  @override
  String get toolXcode => 'Xcode';

  @override
  String get toolAndroidStudio => 'Android Studio';

  @override
  String get toolGradleDaemon => 'Gradle Daemon';

  @override
  String get toolAndroidEmulator => 'Android エミュレータ';

  @override
  String get impactRecommendedLabel => '推奨・再生成なし';

  @override
  String get impactRecommendedTooltip =>
      '過去の不要ファイルやインストーラキャッシュのため、削除しても現在の開発作業で再生成されず安全に容量を空けられます。';

  @override
  String get impactRebuildLabel => '次回ビルド時のみ再生成';

  @override
  String get impactRebuildTooltip =>
      '過去プロジェクトの不要分は完全に消えますが、現在開発中のプロジェクトは次回ビルド時に再ビルドが走ります。';

  @override
  String get impactRedownloadLabel => 'パッケージ再取得が発生';

  @override
  String get impactRedownloadTooltip =>
      '古いバージョンのキャッシュは消えますが、現在使用中のパッケージは次回インストール・ビルド時に再ダウンロードされます。';

  @override
  String get impactCautionLabel => '要確認（履歴・データ初期化）';

  @override
  String get impactCautionTooltip =>
      'リリース用アーカイブ履歴の削除やシミュレータの全データ初期化を行うため、必要なデータがないか確認してから実行してください。';

  @override
  String footerSelectedPrefix(int count) {
    return '選択中 ($count 項目): ';
  }

  @override
  String footerReclaimable(String size) {
    return '合計 $size 削減可能';
  }

  @override
  String get cancelButton => 'キャンセル';

  @override
  String get cancelingButton => '中断中...';

  @override
  String get stopButton => '中断';

  @override
  String get stoppingButton => '中断中...';

  @override
  String batchProgress(int processed, int total) {
    return 'クリーンアップ中 ($processed / $total)...';
  }

  @override
  String get batchCleanButton => '🚀 選択した項目を一括クリーンアップ';

  @override
  String bannerSuccess(String size) {
    return 'クリーンアップが完了しました（約 $size の空き容量を確保）';
  }

  @override
  String bannerPartialWarning(int success, int failure, String size) {
    return '一部のクリーンアップでエラーが発生しました（成功 $success 件 / 失敗 $failure 件・約 $size 削減）';
  }

  @override
  String bannerFailureWithFreed(int failure, String size) {
    return 'クリーンアップに失敗しました（失敗 $failure 件・約 $size 削減済み）';
  }

  @override
  String bannerFailure(int failure) {
    return 'クリーンアップに失敗しました（$failure 件のエラーを確認してください）';
  }

  @override
  String bannerCanceled(int completed, int remaining, String size) {
    return 'クリーンアップを中断しました（完了 $completed 件 / 未処理 $remaining 件・約 $size 削減）';
  }

  @override
  String get itemCleaningStatus => 'クリーンアップ中...';

  @override
  String get itemCanceledStatus => 'ユーザーにより中断されました';

  @override
  String confirmSingleTitle(String title) {
    return '「$title」をクリーンアップしますか？';
  }

  @override
  String confirmBatchTitle(int count) {
    return '選択した $count 項目を一括クリーンアップしますか？';
  }

  @override
  String confirmBatchMessage(String action, String size) {
    return '以下のコマンド・$action処理を実行します（合計 約 $size 削減）:';
  }

  @override
  String get confirmActionTrash => 'ゴミ箱へ移動';

  @override
  String get confirmActionDelete => '削除する';

  @override
  String get confirmActionRunCleanup => 'クリーンアップを実行';

  @override
  String get confirmActionTrashNoun => 'ゴミ箱移動';

  @override
  String get confirmActionDeleteNoun => '削除';

  @override
  String get confirmBatchTrashButton => '選択項目をゴミ箱へ移動';

  @override
  String get confirmBatchDeleteButton => '一括クリーンアップを実行';

  @override
  String confirmRunningToolsWarning(String tools) {
    return '起動中の開発ツールを検出: $tools — ビルド中断やファイルロックの原因になる可能性があります。';
  }

  @override
  String get confirmTrashCliNote => '※ CLI コマンドによる削除はゴミ箱へ移動されず直接削除されます。';

  @override
  String fallbackRmComment(String command) {
    return '# コマンド失敗時のフォールバック: $command';
  }

  @override
  String get confirmActionVerbTrash => 'ゴミ箱へ移動します';

  @override
  String get confirmActionVerbDelete => '削除します';

  @override
  String confirmDetailSimulators(String size) {
    return 'すべての iOS シミュレータのデータが工場出荷状態にリセットされます（削減見込み: $size）:';
  }

  @override
  String confirmDetailVersioned(
    int keepCount,
    int count,
    String action,
    String size,
  ) {
    return '最新 $keepCount 件は自動で保護し、以下の古い $count 件を$action（削減見込み: $size）:';
  }

  @override
  String confirmDetailRuntimes(int keepCount, int count, String size) {
    return '各プラットフォームの最新 $keepCount 件およびバンドル分を保護し、以下の古いシミュレータランタイム $count 件を削除します（削減見込み: $size）:';
  }

  @override
  String confirmDetailSystemImages(int count, String action, String size) {
    return '既存 AVD で使用中のシステムイメージを保護し、未使用の $count 件を$action（削減見込み: $size）:';
  }

  @override
  String confirmDetailAvdCache(int count, String action, String size) {
    return 'AVD 本体・アプリデータは保護し、以下のスナップショット・キャッシュ $count 件のみを$action（削減見込み: $size）:';
  }

  @override
  String confirmDetailBuildDirs(int count, String action, String size) {
    return '以下の $count 個の build/ ディレクトリを$action（削減見込み: $size）:';
  }

  @override
  String confirmDetailDartToolBuild(int count, String action, String size) {
    return 'package_config.json は保護し、以下の $count 個の .dart_tool/build/ を$action（削減見込み: $size）:';
  }

  @override
  String confirmDetailAndroidGradleDirs(int count, String action, String size) {
    return '以下の $count 個の android/.gradle/ を$action（削減見込み: $size）:';
  }

  @override
  String confirmDetailPodsDirs(int count, String action, String size) {
    return '以下の $count 個の Pods/ ディレクトリを$action（次回 pod install で復元・削減見込み: $size）:';
  }

  @override
  String confirmDetailUnavailableSims(String action, String size) {
    return '不要なシミュレータと古い dyld 共有キャッシュを$action（削減見込み: $size）:';
  }

  @override
  String confirmDetailUnavailableSimsTrash(String size) {
    return '不要なシミュレータを直接削除し、古い dyld 共有キャッシュをゴミ箱へ移動します（削減見込み: $size）:';
  }

  @override
  String confirmDetailGeneric(String size) {
    return '削減見込み: $size\n削除しても次回のビルド・実行時に必要なファイルは自動再生成されます。';
  }

  @override
  String get settingsTitle => '設定';

  @override
  String get settingsMoveToTrashTitle => 'ゴミ箱へ移動 (~/.Trash)';

  @override
  String get settingsMoveToTrashSubtitle =>
      'ファイル・フォルダ削除時に完全削除せずゴミ箱へ移動します（CLI コマンドによる削除は対象外）';

  @override
  String get settingsKeepLatestTitle => '最新バージョンの保護件数';

  @override
  String get settingsKeepLatestSubtitle =>
      'DeviceSupport・Gradle・FVM・Archives などで保護する最新件数';

  @override
  String settingsKeepLatestItem(int count) {
    return '$count 件';
  }

  @override
  String get settingsProjectsRootTitle => 'Flutter プロジェクト親フォルダ';

  @override
  String get settingsProjectsRootSubtitle =>
      'Flutter プロジェクトが含まれる親フォルダを複数登録できます（初期状態では定番フォルダを自動検出）';

  @override
  String get settingsAddFolderButton => 'フォルダを追加';

  @override
  String get settingsAutoDetectFoldersButton => '自動検出';

  @override
  String get settingsProjectsRootEmpty =>
      '対象フォルダが未設定です。プロジェクト内キャッシュを検出するにはフォルダを追加してください。';

  @override
  String get settingsRemoveFolderTooltip => 'このフォルダを削除';

  @override
  String get settingsThemeTitle => '外観';

  @override
  String get settingsThemeSubtitle => 'ライト・ダーク、または macOS のシステム設定に従うか選択します';

  @override
  String get settingsThemeSystem => 'システム設定';

  @override
  String get settingsThemeLight => 'ライト';

  @override
  String get settingsThemeDark => 'ダーク';

  @override
  String get settingsLanguageTitle => '言語';

  @override
  String get settingsLanguageSubtitle => 'BuildFlush の表示言語を選択します';

  @override
  String get settingsLanguageSystem => 'システム設定';

  @override
  String get settingsLanguageJapanese => '日本語';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get changeButton => '変更';

  @override
  String get saveButton => '保存';

  @override
  String get catIosDeviceSupportTitle => 'iOS DeviceSupport（古い実機シンボルデータ）';

  @override
  String get catIosDeviceSupportSubtitle =>
      '接続した iOS 実機のシンボルキャッシュ（最新 1 バージョンは自動で保護）';

  @override
  String get catIosUnavailableSimsTitle => '不要な iOS シミュレータ・古い dyld キャッシュ削除';

  @override
  String get catIosUnavailableSimsSubtitle =>
      '使えない古いシミュレータの削除と古い dyld 共有キャッシュの掃除（最新 OS 分は自動保護）';

  @override
  String get catGradleWrapperDistsTitle => 'Gradle Wrapper（古い Gradle 本体バージョン）';

  @override
  String get catGradleWrapperDistsSubtitle =>
      '自動ダウンロードされた過去の Gradle 本体（最新 1 バージョンは自動で保護）';

  @override
  String get catGradleDaemonLogsTitle => 'Gradle Daemon ログ（古いバージョン）';

  @override
  String get catGradleDaemonLogsSubtitle =>
      '過去の Gradle デーモン実行ログ（最新 1 バージョンは自動で保護）';

  @override
  String get catAndroidStudioCacheTitle => 'Android Studio 古いキャッシュ・ログ';

  @override
  String get catAndroidStudioCacheSubtitle =>
      '過去の Android Studio バージョンのキャッシュとログ（最新 1 バージョンは自動で保護）';

  @override
  String get catXcodeDocCacheTitle => 'Xcode DocumentationCache';

  @override
  String get catXcodeDocCacheSubtitle =>
      'Xcode のオフラインドキュメントキャッシュ（最新 1 バージョンは自動で保護）';

  @override
  String get catXcodeLogsTitle => 'Xcode / CoreSimulator ログ';

  @override
  String get catXcodeLogsSubtitle => '実機デバッグのクラッシュログやシミュレータ診断ログ';

  @override
  String get catHomebrewCacheTitle => 'Homebrew キャッシュ';

  @override
  String get catHomebrewCacheSubtitle =>
      'brew install / upgrade でダウンロードされたボトル・アーカイブキャッシュ';

  @override
  String get catXcodeDerivedDataTitle => 'Xcode DerivedData';

  @override
  String get catXcodeDerivedDataSubtitle => 'Xcode のビルド中間生成物・インデックスキャッシュ';

  @override
  String get catXcodePreviewsTitle => 'Xcode Previews（SwiftUI プレビューキャッシュ）';

  @override
  String get catXcodePreviewsSubtitle => 'SwiftUI Previews 用の専用シミュレータ・キャッシュデータ';

  @override
  String get catAndroidBuildCacheTitle => 'Android ビルドキャッシュ';

  @override
  String get catAndroidBuildCacheSubtitle =>
      '~/.android 配下のビルドキャッシュ（keystore・AVD 本体は対象外）';

  @override
  String get catFlutterDartToolBuildTitle =>
      'Flutter プロジェクトの .dart_tool/build/';

  @override
  String get catFlutterDartToolBuildSubtitle =>
      '指定フォルダ配下の build_runner 生成キャッシュ（package_config.json は保護）';

  @override
  String get catFlutterAndroidGradleDirsTitle =>
      'Flutter プロジェクトの android/.gradle/';

  @override
  String get catFlutterAndroidGradleDirsSubtitle =>
      '指定フォルダ配下の各プロジェクト固有の Android Gradle キャッシュ';

  @override
  String get catCocoapodsTitle => 'CocoaPods キャッシュ';

  @override
  String get catCocoapodsSubtitle => 'Pod スペックおよびダウンロード済みライブラリのキャッシュ';

  @override
  String get catCocoapodsReposTitle => 'CocoaPods Spec リポジトリキャッシュ';

  @override
  String get catCocoapodsReposSubtitle =>
      '~/.cocoapods/repos 内のローカル Spec リポジトリキャッシュ';

  @override
  String get catSwiftPmTitle => 'Swift Package Manager (SPM) キャッシュ';

  @override
  String get catSwiftPmSubtitle => 'Swift パッケージのリポジトリ・ビルドキャッシュ';

  @override
  String get catGradleTitle => 'Android Gradle キャッシュ';

  @override
  String get catGradleSubtitle => 'Android ビルド時に蓄積された Gradle キャッシュデータ';

  @override
  String get catPubCacheTitle => 'Dart / Flutter パッケージキャッシュ';

  @override
  String get catPubCacheSubtitle => 'pub.dev から取得したパッケージのローカルキャッシュ';

  @override
  String get catNodePackageCacheTitle => 'npm / Yarn / pnpm キャッシュ';

  @override
  String get catNodePackageCacheSubtitle =>
      'Node.js パッケージマネージャ（npm・Yarn・pnpm）のキャッシュ一括削除';

  @override
  String get catFlutterBuildDirsTitle => 'Flutter プロジェクトの build/ ディレクトリ';

  @override
  String get catFlutterBuildDirsSubtitle =>
      '指定フォルダ配下の全 Flutter プロジェクトの build/ を一括検索・削除';

  @override
  String get catFlutterPodsDirsTitle => 'Flutter プロジェクトの ios/Pods・macos/Pods';

  @override
  String get catFlutterPodsDirsSubtitle =>
      '指定フォルダ配下の Pods/ を一括検索・削除（次回 pod install で復元）';

  @override
  String get catFvmVersionsTitle => 'FVM（古い Flutter SDK バージョン）';

  @override
  String get catFvmVersionsSubtitle =>
      '~/fvm/versions 内の過去 SDK バージョン（最新 1 件・default・チャンネル名は自動で保護）';

  @override
  String get catXcodeArchivesTitle => 'Xcode Archives（過去のビルドアーカイブ）';

  @override
  String get catXcodeArchivesSubtitle =>
      '過去の .xcarchive ファイル群（最新のアーカイブ 1 件は自動で保護）';

  @override
  String get catIosSimulatorRuntimesTitle => 'iOS シミュレータランタイム（古い OS イメージ）';

  @override
  String get catIosSimulatorRuntimesSubtitle =>
      '古いシミュレータ OS ランタイムを削除（各プラットフォーム最新 1 件・バンドル分は保護）';

  @override
  String get catIosSimulatorsTitle => 'iOS シミュレータのキャッシュ・データ';

  @override
  String get catIosSimulatorsSubtitle =>
      '全シミュレータを工場出荷状態にリセット (xcrun simctl erase all)';

  @override
  String get catAndroidSdkNdkTitle => 'Android SDK 古い NDK バージョン';

  @override
  String get catAndroidSdkNdkSubtitle =>
      '過去の NDK バージョンを削除（最新 1 件は保護・案件によっては再取得が発生）';

  @override
  String get catAndroidSdkSystemImagesTitle => 'Android SDK 未使用システムイメージ';

  @override
  String get catAndroidSdkSystemImagesSubtitle =>
      '既存 AVD から参照されていないシステムイメージのみを削除（使用中イメージは保護）';

  @override
  String get catAndroidAvdCacheTitle => 'Android エミュレータ (AVD) スナップショット・キャッシュ';

  @override
  String get catAndroidAvdCacheSubtitle =>
      'AVD 内の snapshots・cache.img のみ削除（エミュレータ本体・アプリデータは保護）';

  @override
  String get statusDirNotFound => 'ディレクトリが存在しません';

  @override
  String get statusClean => 'クリーンな状態です';

  @override
  String get statusSelectedFolderNotFound => '指定フォルダが存在しません';

  @override
  String get statusProjectsFolderNotSet => '対象フォルダが未設定です（設定から追加すると検出できます）';

  @override
  String statusUnavailableCount(int count) {
    return '利用不可なシミュレータ $count 台';
  }

  @override
  String statusOlderDyldCount(int count) {
    return '古い dyld キャッシュ $count 件（最新は保護）';
  }

  @override
  String statusDetectedJoined(String items) {
    return '$itemsを検出';
  }

  @override
  String get statusNoUnavailableSimulators => '不要なシミュレータ・古いキャッシュはありません（最新は保護）';

  @override
  String get statusRuntimesFetchFailed => 'ランタイム情報を取得できませんでした';

  @override
  String statusNoDeletableRuntimes(String protectedSuffix) {
    return '削除可能な古いランタイムはありません$protectedSuffix';
  }

  @override
  String statusProtectedParen(String labels) {
    return '（保護対象: $labels）';
  }

  @override
  String statusOldRuntimesDetected(String protectedPrefix, int count) {
    return '$protectedPrefix古いランタイム $count 件が削除対象';
  }

  @override
  String statusProtectedPrefix(String labels) {
    return '保護: $labels・';
  }

  @override
  String statusProjectSubdirsNotFound(String label) {
    return '対象の $label フォルダは見つかりませんでした';
  }

  @override
  String statusProjectSubdirsFound(int count, String label) {
    return '$count 個の $label を検出';
  }

  @override
  String statusLatestOnlyProtected(String names) {
    return '最新 ($names) のみ存在するため保護されています';
  }

  @override
  String statusLatestProtectedOlderFound(String names, int count) {
    return '最新 ($names) を保護・古い $count 件が削除対象';
  }

  @override
  String get statusAndroidStudioNotFound =>
      'Android Studio のキャッシュ・ログは見つかりませんでした';

  @override
  String get statusCategoryLog => 'ログ';

  @override
  String get statusCategoryCache => 'キャッシュ';

  @override
  String get statusAvdReadFailedProtected => 'AVD 設定の読み取りに失敗したため保護しました';

  @override
  String get statusSystemImagesNotFound => 'システムイメージは見つかりませんでした';

  @override
  String statusAllSystemImagesUsed(int count) {
    return 'すべてのシステムイメージ（$count 件）が AVD で使用中またはクリーンです';
  }

  @override
  String statusSystemImagesUnusedFound(int usedCount, int unusedCount) {
    return 'AVD 使用中 $usedCount 件を保護・未使用 $unusedCount 件が削除対象';
  }

  @override
  String get statusNoAvdsFound => 'AVD は見つかりませんでした';

  @override
  String statusAvdCachesFound(int avdCount, int targetCount) {
    return '$avdCount 台の AVD から $targetCount 件のスナップショット・キャッシュを検出';
  }

  @override
  String statusFvmProtectedOnly(String labels) {
    return '保護対象 ($labels) のみ存在します';
  }

  @override
  String statusFvmOlderFound(String labels, int count) {
    return '最新 ($labels) を保護・古い $count バージョンが削除対象';
  }

  @override
  String get actionVerbDeleted => '削除しました';

  @override
  String get actionVerbMovedToTrash => 'ゴミ箱へ移動しました';

  @override
  String get cleanTargetUnset => '対象パスが未設定です';

  @override
  String cleanCacheFilesDone(String verb) {
    return 'キャッシュファイルを$verb';
  }

  @override
  String cleanXcodePreviewsDone(String verb) {
    return 'Xcode Previews キャッシュを$verb';
  }

  @override
  String cleanVersionedDone(int count, String verb) {
    return '最新版を保護し、古い $count 件を$verb';
  }

  @override
  String cleanRuntimesPartialError(int deletedCount, String errors) {
    return '一部ランタイムの削除に失敗しました（成功 $deletedCount 件）: $errors';
  }

  @override
  String cleanRuntimesDone(int count) {
    return '古いシミュレータランタイム $count 件を削除しました';
  }

  @override
  String cleanSystemImagesDone(int count, String verb) {
    return '未使用のシステムイメージ $count 件を$verb（使用中は保護）';
  }

  @override
  String get cleanEmulatorRunningError =>
      'Android エミュレータが起動中です。エミュレータを終了してから再度実行してください。';

  @override
  String cleanAvdCacheDone(int count, String verb) {
    return 'AVD スナップショット・キャッシュ $count 件を$verb';
  }

  @override
  String cleanSimctlEraseFailed(String detail) {
    return 'xcrun simctl erase all に失敗しました: $detail';
  }

  @override
  String get cleanSimulatorsDone => '全シミュレータを初期状態にリセットしました';

  @override
  String cleanSimctlDeleteUnavailableFailed(String detail) {
    return 'xcrun simctl delete unavailable に失敗しました: $detail';
  }

  @override
  String cleanUnavailableSimsDone(String verb) {
    return '不要なシミュレータと古い dyld キャッシュを$verb（最新は保護）';
  }

  @override
  String cleanWithSimctlWarning(String base, String detail) {
    return '$base（simctl 警告: $detail）';
  }

  @override
  String cleanCocoapodsDone(String verb) {
    return 'CocoaPods キャッシュを$verb';
  }

  @override
  String cleanPubCacheDone(String verb) {
    return 'Dart / Flutter パッケージキャッシュを$verb';
  }

  @override
  String get cleanPubCacheDeleted => 'Dart / Flutter パッケージキャッシュを削除しました';

  @override
  String cleanProjectBuildDone(int count, String verb) {
    return '$count 個の build/ ディレクトリを$verb';
  }

  @override
  String cleanProjectDartToolBuildDone(int count, String verb) {
    return '$count 個の .dart_tool/build/ を$verb';
  }

  @override
  String cleanProjectGradleDone(int count, String verb) {
    return '$count 個の android/.gradle/ を$verb';
  }

  @override
  String cleanProjectPodsDone(int count, String verb) {
    return '$count 個の Pods/ ディレクトリを$verb';
  }

  @override
  String cleanHomebrewDone(String verb) {
    return 'Homebrew キャッシュを$verb';
  }

  @override
  String cleanXcodeLogsDone(String verb) {
    return 'Xcode / CoreSimulator ログを$verb';
  }

  @override
  String cleanAndroidBuildCacheDone(String verb) {
    return 'Android ビルドキャッシュを$verb';
  }

  @override
  String cleanNodeCacheDone(String verb) {
    return 'npm / Yarn / pnpm キャッシュを$verb';
  }

  @override
  String cleanPartialPathError(
    String action,
    int deleted,
    int failed,
    String sample,
    String suffix,
  ) {
    return '一部の$actionに失敗しました（成功 $deleted 件 / 失敗 $failed 件）: $sample$suffix';
  }

  @override
  String get cleanActionLabelTrash => 'ゴミ箱移動';

  @override
  String get cleanActionLabelDelete => '削除';

  @override
  String get cleanMoreSuffix => ' 他';

  @override
  String cleanAllSkippedError(String action, int count, String cmdNote) {
    return '使用中または権限不足のため$actionできませんでした（$count 件スキップ$cmdNote）';
  }

  @override
  String cleanCmdFailureNote(String detail) {
    return '・コマンド失敗: $detail';
  }

  @override
  String cleanSkippedNote(int count) {
    return '使用中などの理由で $count 件をスキップ';
  }

  @override
  String cleanCmdWarningNote(String detail) {
    return 'コマンド警告: $detail';
  }

  @override
  String cleanWithNotes(String base, String notes) {
    return '$base（$notes）';
  }

  @override
  String get listSeparator => '・';
}
