import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:path/path.dart' as p;

import '../models/cache_item.dart';

/// ホームディレクトリ配下のパスを `~/...` 形式へ短縮する
String shortenHomePath(String fullPath, {required String homePath}) {
  if (homePath.isNotEmpty && fullPath.startsWith(homePath)) {
    return '~${fullPath.substring(homePath.length)}';
  }
  return fullPath;
}

/// プロジェクト親フォルダ配下を走査するカテゴリかどうか
bool isProjectScopedCategory(CacheCategoryType type) {
  return type == CacheCategoryType.flutterBuildDirs ||
      type == CacheCategoryType.flutterDartToolBuild ||
      type == CacheCategoryType.flutterAndroidGradleDirs ||
      type == CacheCategoryType.flutterPodsDirs;
}

/// プロジェクト系カテゴリのパスヒント文字列を生成
String projectScopedHint(
  CacheCategoryType type,
  String rootPath, {
  required String homePath,
}) {
  final shortened = shortenHomePath(rootPath, homePath: homePath);
  switch (type) {
    case CacheCategoryType.flutterBuildDirs:
      return p.join(shortened, '**/build');
    case CacheCategoryType.flutterDartToolBuild:
      return p.join(shortened, '**/.dart_tool/build');
    case CacheCategoryType.flutterAndroidGradleDirs:
      return p.join(shortened, '**/android/.gradle');
    case CacheCategoryType.flutterPodsDirs:
      return p.join(shortened, '**/{ios,macos}/Pods');
    default:
      return shortened;
  }
}

/// CLI コマンド経由での直接削除を伴うカテゴリかどうか
bool usesCliDirectDelete(CacheCategoryType type) {
  return type == CacheCategoryType.iosSimulators ||
      type == CacheCategoryType.iosSimulatorRuntimes ||
      type == CacheCategoryType.iosUnavailableSimulators ||
      type == CacheCategoryType.xcodePreviews ||
      type == CacheCategoryType.homebrewCache ||
      type == CacheCategoryType.cocoapods ||
      type == CacheCategoryType.pubCache;
}

/// 指定カテゴリのクリーンアップ後に連動再スキャンが必要なカテゴリ集合
Set<CacheCategoryType> relatedCategoriesToRescan(CacheCategoryType type) {
  switch (type) {
    case CacheCategoryType.iosUnavailableSimulators:
      return const {CacheCategoryType.iosSimulators};
    case CacheCategoryType.iosSimulators:
      return const {CacheCategoryType.iosUnavailableSimulators};
    case CacheCategoryType.iosSimulatorRuntimes:
      return const {
        CacheCategoryType.iosUnavailableSimulators,
        CacheCategoryType.iosSimulators,
      };
    default:
      return const {};
  }
}

/// 初期のキャッシュ項目一覧を生成（推奨度順・全28項目）
List<CacheItem> createInitialCacheItems({
  required String homePath,
  required String androidSdkPath,
  required String projectsRoot,
}) {
  return [
    // 🟢 推奨・再生成なし
    CacheItem(
      type: CacheCategoryType.iosDeviceSupport,
      title: 'iOS DeviceSupport（古い実機シンボルデータ）',
      subtitle: '接続した iOS 実機のシンボルキャッシュ（最新 1 バージョンは自動で保護）',
      commandOrPathHint: '~/Library/Developer/Xcode/iOS DeviceSupport',
      targetPath:
          p.join(homePath, 'Library/Developer/Xcode/iOS DeviceSupport'),
      icon: CupertinoIcons.memories,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.iosUnavailableSimulators,
      title: '不要な iOS シミュレータ・古い dyld キャッシュ削除',
      subtitle:
          '使えない古いシミュレータの削除と古い dyld 共有キャッシュの掃除（最新 OS 分は自動保護）',
      commandOrPathHint:
          'xcrun simctl delete unavailable + ~/Library/Developer/CoreSimulator/Caches',
      targetPath: p.join(homePath, 'Library/Developer/CoreSimulator/Caches'),
      icon: CupertinoIcons.trash_slash_fill,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.gradleWrapperDists,
      title: 'Gradle Wrapper（古い Gradle 本体バージョン）',
      subtitle: '自動ダウンロードされた過去の Gradle 本体（最新 1 バージョンは自動で保護）',
      commandOrPathHint: '~/.gradle/wrapper/dists',
      targetPath: p.join(homePath, '.gradle/wrapper/dists'),
      icon: CupertinoIcons.tray_full_fill,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.gradleDaemonLogs,
      title: 'Gradle Daemon ログ（古いバージョン）',
      subtitle: '過去の Gradle デーモン実行ログ（最新 1 バージョンは自動で保護）',
      commandOrPathHint: '~/.gradle/daemon',
      targetPath: p.join(homePath, '.gradle/daemon'),
      icon: CupertinoIcons.doc_plaintext,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.androidStudioCache,
      title: 'Android Studio 古いキャッシュ・ログ',
      subtitle: '過去の Android Studio バージョンのキャッシュとログ（最新 1 バージョンは自動で保護）',
      commandOrPathHint:
          '~/Library/Caches/Google/AndroidStudio*, ~/Library/Logs/Google/AndroidStudio*',
      targetPath: p.join(homePath, 'Library/Caches/Google'),
      icon: CupertinoIcons.wrench_fill,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.xcodeDocumentationCache,
      title: 'Xcode DocumentationCache',
      subtitle: 'Xcode のオフラインドキュメントキャッシュ（最新 1 バージョンは自動で保護）',
      commandOrPathHint:
          '~/Library/Caches/com.apple.dt.XCode/DocumentationCache',
      targetPath: p.join(
        homePath,
        'Library/Caches/com.apple.dt.XCode/DocumentationCache',
      ),
      icon: CupertinoIcons.book_fill,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.xcodeLogs,
      title: 'Xcode / CoreSimulator ログ',
      subtitle: '実機デバッグのクラッシュログやシミュレータ診断ログ',
      commandOrPathHint:
          '~/Library/Developer/Xcode/iOS Device Logs, ~/Library/Logs/CoreSimulator',
      targetPath:
          p.join(homePath, 'Library/Developer/Xcode/iOS Device Logs'),
      icon: CupertinoIcons.doc_text_fill,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.homebrewCache,
      title: 'Homebrew キャッシュ',
      subtitle: 'brew install / upgrade でダウンロードされたボトル・アーカイブキャッシュ',
      commandOrPathHint: 'brew cleanup -s (~/Library/Caches/Homebrew)',
      targetPath: p.join(homePath, 'Library/Caches/Homebrew'),
      icon: CupertinoIcons.bag_fill,
      impactLevel: CleanupImpactLevel.recommended,
    ),

    // 🔵 次回ビルド時のみ再生成
    CacheItem(
      type: CacheCategoryType.xcodeDerivedData,
      title: 'Xcode DerivedData',
      subtitle: 'Xcode のビルド中間生成物・インデックスキャッシュ',
      commandOrPathHint: '~/Library/Developer/Xcode/DerivedData/*',
      targetPath: p.join(homePath, 'Library/Developer/Xcode/DerivedData'),
      icon: CupertinoIcons.hammer_fill,
      impactLevel: CleanupImpactLevel.rebuildNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.xcodePreviews,
      title: 'Xcode Previews（SwiftUI プレビューキャッシュ）',
      subtitle: 'SwiftUI Previews 用の専用シミュレータ・キャッシュデータ',
      commandOrPathHint:
          'xcrun simctl --set previews delete all + ~/Library/Developer/Xcode/UserData/Previews',
      targetPath: p.join(
        homePath,
        'Library/Developer/Xcode/UserData/Previews/Simulator Devices',
      ),
      icon: CupertinoIcons.wand_stars,
      impactLevel: CleanupImpactLevel.rebuildNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.androidBuildCache,
      title: 'Android ビルドキャッシュ',
      subtitle: '~/.android 配下のビルドキャッシュ（keystore・AVD 本体は対象外）',
      commandOrPathHint: '~/.android/cache, ~/.android/build-cache',
      targetPath: p.join(homePath, '.android/cache'),
      icon: CupertinoIcons.bolt_fill,
      impactLevel: CleanupImpactLevel.rebuildNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.flutterDartToolBuild,
      title: 'Flutter プロジェクトの .dart_tool/build/',
      subtitle: '指定フォルダ配下の build_runner 生成キャッシュ（package_config.json は保護）',
      commandOrPathHint: p.join(
        shortenHomePath(projectsRoot, homePath: homePath),
        '**/.dart_tool/build',
      ),
      targetPath: projectsRoot,
      icon: CupertinoIcons.wrench,
      impactLevel: CleanupImpactLevel.rebuildNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.flutterAndroidGradleDirs,
      title: 'Flutter プロジェクトの android/.gradle/',
      subtitle: '指定フォルダ配下の各プロジェクト固有の Android Gradle キャッシュ',
      commandOrPathHint: p.join(
        shortenHomePath(projectsRoot, homePath: homePath),
        '**/android/.gradle',
      ),
      targetPath: projectsRoot,
      icon: CupertinoIcons.gear_alt,
      impactLevel: CleanupImpactLevel.rebuildNeeded,
    ),

    // 🟠 パッケージ再取得が発生
    CacheItem(
      type: CacheCategoryType.cocoapods,
      title: 'CocoaPods キャッシュ',
      subtitle: 'Pod スペックおよびダウンロード済みライブラリのキャッシュ',
      commandOrPathHint: 'pod cache clean --all / ~/Library/Caches/CocoaPods',
      targetPath: p.join(homePath, 'Library/Caches/CocoaPods'),
      icon: CupertinoIcons.cube_box_fill,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.cocoapodsRepos,
      title: 'CocoaPods Spec リポジトリキャッシュ',
      subtitle: '~/.cocoapods/repos 内のローカル Spec リポジトリキャッシュ',
      commandOrPathHint: '~/.cocoapods/repos/*',
      targetPath: p.join(homePath, '.cocoapods/repos'),
      icon: CupertinoIcons.archivebox,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.swiftPackageManager,
      title: 'Swift Package Manager (SPM) キャッシュ',
      subtitle: 'Swift パッケージのリポジトリ・ビルドキャッシュ',
      commandOrPathHint: '~/Library/Caches/org.swift.swiftpm',
      targetPath: p.join(homePath, 'Library/Caches/org.swift.swiftpm'),
      icon: CupertinoIcons.flame_fill,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.gradle,
      title: 'Android Gradle キャッシュ',
      subtitle: 'Android ビルド時に蓄積された Gradle キャッシュデータ',
      commandOrPathHint: '~/.gradle/caches',
      targetPath: p.join(homePath, '.gradle/caches'),
      icon: CupertinoIcons.gear_alt_fill,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.pubCache,
      title: 'Dart / Flutter パッケージキャッシュ',
      subtitle: 'pub.dev から取得したパッケージのローカルキャッシュ',
      commandOrPathHint: 'dart pub cache clean -f (~/.pub-cache)',
      targetPath: p.join(homePath, '.pub-cache'),
      icon: CupertinoIcons.layers_alt_fill,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.nodePackageCache,
      title: 'npm / Yarn / pnpm キャッシュ',
      subtitle: 'Node.js パッケージマネージャ（npm・Yarn・pnpm）のキャッシュ一括削除',
      commandOrPathHint:
          '~/.npm/_cacache, ~/Library/Caches/Yarn, ~/Library/pnpm/store',
      targetPath: p.join(homePath, '.npm/_cacache'),
      icon: CupertinoIcons.cube_fill,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    ),

    // 🔴 要確認（対象パス・履歴・データ初期化の確認が必要）
    CacheItem(
      type: CacheCategoryType.flutterBuildDirs,
      title: 'Flutter プロジェクトの build/ ディレクトリ',
      subtitle: '指定フォルダ配下の全 Flutter プロジェクトの build/ を一括検索・削除',
      commandOrPathHint: p.join(
        shortenHomePath(projectsRoot, homePath: homePath),
        '**/build',
      ),
      targetPath: projectsRoot,
      icon: CupertinoIcons.folder_fill_badge_minus,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.flutterPodsDirs,
      title: 'Flutter プロジェクトの ios/Pods・macos/Pods',
      subtitle: '指定フォルダ配下の Pods/ を一括検索・削除（次回 pod install で復元）',
      commandOrPathHint: p.join(
        shortenHomePath(projectsRoot, homePath: homePath),
        '**/{ios,macos}/Pods',
      ),
      targetPath: projectsRoot,
      icon: CupertinoIcons.cube_box,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.fvmVersions,
      title: 'FVM（古い Flutter SDK バージョン）',
      subtitle: '~/fvm/versions 内の過去 SDK バージョン（最新 1 件・default・チャンネル名は自動で保護）',
      commandOrPathHint: '~/fvm/versions/*',
      targetPath: p.join(homePath, 'fvm/versions'),
      icon: CupertinoIcons.square_stack_3d_down_right_fill,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.xcodeArchives,
      title: 'Xcode Archives（過去のビルドアーカイブ）',
      subtitle: '過去の .xcarchive ファイル群（最新のアーカイブ 1 件は自動で保護）',
      commandOrPathHint: '~/Library/Developer/Xcode/Archives/*',
      targetPath: p.join(homePath, 'Library/Developer/Xcode/Archives'),
      icon: CupertinoIcons.archivebox_fill,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.iosSimulatorRuntimes,
      title: 'iOS シミュレータランタイム（古い OS イメージ）',
      subtitle: '古いシミュレータ OS ランタイムを削除（各プラットフォーム最新 1 件・バンドル分は保護）',
      commandOrPathHint: 'xcrun simctl runtime list / delete',
      targetPath: null,
      icon: CupertinoIcons.tray_2_fill,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.iosSimulators,
      title: 'iOS シミュレータのキャッシュ・データ',
      subtitle: '全シミュレータを工場出荷状態にリセット (xcrun simctl erase all)',
      commandOrPathHint:
          'xcrun simctl erase all (~/Library/Developer/CoreSimulator/Devices)',
      targetPath:
          p.join(homePath, 'Library/Developer/CoreSimulator/Devices'),
      icon: CupertinoIcons.device_phone_portrait,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.androidSdkNdk,
      title: 'Android SDK 古い NDK バージョン',
      subtitle: '過去の NDK バージョンを削除（最新 1 件は保護・案件によっては再取得が発生）',
      commandOrPathHint: p.join(
        shortenHomePath(androidSdkPath, homePath: homePath),
        'ndk/*',
      ),
      targetPath: p.join(androidSdkPath, 'ndk'),
      icon: CupertinoIcons.hammer,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.androidSdkSystemImages,
      title: 'Android SDK 未使用システムイメージ',
      subtitle: '既存 AVD から参照されていないシステムイメージのみを削除（使用中イメージは保護）',
      commandOrPathHint: p.join(
        shortenHomePath(androidSdkPath, homePath: homePath),
        'system-images/*',
      ),
      targetPath: p.join(androidSdkPath, 'system-images'),
      icon: CupertinoIcons.square_stack_3d_up_fill,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.androidAvdCache,
      title: 'Android エミュレータ (AVD) スナップショット・キャッシュ',
      subtitle: 'AVD 内の snapshots・cache.img のみ削除（エミュレータ本体・アプリデータは保護）',
      commandOrPathHint: '~/.android/avd/*.avd/{snapshots, cache.img*}',
      targetPath: p.join(homePath, '.android/avd'),
      icon: CupertinoIcons.device_phone_portrait,
      impactLevel: CleanupImpactLevel.caution,
    ),
  ];
}

String _toDeleteOrTrashCommand(
  String path, {
  required String homePath,
  required bool moveToTrash,
  bool contentsOnly = false,
}) {
  final shortened = shortenHomePath(path, homePath: homePath);
  final target = contentsOnly ? '$shortened/*' : shortened;
  final quoted = target.contains(' ') ? '"$target"' : target;
  if (moveToTrash) {
    return 'mv $quoted ~/.Trash/';
  }
  return 'rm -rf $quoted';
}

/// 指定された項目で実際に実行される CLI コマンド一覧を生成
List<String> buildCleanupCommandsForItem(
  CacheItem item, {
  required String homePath,
  required bool moveToTrash,
}) {
  String toCmd(String path, {bool contentsOnly = false}) =>
      _toDeleteOrTrashCommand(
        path,
        homePath: homePath,
        moveToTrash: moveToTrash,
        contentsOnly: contentsOnly,
      );

  final activePaths = item.activeDiscoveredPaths;
  switch (item.type) {
    case CacheCategoryType.iosSimulators:
      return const [
        'xcrun simctl shutdown all',
        'xcrun simctl erase all',
      ];

    case CacheCategoryType.iosDeviceSupport:
    case CacheCategoryType.gradleWrapperDists:
    case CacheCategoryType.gradleDaemonLogs:
    case CacheCategoryType.androidStudioCache:
    case CacheCategoryType.xcodeDocumentationCache:
    case CacheCategoryType.fvmVersions:
    case CacheCategoryType.xcodeArchives:
    case CacheCategoryType.androidSdkNdk:
    case CacheCategoryType.androidSdkSystemImages:
    case CacheCategoryType.androidAvdCache:
    case CacheCategoryType.flutterBuildDirs:
    case CacheCategoryType.flutterDartToolBuild:
    case CacheCategoryType.flutterAndroidGradleDirs:
    case CacheCategoryType.flutterPodsDirs:
      return activePaths.map(toCmd).toList();

    case CacheCategoryType.iosSimulatorRuntimes:
      return [
        'xcrun simctl shutdown all',
        for (final id in activePaths) ...[
          if (item.discoveredPathLabels[id] != null)
            '# ${item.discoveredPathLabels[id]}',
          'xcrun simctl runtime delete $id',
        ],
      ];

    case CacheCategoryType.iosUnavailableSimulators:
      return [
        'xcrun simctl delete unavailable',
        ...activePaths.map(toCmd),
      ];

    case CacheCategoryType.xcodePreviews:
      return [
        'xcrun simctl --set previews delete all',
        if (item.targetPath != null) toCmd(item.targetPath!, contentsOnly: true),
      ];

    case CacheCategoryType.homebrewCache:
      return [
        'brew cleanup -s',
        if (item.targetPath != null) toCmd(item.targetPath!, contentsOnly: true),
      ];

    case CacheCategoryType.cocoapods:
      return [
        'pod cache clean --all',
        if (item.targetPath != null) toCmd(item.targetPath!, contentsOnly: true),
      ];

    case CacheCategoryType.pubCache:
      return [
        'dart pub cache clean -f',
        if (item.targetPath != null)
          '# コマンド失敗時のフォールバック: ${toCmd(item.targetPath!, contentsOnly: true)}',
      ];

    case CacheCategoryType.nodePackageCache:
    case CacheCategoryType.xcodeLogs:
    case CacheCategoryType.androidBuildCache:
    case CacheCategoryType.xcodeDerivedData:
    case CacheCategoryType.cocoapodsRepos:
    case CacheCategoryType.swiftPackageManager:
    case CacheCategoryType.gradle:
      if (activePaths.isNotEmpty) {
        return activePaths.map((p) => toCmd(p, contentsOnly: true)).toList();
      }
      return [
        if (item.targetPath != null)
          toCmd(item.targetPath!, contentsOnly: true)
        else
          item.commandOrPathHint,
      ];
  }
}

/// 個別クリーンアップ確認ダイアログの説明文を生成
String buildSingleCleanConfirmMessage(
  CacheItem item, {
  required int keepLatestCount,
  required bool moveToTrash,
}) {
  final actionText = moveToTrash ? 'ゴミ箱へ移動します' : '削除します';
  final effectiveSize = item.effectiveSizeBytes;
  final activeCount = item.activeDiscoveredPaths.length;

  if (item.type == CacheCategoryType.iosSimulators) {
    return 'すべての iOS シミュレータのデータが工場出荷状態にリセットされます（削減見込み: ${formatBytes(effectiveSize)}）:';
  }
  if (item.type == CacheCategoryType.iosDeviceSupport ||
      item.type == CacheCategoryType.gradleWrapperDists ||
      item.type == CacheCategoryType.gradleDaemonLogs ||
      item.type == CacheCategoryType.androidStudioCache ||
      item.type == CacheCategoryType.xcodeDocumentationCache ||
      item.type == CacheCategoryType.fvmVersions ||
      item.type == CacheCategoryType.xcodeArchives ||
      item.type == CacheCategoryType.androidSdkNdk) {
    return '最新 $keepLatestCount 件は自動で保護し、以下の古い $activeCount 件を$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
  }
  if (item.type == CacheCategoryType.iosSimulatorRuntimes) {
    return '各プラットフォームの最新 $keepLatestCount 件およびバンドル分を保護し、以下の古いシミュレータランタイム $activeCount 件を削除します（削減見込み: ${formatBytes(effectiveSize)}）:';
  }
  if (item.type == CacheCategoryType.androidSdkSystemImages) {
    return '既存 AVD で使用中のシステムイメージを保護し、未使用の $activeCount 件を$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
  }
  if (item.type == CacheCategoryType.androidAvdCache) {
    return 'AVD 本体・アプリデータは保護し、以下のスナップショット・キャッシュ $activeCount 件のみを$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
  }
  if (item.type == CacheCategoryType.flutterBuildDirs) {
    return '以下の $activeCount 個の build/ ディレクトリを$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
  }
  if (item.type == CacheCategoryType.flutterDartToolBuild) {
    return 'package_config.json は保護し、以下の $activeCount 個の .dart_tool/build/ を$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
  }
  if (item.type == CacheCategoryType.flutterAndroidGradleDirs) {
    return '以下の $activeCount 個の android/.gradle/ を$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
  }
  if (item.type == CacheCategoryType.flutterPodsDirs) {
    return '以下の $activeCount 個の Pods/ ディレクトリを$actionText（次回 pod install で復元・削減見込み: ${formatBytes(effectiveSize)}）:';
  }
  if (item.type == CacheCategoryType.iosUnavailableSimulators) {
    return '不要なシミュレータと古い dyld 共有キャッシュを$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
  }
  return '削減見込み: ${formatBytes(effectiveSize)}\n削除しても次回のビルド・実行時に必要なファイルは自動再生成されます。';
}
