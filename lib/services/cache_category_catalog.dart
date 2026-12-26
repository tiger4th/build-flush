import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';
import '../l10n/l10n_helper.dart';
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
  List<String> rootPaths, {
  required String homePath,
  AppLocalizations? l10n,
}) {
  final t = l10n ?? defaultFallbackL10n();
  if (rootPaths.isEmpty) {
    return t.projectsFolderNotSetHint;
  }

  final shortenedFirst = shortenHomePath(rootPaths.first, homePath: homePath);
  final String firstPattern;
  switch (type) {
    case CacheCategoryType.flutterBuildDirs:
      firstPattern = p.join(shortenedFirst, '**/build');
    case CacheCategoryType.flutterDartToolBuild:
      firstPattern = p.join(shortenedFirst, '**/.dart_tool/build');
    case CacheCategoryType.flutterAndroidGradleDirs:
      firstPattern = p.join(shortenedFirst, '**/android/.gradle');
    case CacheCategoryType.flutterPodsDirs:
      firstPattern = p.join(shortenedFirst, '**/{ios,macos}/Pods');
    default:
      firstPattern = shortenedFirst;
  }

  if (rootPaths.length == 1) {
    return firstPattern;
  }
  return t.projectsFolderMultipleHint(firstPattern, rootPaths.length - 1);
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
  required List<String> projectsRoots,
  AppLocalizations? l10n,
}) {
  final t = l10n ?? defaultFallbackL10n();
  final normalizedProjectRoots = List<String>.unmodifiable(projectsRoots);
  final primaryProjectRoot =
      normalizedProjectRoots.isNotEmpty ? normalizedProjectRoots.first : null;
  return [
    // 🟢 推奨・再生成なし
    CacheItem(
      type: CacheCategoryType.iosDeviceSupport,
      title: t.catIosDeviceSupportTitle,
      subtitle: t.catIosDeviceSupportSubtitle,
      commandOrPathHint: '~/Library/Developer/Xcode/iOS DeviceSupport',
      targetPath:
          p.join(homePath, 'Library/Developer/Xcode/iOS DeviceSupport'),
      icon: CacheCategoryType.iosDeviceSupport.ecosystem.icon,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.iosUnavailableSimulators,
      title: t.catIosUnavailableSimsTitle,
      subtitle: t.catIosUnavailableSimsSubtitle,
      commandOrPathHint:
          'xcrun simctl delete unavailable + ~/Library/Developer/CoreSimulator/Caches',
      targetPath: p.join(homePath, 'Library/Developer/CoreSimulator/Caches'),
      icon: CacheCategoryType.iosUnavailableSimulators.ecosystem.icon,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.gradleWrapperDists,
      title: t.catGradleWrapperDistsTitle,
      subtitle: t.catGradleWrapperDistsSubtitle,
      commandOrPathHint: '~/.gradle/wrapper/dists',
      targetPath: p.join(homePath, '.gradle/wrapper/dists'),
      icon: CacheCategoryType.gradleWrapperDists.ecosystem.icon,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.gradleDaemonLogs,
      title: t.catGradleDaemonLogsTitle,
      subtitle: t.catGradleDaemonLogsSubtitle,
      commandOrPathHint: '~/.gradle/daemon',
      targetPath: p.join(homePath, '.gradle/daemon'),
      icon: CacheCategoryType.gradleDaemonLogs.ecosystem.icon,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.androidStudioCache,
      title: t.catAndroidStudioCacheTitle,
      subtitle: t.catAndroidStudioCacheSubtitle,
      commandOrPathHint:
          '~/Library/Caches/Google/AndroidStudio*, ~/Library/Logs/Google/AndroidStudio*',
      targetPath: p.join(homePath, 'Library/Caches/Google'),
      icon: CacheCategoryType.androidStudioCache.ecosystem.icon,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.xcodeDocumentationCache,
      title: t.catXcodeDocCacheTitle,
      subtitle: t.catXcodeDocCacheSubtitle,
      commandOrPathHint:
          '~/Library/Caches/com.apple.dt.XCode/DocumentationCache',
      targetPath: p.join(
        homePath,
        'Library/Caches/com.apple.dt.XCode/DocumentationCache',
      ),
      icon: CacheCategoryType.xcodeDocumentationCache.ecosystem.icon,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.xcodeLogs,
      title: t.catXcodeLogsTitle,
      subtitle: t.catXcodeLogsSubtitle,
      commandOrPathHint:
          '~/Library/Developer/Xcode/iOS Device Logs, ~/Library/Logs/CoreSimulator',
      targetPath:
          p.join(homePath, 'Library/Developer/Xcode/iOS Device Logs'),
      icon: CacheCategoryType.xcodeLogs.ecosystem.icon,
      impactLevel: CleanupImpactLevel.recommended,
    ),
    CacheItem(
      type: CacheCategoryType.homebrewCache,
      title: t.catHomebrewCacheTitle,
      subtitle: t.catHomebrewCacheSubtitle,
      commandOrPathHint: 'brew cleanup -s (~/Library/Caches/Homebrew)',
      targetPath: p.join(homePath, 'Library/Caches/Homebrew'),
      icon: CacheCategoryType.homebrewCache.ecosystem.icon,
      impactLevel: CleanupImpactLevel.recommended,
    ),

    // 🔵 次回ビルド時のみ再生成
    CacheItem(
      type: CacheCategoryType.xcodeDerivedData,
      title: t.catXcodeDerivedDataTitle,
      subtitle: t.catXcodeDerivedDataSubtitle,
      commandOrPathHint: '~/Library/Developer/Xcode/DerivedData/*',
      targetPath: p.join(homePath, 'Library/Developer/Xcode/DerivedData'),
      icon: CacheCategoryType.xcodeDerivedData.ecosystem.icon,
      impactLevel: CleanupImpactLevel.rebuildNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.xcodePreviews,
      title: t.catXcodePreviewsTitle,
      subtitle: t.catXcodePreviewsSubtitle,
      commandOrPathHint:
          'xcrun simctl --set previews delete all + ~/Library/Developer/Xcode/UserData/Previews',
      targetPath: p.join(
        homePath,
        'Library/Developer/Xcode/UserData/Previews/Simulator Devices',
      ),
      icon: CacheCategoryType.xcodePreviews.ecosystem.icon,
      impactLevel: CleanupImpactLevel.rebuildNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.androidBuildCache,
      title: t.catAndroidBuildCacheTitle,
      subtitle: t.catAndroidBuildCacheSubtitle,
      commandOrPathHint: '~/.android/cache, ~/.android/build-cache',
      targetPath: p.join(homePath, '.android/cache'),
      icon: CacheCategoryType.androidBuildCache.ecosystem.icon,
      impactLevel: CleanupImpactLevel.rebuildNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.flutterDartToolBuild,
      title: t.catFlutterDartToolBuildTitle,
      subtitle: t.catFlutterDartToolBuildSubtitle,
      commandOrPathHint: projectScopedHint(
        CacheCategoryType.flutterDartToolBuild,
        normalizedProjectRoots,
        homePath: homePath,
        l10n: t,
      ),
      targetPath: primaryProjectRoot,
      targetPaths: normalizedProjectRoots,
      icon: CacheCategoryType.flutterDartToolBuild.ecosystem.icon,
      impactLevel: CleanupImpactLevel.rebuildNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.flutterAndroidGradleDirs,
      title: t.catFlutterAndroidGradleDirsTitle,
      subtitle: t.catFlutterAndroidGradleDirsSubtitle,
      commandOrPathHint: projectScopedHint(
        CacheCategoryType.flutterAndroidGradleDirs,
        normalizedProjectRoots,
        homePath: homePath,
        l10n: t,
      ),
      targetPath: primaryProjectRoot,
      targetPaths: normalizedProjectRoots,
      icon: CacheCategoryType.flutterAndroidGradleDirs.ecosystem.icon,
      impactLevel: CleanupImpactLevel.rebuildNeeded,
    ),

    // 🟠 パッケージ再取得が発生
    CacheItem(
      type: CacheCategoryType.cocoapods,
      title: t.catCocoapodsTitle,
      subtitle: t.catCocoapodsSubtitle,
      commandOrPathHint: 'pod cache clean --all / ~/Library/Caches/CocoaPods',
      targetPath: p.join(homePath, 'Library/Caches/CocoaPods'),
      icon: CacheCategoryType.cocoapods.ecosystem.icon,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.cocoapodsRepos,
      title: t.catCocoapodsReposTitle,
      subtitle: t.catCocoapodsReposSubtitle,
      commandOrPathHint: '~/.cocoapods/repos/*',
      targetPath: p.join(homePath, '.cocoapods/repos'),
      icon: CacheCategoryType.cocoapodsRepos.ecosystem.icon,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.swiftPackageManager,
      title: t.catSwiftPmTitle,
      subtitle: t.catSwiftPmSubtitle,
      commandOrPathHint: '~/Library/Caches/org.swift.swiftpm',
      targetPath: p.join(homePath, 'Library/Caches/org.swift.swiftpm'),
      icon: CacheCategoryType.swiftPackageManager.ecosystem.icon,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.gradle,
      title: t.catGradleTitle,
      subtitle: t.catGradleSubtitle,
      commandOrPathHint: '~/.gradle/caches',
      targetPath: p.join(homePath, '.gradle/caches'),
      icon: CacheCategoryType.gradle.ecosystem.icon,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.pubCache,
      title: t.catPubCacheTitle,
      subtitle: t.catPubCacheSubtitle,
      commandOrPathHint: 'dart pub cache clean -f (~/.pub-cache)',
      targetPath: p.join(homePath, '.pub-cache'),
      icon: CacheCategoryType.pubCache.ecosystem.icon,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    ),
    CacheItem(
      type: CacheCategoryType.nodePackageCache,
      title: t.catNodePackageCacheTitle,
      subtitle: t.catNodePackageCacheSubtitle,
      commandOrPathHint:
          '~/.npm/_cacache, ~/Library/Caches/Yarn, ~/Library/pnpm/store',
      targetPath: p.join(homePath, '.npm/_cacache'),
      icon: CacheCategoryType.nodePackageCache.ecosystem.icon,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    ),

    // 🔴 要確認（対象パス・履歴・データ初期化の確認が必要）
    CacheItem(
      type: CacheCategoryType.flutterBuildDirs,
      title: t.catFlutterBuildDirsTitle,
      subtitle: t.catFlutterBuildDirsSubtitle,
      commandOrPathHint: projectScopedHint(
        CacheCategoryType.flutterBuildDirs,
        normalizedProjectRoots,
        homePath: homePath,
        l10n: t,
      ),
      targetPath: primaryProjectRoot,
      targetPaths: normalizedProjectRoots,
      icon: CacheCategoryType.flutterBuildDirs.ecosystem.icon,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.flutterPodsDirs,
      title: t.catFlutterPodsDirsTitle,
      subtitle: t.catFlutterPodsDirsSubtitle,
      commandOrPathHint: projectScopedHint(
        CacheCategoryType.flutterPodsDirs,
        normalizedProjectRoots,
        homePath: homePath,
        l10n: t,
      ),
      targetPath: primaryProjectRoot,
      targetPaths: normalizedProjectRoots,
      icon: CacheCategoryType.flutterPodsDirs.ecosystem.icon,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.fvmVersions,
      title: t.catFvmVersionsTitle,
      subtitle: t.catFvmVersionsSubtitle,
      commandOrPathHint: '~/fvm/versions/*',
      targetPath: p.join(homePath, 'fvm/versions'),
      icon: CacheCategoryType.fvmVersions.ecosystem.icon,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.xcodeArchives,
      title: t.catXcodeArchivesTitle,
      subtitle: t.catXcodeArchivesSubtitle,
      commandOrPathHint: '~/Library/Developer/Xcode/Archives/*',
      targetPath: p.join(homePath, 'Library/Developer/Xcode/Archives'),
      icon: CacheCategoryType.xcodeArchives.ecosystem.icon,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.iosSimulatorRuntimes,
      title: t.catIosSimulatorRuntimesTitle,
      subtitle: t.catIosSimulatorRuntimesSubtitle,
      commandOrPathHint: 'xcrun simctl runtime list / delete',
      targetPath: null,
      icon: CacheCategoryType.iosSimulatorRuntimes.ecosystem.icon,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.iosSimulators,
      title: t.catIosSimulatorsTitle,
      subtitle: t.catIosSimulatorsSubtitle,
      commandOrPathHint:
          'xcrun simctl erase all (~/Library/Developer/CoreSimulator/Devices)',
      targetPath:
          p.join(homePath, 'Library/Developer/CoreSimulator/Devices'),
      icon: CacheCategoryType.iosSimulators.ecosystem.icon,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.androidSdkNdk,
      title: t.catAndroidSdkNdkTitle,
      subtitle: t.catAndroidSdkNdkSubtitle,
      commandOrPathHint: p.join(
        shortenHomePath(androidSdkPath, homePath: homePath),
        'ndk/*',
      ),
      targetPath: p.join(androidSdkPath, 'ndk'),
      icon: CacheCategoryType.androidSdkNdk.ecosystem.icon,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.androidSdkSystemImages,
      title: t.catAndroidSdkSystemImagesTitle,
      subtitle: t.catAndroidSdkSystemImagesSubtitle,
      commandOrPathHint: p.join(
        shortenHomePath(androidSdkPath, homePath: homePath),
        'system-images/*',
      ),
      targetPath: p.join(androidSdkPath, 'system-images'),
      icon: CacheCategoryType.androidSdkSystemImages.ecosystem.icon,
      impactLevel: CleanupImpactLevel.caution,
    ),
    CacheItem(
      type: CacheCategoryType.androidAvdCache,
      title: t.catAndroidAvdCacheTitle,
      subtitle: t.catAndroidAvdCacheSubtitle,
      commandOrPathHint: '~/.android/avd/*.avd/{snapshots, cache.img*}',
      targetPath: p.join(homePath, '.android/avd'),
      icon: CacheCategoryType.androidAvdCache.ecosystem.icon,
      impactLevel: CleanupImpactLevel.caution,
    ),
  ];
}

/// 既存項目の状態（サイズ・選択・除外パス等）を保ったまま `title` / `subtitle`（およびプロジェクト系のヒント）をロケール更新する
List<CacheItem> relocalizeCacheItems(
  List<CacheItem> items, {
  required String homePath,
  required String androidSdkPath,
  required List<String> projectsRoots,
  required AppLocalizations l10n,
}) {
  final localizedByType = <CacheCategoryType, CacheItem>{
    for (final template in createInitialCacheItems(
      homePath: homePath,
      androidSdkPath: androidSdkPath,
      projectsRoots: projectsRoots,
      l10n: l10n,
    ))
      template.type: template,
  };

  return items.map((item) {
    final localized = localizedByType[item.type];
    if (localized == null) return item;
    return item.copyWith(
      title: localized.title,
      subtitle: localized.subtitle,
      commandOrPathHint: isProjectScopedCategory(item.type)
          ? localized.commandOrPathHint
          : null,
    );
  }).toList();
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
  AppLocalizations? l10n,
}) {
  final t = l10n ?? defaultFallbackL10n();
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
          t.fallbackRmComment(toCmd(item.targetPath!, contentsOnly: true)),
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
  AppLocalizations? l10n,
}) {
  final t = l10n ?? defaultFallbackL10n();
  final actionText =
      moveToTrash ? t.confirmActionVerbTrash : t.confirmActionVerbDelete;
  final effectiveSize = formatBytes(item.effectiveSizeBytes);
  final activeCount = item.activeDiscoveredPaths.length;

  if (item.type == CacheCategoryType.iosSimulators) {
    return t.confirmDetailSimulators(effectiveSize);
  }
  if (item.type == CacheCategoryType.iosDeviceSupport ||
      item.type == CacheCategoryType.gradleWrapperDists ||
      item.type == CacheCategoryType.gradleDaemonLogs ||
      item.type == CacheCategoryType.androidStudioCache ||
      item.type == CacheCategoryType.xcodeDocumentationCache ||
      item.type == CacheCategoryType.fvmVersions ||
      item.type == CacheCategoryType.xcodeArchives ||
      item.type == CacheCategoryType.androidSdkNdk) {
    return t.confirmDetailVersioned(
      keepLatestCount,
      activeCount,
      actionText,
      effectiveSize,
    );
  }
  if (item.type == CacheCategoryType.iosSimulatorRuntimes) {
    return t.confirmDetailRuntimes(keepLatestCount, activeCount, effectiveSize);
  }
  if (item.type == CacheCategoryType.androidSdkSystemImages) {
    return t.confirmDetailSystemImages(activeCount, actionText, effectiveSize);
  }
  if (item.type == CacheCategoryType.androidAvdCache) {
    return t.confirmDetailAvdCache(activeCount, actionText, effectiveSize);
  }
  if (item.type == CacheCategoryType.flutterBuildDirs) {
    return t.confirmDetailBuildDirs(activeCount, actionText, effectiveSize);
  }
  if (item.type == CacheCategoryType.flutterDartToolBuild) {
    return t.confirmDetailDartToolBuild(activeCount, actionText, effectiveSize);
  }
  if (item.type == CacheCategoryType.flutterAndroidGradleDirs) {
    return t.confirmDetailAndroidGradleDirs(
      activeCount,
      actionText,
      effectiveSize,
    );
  }
  if (item.type == CacheCategoryType.flutterPodsDirs) {
    return t.confirmDetailPodsDirs(activeCount, actionText, effectiveSize);
  }
  if (item.type == CacheCategoryType.iosUnavailableSimulators) {
    if (moveToTrash) {
      return t.confirmDetailUnavailableSimsTrash(effectiveSize);
    }
    return t.confirmDetailUnavailableSims(actionText, effectiveSize);
  }
  return t.confirmDetailGeneric(effectiveSize);
}
