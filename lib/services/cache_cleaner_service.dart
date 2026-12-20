import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:path/path.dart' as p;

import '../models/cache_item.dart';

/// スキャン結果
class ScanResult {
  const ScanResult({
    required this.sizeBytes,
    required this.exists,
    this.discoveredPaths = const [],
    this.discoveredPathLabels = const {},
    this.discoveredPathSizes = const {},
    this.overlappingBytesByType = const {},
    this.statusMessage,
  });

  final int sizeBytes;
  final bool exists;
  final List<String> discoveredPaths;
  final Map<String, String> discoveredPathLabels;
  final Map<String, int> discoveredPathSizes;
  final Map<CacheCategoryType, int> overlappingBytesByType;
  final String? statusMessage;
}

/// Mac 開発者キャッシュのスキャン・削除を担当するサービス
class CacheCleanerService {
  CacheCleanerService({
    String? homePath,
    String? androidSdkPath,
    String? trashPath,
    this._isAndroidEmulatorRunning,
    this._detectRunningTools,
  })  : homePath = homePath ?? Platform.environment['HOME'] ?? '',
        _customAndroidSdkPath = androidSdkPath,
        _customTrashPath = trashPath;

  final String homePath;
  final String? _customAndroidSdkPath;
  final String? _customTrashPath;
  final Future<bool> Function()? _isAndroidEmulatorRunning;
  final Future<Set<RunningDevTool>> Function()? _detectRunningTools;

  /// ゴミ箱移動モード時の移動先ディレクトリ（未指定時は `~/.Trash`）
  String get trashPath => _customTrashPath ?? p.join(homePath, '.Trash');

  /// `ps -eo args` 出力から起動中の開発ツールを判定
  static Set<RunningDevTool> parseRunningDevToolsFromPs(String psOutput) {
    final detected = <RunningDevTool>{};
    for (final rawLine in psOutput.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      if (line.contains('Xcode.app/Contents/MacOS/Xcode')) {
        detected.add(RunningDevTool.xcode);
      }
      if (line.contains('Android Studio.app/Contents/MacOS/studio')) {
        detected.add(RunningDevTool.androidStudio);
      }
      if (line.contains('GradleDaemon')) {
        detected.add(RunningDevTool.gradleDaemon);
      }
      if (line.contains('qemu-system')) {
        detected.add(RunningDevTool.androidEmulator);
      }
    }
    return detected;
  }

  /// 現在起動中の開発ツール一覧を検出
  Future<Set<RunningDevTool>> detectRunningDevTools() async {
    if (_detectRunningTools != null) {
      return _detectRunningTools();
    }

    final detected = <RunningDevTool>{};
    try {
      final res = await Process.run('ps', ['-eo', 'args']);
      if (res.exitCode == 0) {
        detected.addAll(parseRunningDevToolsFromPs(res.stdout as String));
      }
    } catch (_) {}

    if (_isAndroidEmulatorRunning != null) {
      try {
        if (await _isAndroidEmulatorRunning()) {
          detected.add(RunningDevTool.androidEmulator);
        } else {
          detected.remove(RunningDevTool.androidEmulator);
        }
      } catch (_) {}
    }

    return detected;
  }

  static const Duration _projectRootsCacheTtl = Duration(seconds: 10);
  final Map<String, Future<List<String>>> _projectRootsInFlight = {};
  final Map<String, ({DateTime fetchedAt, List<String> roots})>
      _projectRootsCache = {};
  int _projectRootsScanCount = 0;

  /// Isolate による Flutter プロジェクトルート走査が実際に起動された回数（テスト検証用）
  int get debugProjectRootsScanCount => _projectRootsScanCount;

  /// Flutter プロジェクトルートの走査キャッシュを破棄
  void clearProjectRootsCache([String? rootPath]) {
    if (rootPath == null) {
      _projectRootsCache.clear();
      return;
    }
    _projectRootsCache.remove(p.normalize(rootPath));
  }

  /// 指定フォルダ配下の Flutter プロジェクトルート一覧を TTL 付きで共有取得
  Future<List<String>> _discoverFlutterProjectRoots(String rootPath) async {
    final normalized = p.normalize(rootPath);
    final inFlight = _projectRootsInFlight[normalized];
    if (inFlight != null) {
      return inFlight;
    }

    final cached = _projectRootsCache[normalized];
    if (cached != null &&
        DateTime.now().difference(cached.fetchedAt) < _projectRootsCacheTtl) {
      return cached.roots;
    }

    _projectRootsScanCount++;
    final future = Isolate.run(
      () => _findFlutterProjectRootsInIsolate(normalized),
    );
    _projectRootsInFlight[normalized] = future;
    try {
      final roots = await future;
      _projectRootsCache[normalized] = (
        fetchedAt: DateTime.now(),
        roots: roots,
      );
      return roots;
    } finally {
      _projectRootsInFlight.remove(normalized);
    }
  }

  /// ディレクトリ群の最終更新日時を非同期で一括取得（`sort` 内の同期 I/O を回避）
  Future<Map<String, DateTime>> _collectModifiedTimes(
    Iterable<Directory> dirs,
  ) async {
    final modifiedTimes = <String, DateTime>{};
    for (final dir in dirs) {
      try {
        final stat = await dir.stat();
        modifiedTimes[dir.path] = stat.modified;
      } catch (_) {
        modifiedTimes[dir.path] = DateTime.fromMillisecondsSinceEpoch(0);
      }
    }
    return modifiedTimes;
  }

  /// Android SDK のルートパスを解決
  String get androidSdkPath {
    final custom = _customAndroidSdkPath;
    if (custom != null && custom.isNotEmpty) {
      return custom;
    }

    for (final key in const ['ANDROID_HOME', 'ANDROID_SDK_ROOT']) {
      final envPath = Platform.environment[key];
      if (envPath != null && envPath.isNotEmpty) {
        if (Directory(envPath).existsSync()) {
          return envPath;
        }
      }
    }

    return p.join(homePath, 'Library/Android/sdk');
  }

  /// デフォルトの Flutter プロジェクト検索ルート（~/git があれば優先）
  String get defaultProjectsRoot {
    final gitDir = Directory(p.join(homePath, 'git'));
    if (gitDir.existsSync()) {
      return gitDir.path;
    }
    return homePath;
  }

  /// 初期のキャッシュ項目一覧を生成（推奨度順・全28項目）
  List<CacheItem> createInitialItems({String? customProjectsRoot}) {
    final projectsRoot = customProjectsRoot ?? defaultProjectsRoot;
    final resolvedAndroidSdkPath = androidSdkPath;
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
          _shortenHome(projectsRoot),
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
          _shortenHome(projectsRoot),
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
          _shortenHome(projectsRoot),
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
          _shortenHome(projectsRoot),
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
          _shortenHome(resolvedAndroidSdkPath),
          'ndk/*',
        ),
        targetPath: p.join(resolvedAndroidSdkPath, 'ndk'),
        icon: CupertinoIcons.hammer,
        impactLevel: CleanupImpactLevel.caution,
      ),
      CacheItem(
        type: CacheCategoryType.androidSdkSystemImages,
        title: 'Android SDK 未使用システムイメージ',
        subtitle: '既存 AVD から参照されていないシステムイメージのみを削除（使用中イメージは保護）',
        commandOrPathHint: p.join(
          _shortenHome(resolvedAndroidSdkPath),
          'system-images/*',
        ),
        targetPath: p.join(resolvedAndroidSdkPath, 'system-images'),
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

  String _shortenHome(String fullPath) {
    if (homePath.isNotEmpty && fullPath.startsWith(homePath)) {
      return '~${fullPath.substring(homePath.length)}';
    }
    return fullPath;
  }

  /// Node.js 系キャッシュの候補ディレクトリ一覧
  List<String> get _nodeCacheCandidatePaths => [
        p.join(homePath, '.npm/_cacache'),
        p.join(homePath, 'Library/Caches/Yarn'),
        p.join(homePath, 'Library/pnpm/store'),
        p.join(homePath, '.pnpm-store'),
      ];

  /// Xcode DocumentationCache の候補ディレクトリ一覧
  List<String> get _xcodeDocCacheCandidatePaths => [
        p.join(homePath, 'Library/Caches/com.apple.dt.XCode/DocumentationCache'),
        p.join(homePath, 'Library/Developer/Xcode/DocumentationCache'),
      ];

  /// Xcode / CoreSimulator ログの候補ディレクトリ一覧
  List<String> get _xcodeLogsCandidatePaths => [
        p.join(homePath, 'Library/Developer/Xcode/iOS Device Logs'),
        p.join(homePath, 'Library/Logs/CoreSimulator'),
      ];

  /// Android ビルドキャッシュの候補ディレクトリ一覧（keystore・AVD 本体は含めない）
  List<String> get _androidBuildCacheCandidatePaths => [
        p.join(homePath, '.android/cache'),
        p.join(homePath, '.android/build-cache'),
      ];

  /// Android Studio キャッシュ・ログの親ディレクトリ一覧
  List<String> get _androidStudioCandidateParents => [
        p.join(homePath, 'Library/Caches/Google'),
        p.join(homePath, 'Library/Logs/Google'),
      ];

  /// Mac 本体のストレージ使用状況を `df -k /` で取得
  Future<DiskSpaceInfo?> fetchDiskSpaceInfo() async {
    try {
      final result = await Process.run('df', ['-k', '/']);
      if (result.exitCode != 0) return null;

      final lines = (result.stdout as String).trim().split('\n');
      if (lines.length < 2) return null;

      final parts = lines.last.trim().split(RegExp(r'\s+'));
      if (parts.length < 4) return null;

      final totalKb = int.tryParse(parts[1]);
      final availKb = int.tryParse(parts[3]);
      if (totalKb == null || availKb == null) return null;

      return DiskSpaceInfo(
        totalBytes: totalKb * 1024,
        availableBytes: availKb * 1024,
      );
    } catch (_) {
      return null;
    }
  }

  /// 単一項目のサイズを非同期（Isolate 併用）でスキャン
  Future<ScanResult> scanItem(
    CacheItem item, {
    int keepLatestCount = 1,
  }) async {
    final keep = keepLatestCount < 1 ? 1 : keepLatestCount;
    if (item.type == CacheCategoryType.flutterBuildDirs) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanFlutterProjectSubdirs(
        targetPath,
        relativeSubpaths: const ['build'],
        label: 'build/',
      );
    }

    if (item.type == CacheCategoryType.flutterDartToolBuild) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanFlutterProjectSubdirs(
        targetPath,
        relativeSubpaths: const ['.dart_tool/build'],
        label: '.dart_tool/build/',
      );
    }

    if (item.type == CacheCategoryType.flutterAndroidGradleDirs) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanFlutterProjectSubdirs(
        targetPath,
        relativeSubpaths: const ['android/.gradle'],
        label: 'android/.gradle/',
      );
    }

    if (item.type == CacheCategoryType.flutterPodsDirs) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanFlutterProjectSubdirs(
        targetPath,
        relativeSubpaths: const ['ios/Pods', 'macos/Pods'],
        label: 'Pods/',
      );
    }

    if (item.type == CacheCategoryType.nodePackageCache) {
      return _scanMultipleDirectories(_nodeCacheCandidatePaths);
    }

    if (item.type == CacheCategoryType.xcodeLogs) {
      return _scanMultipleDirectories(_xcodeLogsCandidatePaths);
    }

    if (item.type == CacheCategoryType.androidBuildCache) {
      return _scanMultipleDirectories(_androidBuildCacheCandidatePaths);
    }

    if (item.type == CacheCategoryType.iosUnavailableSimulators) {
      return _scanUnavailableSimulatorsAndCache(
        item.targetPath,
        keepLatestCount: keep,
      );
    }

    if (item.type == CacheCategoryType.iosSimulatorRuntimes) {
      return _scanSimulatorRuntimes(keepLatestCount: keep);
    }

    if (item.type == CacheCategoryType.iosDeviceSupport ||
        item.type == CacheCategoryType.gradleWrapperDists ||
        item.type == CacheCategoryType.gradleDaemonLogs ||
        item.type == CacheCategoryType.androidSdkNdk) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanVersionedSubdirectoriesKeepLatest(
        targetPath,
        byVersionNumber: true,
        keepLatestCount: keep,
      );
    }

    if (item.type == CacheCategoryType.androidStudioCache) {
      return _scanAndroidStudioCachesKeepLatest(keepLatestCount: keep);
    }

    if (item.type == CacheCategoryType.xcodeDocumentationCache) {
      return _scanXcodeDocumentationCachesKeepLatest(keepLatestCount: keep);
    }

    if (item.type == CacheCategoryType.androidSdkSystemImages) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanUnusedAndroidSystemImages(targetPath);
    }

    if (item.type == CacheCategoryType.androidAvdCache) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanAndroidAvdCaches(targetPath);
    }

    if (item.type == CacheCategoryType.fvmVersions) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanFvmVersionsKeepLatest(targetPath, keepLatestCount: keep);
    }

    if (item.type == CacheCategoryType.xcodeArchives) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanXcodeArchivesKeepLatest(targetPath, keepLatestCount: keep);
    }

    final targetPath = item.targetPath;
    if (targetPath == null || targetPath.isEmpty) {
      return const ScanResult(sizeBytes: 0, exists: false);
    }

    final exists = await Directory(targetPath).exists();
    if (!exists) {
      return const ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: 'ディレクトリが存在しません',
      );
    }

    final sizeBytes = await _computeDirectorySize(targetPath);
    return ScanResult(
      sizeBytes: sizeBytes,
      exists: true,
      statusMessage: sizeBytes == 0 ? 'クリーンな状態です' : null,
    );
  }

  /// 不要なシミュレータ数と CoreSimulator/Caches/dyld 内の古いキャッシュをスキャン（最新 OS ビルドは保護）
  Future<ScanResult> _scanUnavailableSimulatorsAndCache(
    String? cachePath, {
    int keepLatestCount = 1,
  }) async {
    int dyldBytes = 0;
    int unavailableDevicesBytes = 0;
    bool exists = false;
    int unavailableCount = 0;
    final olderCacheDirs = <String>[];
    final pathSizes = <String, int>{};

    if (cachePath != null && await Directory(cachePath).exists()) {
      exists = true;
      final dyldRoot = Directory(p.join(cachePath, 'dyld'));
      if (await dyldRoot.exists()) {
        // dyld/<arch>/<OS_BUILD>/ の階層を走査し、各アーキテクチャごとに最新の OS ビルドを保護
        await for (final archEntity in dyldRoot.list(followLinks: false)) {
          if (archEntity is Directory &&
              !p.basename(archEntity.path).startsWith('.')) {
            final buildDirs = <Directory>[];
            await for (final b in archEntity.list(followLinks: false)) {
              if (b is Directory && !p.basename(b.path).startsWith('.')) {
                buildDirs.add(b);
              }
            }
            if (buildDirs.length > keepLatestCount) {
              final modifiedTimes = await _collectModifiedTimes(buildDirs);
              final fallbackTime = DateTime.fromMillisecondsSinceEpoch(0);
              buildDirs.sort((a, b) {
                final cmp = compareNatural(
                  p.basename(b.path),
                  p.basename(a.path),
                );
                if (cmp != 0) return cmp;
                return (modifiedTimes[b.path] ?? fallbackTime).compareTo(
                  modifiedTimes[a.path] ?? fallbackTime,
                );
              });
              for (final oldDir in buildDirs.skip(keepLatestCount)) {
                olderCacheDirs.add(oldDir.path);
                final size = await _computeDirectorySize(oldDir.path);
                pathSizes[oldDir.path] = size;
                dyldBytes += size;
              }
            }
          }
        }
      }
    }

    try {
      final res = await _runCommandWithUserPath(
        'xcrun',
        ['simctl', 'list', 'devices', 'unavailable'],
      );
      if (res.exitCode == 0) {
        final udidRegex = RegExp(
          r'([0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12})',
        );
        final lines = (res.stdout as String).split('\n');
        for (final line in lines) {
          if (line.contains('unavailable')) {
            unavailableCount++;
            final match = udidRegex.firstMatch(line);
            if (match != null) {
              final udid = match.group(1)!;
              final devDir = p.join(
                homePath,
                'Library/Developer/CoreSimulator/Devices',
                udid,
              );
              if (await Directory(devDir).exists()) {
                unavailableDevicesBytes += await _computeDirectorySize(devDir);
              }
            }
          }
        }
      }
    } catch (_) {}

    final parts = <String>[];
    if (unavailableCount > 0) {
      parts.add('利用不可なシミュレータ $unavailableCount 台');
    }
    if (olderCacheDirs.isNotEmpty) {
      parts.add('古い dyld キャッシュ ${olderCacheDirs.length} 件（最新は保護）');
    }

    final statusMsg = parts.isNotEmpty
        ? '${parts.join('・')}を検出'
        : '不要なシミュレータ・古いキャッシュはありません（最新は保護）';

    return ScanResult(
      sizeBytes: dyldBytes + unavailableDevicesBytes,
      exists: exists,
      discoveredPaths: olderCacheDirs,
      discoveredPathSizes: pathSizes,
      overlappingBytesByType: unavailableDevicesBytes > 0
          ? {CacheCategoryType.iosSimulators: unavailableDevicesBytes}
          : const {},
      statusMessage: statusMsg,
    );
  }

  /// 複数候補ディレクトリの合算スキャン（npm / Yarn / pnpm 用）
  Future<ScanResult> _scanMultipleDirectories(List<String> paths) async {
    int totalBytes = 0;
    final foundPaths = <String>[];
    final pathSizes = <String, int>{};

    for (final dirPath in paths) {
      if (await Directory(dirPath).exists()) {
        foundPaths.add(dirPath);
        final size = await _computeDirectorySize(dirPath);
        pathSizes[dirPath] = size;
        totalBytes += size;
      }
    }

    if (foundPaths.isEmpty) {
      return const ScanResult(
        sizeBytes: 0,
        exists: false,
        discoveredPaths: [],
        statusMessage: 'ディレクトリが存在しません',
      );
    }

    final labels = foundPaths.map((p) => _shortenHome(p)).join(', ');
    return ScanResult(
      sizeBytes: totalBytes,
      exists: true,
      discoveredPaths: foundPaths,
      discoveredPathSizes: pathSizes,
      statusMessage: totalBytes > 0 ? '検出: $labels' : 'クリーンな状態です',
    );
  }

  /// `du -sk` を優先して高速計測し、失敗時は Isolate で再帰計測
  Future<int> _computeDirectorySize(String dirPath) async {
    try {
      final result = await Process.run('du', ['-sk', dirPath]);
      if (result.exitCode == 0) {
        final output = (result.stdout as String).trim();
        if (output.isNotEmpty) {
          final firstToken = output.split(RegExp(r'\s+')).first;
          final kb = int.tryParse(firstToken);
          if (kb != null) {
            return kb * 1024;
          }
        }
      }
    } catch (_) {
      // フォールバックへ
    }

    return Isolate.run(() => _calculateSizeInIsolate(dirPath));
  }

  /// `xcrun simctl runtime list -j` の JSON 出力から削除可能な古いランタイムを抽出
  static ({
    List<String> deletableIds,
    Map<String, String> deletableLabels,
    Map<String, int> deletableSizes,
    int totalBytes,
    List<String> protectedLabels,
  }) parseDeletableSimulatorRuntimes(
    String jsonOutput, {
    int keepLatestCount = 1,
  }) {
    final keep = keepLatestCount < 1 ? 1 : keepLatestCount;
    final decoded = jsonDecode(jsonOutput);
    if (decoded is! Map<String, dynamic>) {
      return (
        deletableIds: const [],
        deletableLabels: const {},
        deletableSizes: const {},
        totalBytes: 0,
        protectedLabels: const [],
      );
    }

    final grouped = <String, List<MapEntry<String, Map<String, dynamic>>>>{};
    for (final entry in decoded.entries) {
      final value = entry.value;
      if (value is! Map<String, dynamic>) continue;

      final platformId = value['platformIdentifier'] as String?;
      final runtimeId = value['runtimeIdentifier'] as String?;
      final platformKey = (platformId != null && platformId.isNotEmpty)
          ? platformId
          : (runtimeId != null && runtimeId.isNotEmpty)
              ? runtimeId.split('.').take(4).join('.')
              : 'unknown';

      grouped.putIfAbsent(platformKey, () => []).add(MapEntry(entry.key, value));
    }

    final deletableIds = <String>[];
    final deletableLabels = <String, String>{};
    final deletableSizes = <String, int>{};
    final protectedLabels = <String>[];
    int totalBytes = 0;

    for (final group in grouped.values) {
      group.sort((a, b) {
        final aVersion = a.value['version']?.toString() ?? '';
        final bVersion = b.value['version']?.toString() ?? '';
        final vCmp = compareVersionStrings(bVersion, aVersion);
        if (vCmp != 0) return vCmp;
        final aBuild = a.value['build']?.toString() ?? '';
        final bBuild = b.value['build']?.toString() ?? '';
        return compareNatural(bBuild, aBuild);
      });

      for (int i = 0; i < group.length; i++) {
        final entry = group[i];
        final data = entry.value;
        final id = (data['identifier'] as String?)?.isNotEmpty == true
            ? data['identifier'] as String
            : entry.key;
        final kind = (data['kind'] as String?)?.toLowerCase() ?? '';
        final isBundled = kind.contains('bundled');
        final isDeletable = data['deletable'] == true;
        final version = data['version']?.toString() ?? '';
        final build = data['build']?.toString() ?? '';
        final platformLabel =
            (data['platformIdentifier'] as String?)?.split('.').last ?? '';
        final displayLabel =
            [platformLabel, version].where((s) => s.isNotEmpty).join(' ');

        if (i < keep || isBundled || !isDeletable) {
          if (displayLabel.isNotEmpty) {
            protectedLabels.add(displayLabel);
          } else {
            protectedLabels.add(id);
          }
          continue;
        }

        deletableIds.add(id);
        final size = data['sizeBytes'];
        final sizeInt = (size is num && size > 0) ? size.toInt() : 0;
        if (sizeInt > 0) {
          totalBytes += sizeInt;
          deletableSizes[id] = sizeInt;
        }
        final baseLabel = displayLabel.isNotEmpty ? displayLabel : id;
        final buildSuffix = build.isNotEmpty ? ' ($build)' : '';
        final sizeSuffix = sizeInt > 0 ? ' - ${formatBytes(sizeInt)}' : '';
        deletableLabels[id] = '$baseLabel$buildSuffix$sizeSuffix';
      }
    }

    return (
      deletableIds: deletableIds,
      deletableLabels: deletableLabels,
      deletableSizes: deletableSizes,
      totalBytes: totalBytes,
      protectedLabels: protectedLabels,
    );
  }

  /// 古い iOS シミュレータランタイムをスキャン（各プラットフォーム最新 N 件・バンドル分は保護）
  Future<ScanResult> _scanSimulatorRuntimes({int keepLatestCount = 1}) async {
    try {
      final res = await _runCommandWithUserPath(
        'xcrun',
        ['simctl', 'runtime', 'list', '-j'],
      );
      if (res.exitCode != 0) {
        return const ScanResult(
          sizeBytes: 0,
          exists: false,
          statusMessage: 'ランタイム情報を取得できませんでした',
        );
      }

      final parsed = parseDeletableSimulatorRuntimes(
        res.stdout as String,
        keepLatestCount: keepLatestCount,
      );
      if (parsed.deletableIds.isEmpty) {
        final protectedText = parsed.protectedLabels.isNotEmpty
            ? '（保護対象: ${parsed.protectedLabels.join(', ')}）'
            : '';
        return ScanResult(
          sizeBytes: 0,
          exists: true,
          discoveredPaths: const [],
          statusMessage: '削除可能な古いランタイムはありません$protectedText',
        );
      }

      final protectedText = parsed.protectedLabels.isNotEmpty
          ? '保護: ${parsed.protectedLabels.join(', ')}・'
          : '';
      return ScanResult(
        sizeBytes: parsed.totalBytes,
        exists: true,
        discoveredPaths: parsed.deletableIds,
        discoveredPathLabels: parsed.deletableLabels,
        discoveredPathSizes: parsed.deletableSizes,
        statusMessage:
            '$protectedText古いランタイム ${parsed.deletableIds.length} 件が削除対象',
      );
    } catch (_) {
      return const ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: 'ランタイム情報を取得できませんでした',
      );
    }
  }

  /// Isolate 上で指定フォルダ配下の Flutter プロジェクトの対象サブディレクトリを探索しサイズ計測
  Future<ScanResult> _scanFlutterProjectSubdirs(
    String rootPath, {
    required List<String> relativeSubpaths,
    required String label,
  }) async {
    final rootDir = Directory(rootPath);
    if (!await rootDir.exists()) {
      return const ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: '指定フォルダが存在しません',
      );
    }

    final projectRoots = await _discoverFlutterProjectRoots(rootPath);
    final foundDirs = <String>[];
    for (final projectRoot in projectRoots) {
      for (final rel in relativeSubpaths) {
        final target = Directory(p.join(projectRoot, rel));
        if (await target.exists()) {
          foundDirs.add(target.path);
        }
      }
    }

    if (foundDirs.isEmpty) {
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: '対象の $label フォルダは見つかりませんでした',
      );
    }

    int totalBytes = 0;
    final pathSizes = <String, int>{};
    for (final dir in foundDirs) {
      final size = await _computeDirectorySize(dir);
      pathSizes[dir] = size;
      totalBytes += size;
    }

    return ScanResult(
      sizeBytes: totalBytes,
      exists: true,
      discoveredPaths: foundDirs,
      discoveredPathSizes: pathSizes,
      statusMessage: '${foundDirs.length} 個の $label を検出',
    );
  }

  /// iOS DeviceSupport や Gradle Wrapper のように直下にバージョンごとのサブディレクトリが並ぶ項目で、
  /// 最新 N 件を保護し、古いサブディレクトリのみをスキャン対象とする
  Future<ScanResult> _scanVersionedSubdirectoriesKeepLatest(
    String dirPath, {
    required bool byVersionNumber,
    int keepLatestCount = 1,
  }) async {
    final dir = Directory(dirPath);
    if (!await dir.exists()) {
      return const ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: 'ディレクトリが存在しません',
      );
    }

    final subDirs = <Directory>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is Directory && !p.basename(entity.path).startsWith('.')) {
        subDirs.add(entity);
      }
    }

    if (subDirs.isEmpty) {
      return const ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: [],
        statusMessage: 'クリーンな状態です',
      );
    }

    // ソート（降順: 先頭が最新）
    final modifiedTimes = await _collectModifiedTimes(subDirs);
    final fallbackTime = DateTime.fromMillisecondsSinceEpoch(0);
    if (byVersionNumber) {
      subDirs.sort((a, b) {
        final cmp = compareVersionStrings(
          p.basename(b.path),
          p.basename(a.path),
        );
        if (cmp != 0) return cmp;
        final bMod = modifiedTimes[b.path] ?? fallbackTime;
        final aMod = modifiedTimes[a.path] ?? fallbackTime;
        return bMod.compareTo(aMod);
      });
    } else {
      subDirs.sort(
        (a, b) => (modifiedTimes[b.path] ?? fallbackTime).compareTo(
          modifiedTimes[a.path] ?? fallbackTime,
        ),
      );
    }

    final protectedNames =
        subDirs.take(keepLatestCount).map((d) => p.basename(d.path)).join(', ');
    if (subDirs.length <= keepLatestCount) {
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: '最新 ($protectedNames) のみ存在するため保護されています',
      );
    }

    final olderPaths =
        subDirs.skip(keepLatestCount).map((d) => d.path).toList();
    int totalBytes = 0;
    final pathSizes = <String, int>{};
    for (final oldPath in olderPaths) {
      final size = await _computeDirectorySize(oldPath);
      pathSizes[oldPath] = size;
      totalBytes += size;
    }

    return ScanResult(
      sizeBytes: totalBytes,
      exists: true,
      discoveredPaths: olderPaths,
      discoveredPathSizes: pathSizes,
      statusMessage:
          '最新 ($protectedNames) を保護・古い ${olderPaths.length} 件が削除対象',
    );
  }

  /// `~/Library/Caches/Google/AndroidStudio*` および `~/Library/Logs/Google/AndroidStudio*`
  /// のそれぞれで最新 N バージョンを保護して古いものを検出
  Future<ScanResult> _scanAndroidStudioCachesKeepLatest({
    int keepLatestCount = 1,
  }) async {
    bool anyExists = false;
    bool foundAnyStudioDir = false;
    final protectedLabels = <String>[];
    final olderPaths = <String>[];

    for (final parentPath in _androidStudioCandidateParents) {
      final dir = Directory(parentPath);
      if (!await dir.exists()) continue;
      anyExists = true;

      final studioDirs = <Directory>[];
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is Directory &&
            p.basename(entity.path).startsWith('AndroidStudio')) {
          studioDirs.add(entity);
        }
      }

      if (studioDirs.isEmpty) continue;
      foundAnyStudioDir = true;

      final modifiedTimes = await _collectModifiedTimes(studioDirs);
      final fallbackTime = DateTime.fromMillisecondsSinceEpoch(0);
      studioDirs.sort((a, b) {
        final cmp = compareVersionStrings(
          p.basename(b.path),
          p.basename(a.path),
        );
        if (cmp != 0) return cmp;
        return (modifiedTimes[b.path] ?? fallbackTime).compareTo(
          modifiedTimes[a.path] ?? fallbackTime,
        );
      });

      final protectedName = studioDirs
          .take(keepLatestCount)
          .map((d) => p.basename(d.path))
          .join(', ');
      final categoryLabel =
          parentPath.contains('/Logs/') ? 'ログ' : 'キャッシュ';
      protectedLabels.add('$categoryLabel: $protectedName');

      for (final oldDir in studioDirs.skip(keepLatestCount)) {
        olderPaths.add(oldDir.path);
      }
    }

    if (!anyExists) {
      return const ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: 'ディレクトリが存在しません',
      );
    }

    if (!foundAnyStudioDir) {
      return const ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: [],
        statusMessage: 'Android Studio のキャッシュ・ログは見つかりませんでした',
      );
    }

    if (olderPaths.isEmpty) {
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage:
            '最新 (${protectedLabels.join(', ')}) のみ存在するため保護されています',
      );
    }

    int totalBytes = 0;
    final pathSizes = <String, int>{};
    for (final oldPath in olderPaths) {
      final size = await _computeDirectorySize(oldPath);
      pathSizes[oldPath] = size;
      totalBytes += size;
    }

    return ScanResult(
      sizeBytes: totalBytes,
      exists: true,
      discoveredPaths: olderPaths,
      discoveredPathSizes: pathSizes,
      statusMessage:
          '最新 (${protectedLabels.join(', ')}) を保護・古い ${olderPaths.length} 件が削除対象',
    );
  }

  /// 既存 AVD (`~/.android/avd/*.avd/config.ini`) から参照されていない Android システムイメージを検出
  Future<ScanResult> _scanUnusedAndroidSystemImages(
    String systemImagesRoot,
  ) async {
    final imagesDir = Directory(systemImagesRoot);
    if (!await imagesDir.exists()) {
      return const ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: 'ディレクトリが存在しません',
      );
    }

    final usedImagePaths = <String>{};
    final avdRoot = Directory(p.join(homePath, '.android/avd'));
    if (await avdRoot.exists()) {
      final sysdirRegex = RegExp(r'^image\.sysdir\.\d+\s*=\s*(.+)$');
      await for (final entity in avdRoot.list(followLinks: false)) {
        if (entity is Directory && entity.path.endsWith('.avd')) {
          final configFile = File(p.join(entity.path, 'config.ini'));
          if (!await configFile.exists()) continue;
          try {
            final lines = await configFile.readAsLines();
            for (final rawLine in lines) {
              final line = rawLine.trim();
              final match = sysdirRegex.firstMatch(line);
              if (match != null) {
                var relPath = match.group(1)!.trim().replaceAll('\\', '/');
                relPath = relPath.replaceAll(RegExp(r'^/+|/+$'), '');
                if (relPath.isNotEmpty) {
                  usedImagePaths.add(
                    p.normalize(p.join(androidSdkPath, relPath)),
                  );
                }
              }
            }
          } catch (_) {
            // 安全優先: 既存 AVD 設定の読み取りに失敗した場合は削除対象を出さずに保護
            return const ScanResult(
              sizeBytes: 0,
              exists: true,
              discoveredPaths: [],
              statusMessage: 'AVD 設定の読み取りに失敗したため保護しました',
            );
          }
        }
      }
    }

    final allImageDirs = <Directory>[];
    Future<void> walk(Directory current, int depth) async {
      if (depth > 4) return;
      bool isImageDir = false;
      final subDirs = <Directory>[];
      try {
        await for (final child in current.list(followLinks: false)) {
          final base = p.basename(child.path);
          if (child is File && base == 'source.properties') {
            isImageDir = true;
          } else if (child is Directory && !base.startsWith('.')) {
            subDirs.add(child);
          }
        }
      } catch (_) {
        return;
      }

      if (isImageDir) {
        allImageDirs.add(current);
        return;
      }

      for (final sub in subDirs) {
        await walk(sub, depth + 1);
      }
    }

    await walk(imagesDir, 0);

    if (allImageDirs.isEmpty) {
      return const ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: [],
        statusMessage: 'システムイメージは見つかりませんでした',
      );
    }

    final unusedPaths = <String>[];
    int usedCount = 0;
    for (final dir in allImageDirs) {
      final normalized = p.normalize(dir.path);
      if (usedImagePaths.contains(normalized)) {
        usedCount++;
      } else {
        unusedPaths.add(dir.path);
      }
    }

    if (unusedPaths.isEmpty) {
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: 'すべてのシステムイメージ（$usedCount 件）が AVD で使用中またはクリーンです',
      );
    }

    int totalBytes = 0;
    final pathSizes = <String, int>{};
    for (final unused in unusedPaths) {
      final size = await _computeDirectorySize(unused);
      pathSizes[unused] = size;
      totalBytes += size;
    }

    return ScanResult(
      sizeBytes: totalBytes,
      exists: true,
      discoveredPaths: unusedPaths,
      discoveredPathSizes: pathSizes,
      statusMessage: 'AVD 使用中 $usedCount 件を保護・未使用 ${unusedPaths.length} 件が削除対象',
    );
  }

  /// `~/.android/avd/*.avd` 内の `snapshots` および `cache.img*` のみをスキャン（本体・アプリデータは保護）
  Future<ScanResult> _scanAndroidAvdCaches(String avdRootPath) async {
    final avdRoot = Directory(avdRootPath);
    if (!await avdRoot.exists()) {
      return const ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: 'ディレクトリが存在しません',
      );
    }

    final targetPaths = <String>[];
    final pathSizes = <String, int>{};
    int totalBytes = 0;
    int avdCount = 0;

    await for (final entity in avdRoot.list(followLinks: false)) {
      if (entity is Directory && entity.path.endsWith('.avd')) {
        avdCount++;
        final snapshotsDir = Directory(p.join(entity.path, 'snapshots'));
        if (await snapshotsDir.exists()) {
          targetPaths.add(snapshotsDir.path);
          final size = await _computeDirectorySize(snapshotsDir.path);
          pathSizes[snapshotsDir.path] = size;
          totalBytes += size;
        }

        for (final fileName in const ['cache.img', 'cache.img.qcow2']) {
          final cacheFile = File(p.join(entity.path, fileName));
          if (await cacheFile.exists()) {
            targetPaths.add(cacheFile.path);
            final size = await cacheFile.length();
            pathSizes[cacheFile.path] = size;
            totalBytes += size;
          }
        }
      }
    }

    if (avdCount == 0) {
      return const ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: [],
        statusMessage: 'AVD は見つかりませんでした',
      );
    }

    if (targetPaths.isEmpty) {
      return const ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: [],
        statusMessage: 'クリーンな状態です',
      );
    }

    return ScanResult(
      sizeBytes: totalBytes,
      exists: true,
      discoveredPaths: targetPaths,
      discoveredPathSizes: pathSizes,
      statusMessage: '$avdCount 台の AVD から ${targetPaths.length} 件のスナップショット・キャッシュを検出',
    );
  }

  /// Xcode DocumentationCache 内の古いバージョンキャッシュを検出（各候補ディレクトリで最新 N 件を保護）
  Future<ScanResult> _scanXcodeDocumentationCachesKeepLatest({
    int keepLatestCount = 1,
  }) async {
    bool anyExists = false;
    final protectedNames = <String>[];
    final olderPaths = <String>[];

    for (final candidatePath in _xcodeDocCacheCandidatePaths) {
      final dir = Directory(candidatePath);
      if (!await dir.exists()) continue;
      anyExists = true;

      final subDirs = <Directory>[];
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is Directory && !p.basename(entity.path).startsWith('.')) {
          subDirs.add(entity);
        }
      }

      if (subDirs.isEmpty) continue;

      final modifiedTimes = await _collectModifiedTimes(subDirs);
      final fallbackTime = DateTime.fromMillisecondsSinceEpoch(0);
      subDirs.sort((a, b) {
        final cmp = compareVersionStrings(
          p.basename(b.path),
          p.basename(a.path),
        );
        if (cmp != 0) return cmp;
        return (modifiedTimes[b.path] ?? fallbackTime).compareTo(
          modifiedTimes[a.path] ?? fallbackTime,
        );
      });

      protectedNames.addAll(
        subDirs.take(keepLatestCount).map((d) => p.basename(d.path)),
      );
      for (final oldDir in subDirs.skip(keepLatestCount)) {
        olderPaths.add(oldDir.path);
      }
    }

    if (!anyExists) {
      return const ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: 'ディレクトリが存在しません',
      );
    }

    if (olderPaths.isEmpty) {
      final msg = protectedNames.isNotEmpty
          ? '最新 (${protectedNames.join(', ')}) のみ存在するため保護されています'
          : 'クリーンな状態です';
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: msg,
      );
    }

    int totalBytes = 0;
    final pathSizes = <String, int>{};
    for (final oldPath in olderPaths) {
      final size = await _computeDirectorySize(oldPath);
      pathSizes[oldPath] = size;
      totalBytes += size;
    }

    return ScanResult(
      sizeBytes: totalBytes,
      exists: true,
      discoveredPaths: olderPaths,
      discoveredPathSizes: pathSizes,
      statusMessage:
          '最新 (${protectedNames.join(', ')}) を保護・古い ${olderPaths.length} 件が削除対象',
    );
  }

  /// `~/fvm/versions` 内の古い Flutter SDK を検出（最新バージョン N 件・チャンネル名・`~/fvm/default` の参照先を保護）
  Future<ScanResult> _scanFvmVersionsKeepLatest(
    String versionsPath, {
    int keepLatestCount = 1,
  }) async {
    final dir = Directory(versionsPath);
    if (!await dir.exists()) {
      return const ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: 'ディレクトリが存在しません',
      );
    }

    // ~/fvm/default シンボリックリンクが指しているバージョン名を取得
    String? defaultVersionName;
    try {
      final defaultLink = Link(p.join(p.dirname(versionsPath), 'default'));
      if (await defaultLink.exists()) {
        final target = await defaultLink.target();
        defaultVersionName = p.basename(target);
      }
    } catch (_) {}

    final versionDirs = <Directory>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is Directory && !p.basename(entity.path).startsWith('.')) {
        versionDirs.add(entity);
      }
    }

    if (versionDirs.isEmpty) {
      return const ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: [],
        statusMessage: 'クリーンな状態です',
      );
    }

    const flutterChannelNames = {'stable', 'beta', 'dev', 'master', 'main'};

    final channelDirs = <Directory>[];
    final versionedDirs = <Directory>[];
    for (final d in versionDirs) {
      if (flutterChannelNames.contains(p.basename(d.path).toLowerCase())) {
        channelDirs.add(d);
      } else {
        versionedDirs.add(d);
      }
    }

    final modifiedTimes = await _collectModifiedTimes(versionedDirs);
    final fallbackTime = DateTime.fromMillisecondsSinceEpoch(0);
    versionedDirs.sort((a, b) {
      final cmp = compareVersionStrings(
        p.basename(b.path),
        p.basename(a.path),
      );
      if (cmp != 0) return cmp;
      return (modifiedTimes[b.path] ?? fallbackTime).compareTo(
        modifiedTimes[a.path] ?? fallbackTime,
      );
    });

    final protectedNames = <String>{
      for (final d in versionedDirs.take(keepLatestCount)) p.basename(d.path),
      for (final d in channelDirs) p.basename(d.path),
    };
    if (defaultVersionName != null && defaultVersionName.isNotEmpty) {
      protectedNames.add(defaultVersionName);
    }

    final olderPaths = versionedDirs
        .where((d) => !protectedNames.contains(p.basename(d.path)))
        .map((d) => d.path)
        .toList();

    final protectedLabel = protectedNames.join(', ');
    if (olderPaths.isEmpty) {
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: '保護対象 ($protectedLabel) のみ存在します',
      );
    }

    int totalBytes = 0;
    final pathSizes = <String, int>{};
    for (final oldPath in olderPaths) {
      final size = await _computeDirectorySize(oldPath);
      pathSizes[oldPath] = size;
      totalBytes += size;
    }

    return ScanResult(
      sizeBytes: totalBytes,
      exists: true,
      discoveredPaths: olderPaths,
      discoveredPathSizes: pathSizes,
      statusMessage:
          '最新 ($protectedLabel) を保護・古い ${olderPaths.length} バージョンが削除対象',
    );
  }

  /// Xcode Archives (`~/Library/Developer/Xcode/Archives/YYYY-MM-DD/*.xcarchive`) を検索し、
  /// 作成・更新日時が最も新しい `.xcarchive` N 件を保護して残りを削除対象にする
  Future<ScanResult> _scanXcodeArchivesKeepLatest(
    String archivesRoot, {
    int keepLatestCount = 1,
  }) async {
    final dir = Directory(archivesRoot);
    if (!await dir.exists()) {
      return const ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: 'ディレクトリが存在しません',
      );
    }

    final archiveDirs = <Directory>[];
    await for (final dateEntity in dir.list(followLinks: false)) {
      if (dateEntity is Directory &&
          !p.basename(dateEntity.path).startsWith('.')) {
        if (dateEntity.path.endsWith('.xcarchive')) {
          archiveDirs.add(dateEntity);
        } else {
          await for (final child in dateEntity.list(followLinks: false)) {
            if (child is Directory && child.path.endsWith('.xcarchive')) {
              archiveDirs.add(child);
            }
          }
        }
      }
    }

    if (archiveDirs.isEmpty) {
      return const ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: [],
        statusMessage: 'クリーンな状態です',
      );
    }

    final modifiedTimes = await _collectModifiedTimes(archiveDirs);
    final fallbackTime = DateTime.fromMillisecondsSinceEpoch(0);
    archiveDirs.sort(
      (a, b) => (modifiedTimes[b.path] ?? fallbackTime).compareTo(
        modifiedTimes[a.path] ?? fallbackTime,
      ),
    );

    final protectedNames = archiveDirs
        .take(keepLatestCount)
        .map((d) => p.basename(d.path))
        .join(', ');
    if (archiveDirs.length <= keepLatestCount) {
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: '最新 ($protectedNames) のみ存在するため保護されています',
      );
    }

    final olderPaths =
        archiveDirs.skip(keepLatestCount).map((d) => d.path).toList();
    int totalBytes = 0;
    final pathSizes = <String, int>{};
    for (final oldPath in olderPaths) {
      final size = await _computeDirectorySize(oldPath);
      pathSizes[oldPath] = size;
      totalBytes += size;
    }

    return ScanResult(
      sizeBytes: totalBytes,
      exists: true,
      discoveredPaths: olderPaths,
      discoveredPathSizes: pathSizes,
      statusMessage:
          '最新 ($protectedNames) を保護・古い ${olderPaths.length} 件が削除対象',
    );
  }

  /// 文字列中の数値トークンと非数値トークンを自然順比較（例: `23E247` < `23F79` < `23F100`）
  static int compareNatural(String a, String b) {
    final tokenRegex = RegExp(r'\d+|[^\d]+');
    final aTokens = tokenRegex.allMatches(a).map((m) => m.group(0)!).toList();
    final bTokens = tokenRegex.allMatches(b).map((m) => m.group(0)!).toList();

    final len = aTokens.length < bTokens.length ? aTokens.length : bTokens.length;
    for (int i = 0; i < len; i++) {
      final at = aTokens[i];
      final bt = bTokens[i];
      final aIsNum = at.codeUnitAt(0) >= 48 && at.codeUnitAt(0) <= 57;
      final bIsNum = bt.codeUnitAt(0) >= 48 && bt.codeUnitAt(0) <= 57;

      if (aIsNum && bIsNum) {
        final cmp = BigInt.parse(at).compareTo(BigInt.parse(bt));
        if (cmp != 0) return cmp;
        continue;
      }

      final lowerCmp = at.toLowerCase().compareTo(bt.toLowerCase());
      if (lowerCmp != 0) return lowerCmp;
      final exactCmp = at.compareTo(bt);
      if (exactCmp != 0) return exactCmp;
    }

    return aTokens.length.compareTo(bTokens.length);
  }

  /// バージョン文字列を比較する
  ///
  /// - 数値バージョン部（`17.5` vs `17.5.1`）はゼロパディングで比較し、後ろのビルド番号に引きずられない
  /// - プレリリース（`rc` / `pre` / `beta` / `alpha` / `dev` 等）は正式版より古い扱い
  /// - 残余文字列（例: ` (21E247)` vs ` (21F79)`）は [compareNatural] で比較
  static int compareVersionStrings(String a, String b) {
    final aInfo = _parseVersionInfo(a);
    final bInfo = _parseVersionInfo(b);

    if (aInfo == null && bInfo == null) {
      return compareNatural(a, b);
    }
    if (aInfo == null) return -1;
    if (bInfo == null) return 1;

    final maxLen = aInfo.coreNumbers.length > bInfo.coreNumbers.length
        ? aInfo.coreNumbers.length
        : bInfo.coreNumbers.length;
    for (int i = 0; i < maxLen; i++) {
      final av = i < aInfo.coreNumbers.length ? aInfo.coreNumbers[i] : BigInt.zero;
      final bv = i < bInfo.coreNumbers.length ? bInfo.coreNumbers[i] : BigInt.zero;
      final cmp = av.compareTo(bv);
      if (cmp != 0) return cmp;
    }

    if (aInfo.preReleaseRank != bInfo.preReleaseRank) {
      return aInfo.preReleaseRank.compareTo(bInfo.preReleaseRank);
    }

    final maxPreLen =
        aInfo.preReleaseNumbers.length > bInfo.preReleaseNumbers.length
            ? aInfo.preReleaseNumbers.length
            : bInfo.preReleaseNumbers.length;
    for (int i = 0; i < maxPreLen; i++) {
      final av = i < aInfo.preReleaseNumbers.length
          ? aInfo.preReleaseNumbers[i]
          : BigInt.zero;
      final bv = i < bInfo.preReleaseNumbers.length
          ? bInfo.preReleaseNumbers[i]
          : BigInt.zero;
      final cmp = av.compareTo(bv);
      if (cmp != 0) return cmp;
    }

    final restCmp = compareNatural(aInfo.rest, bInfo.rest);
    if (restCmp != 0) return restCmp;

    return compareNatural(a, b);
  }

  static final RegExp _versionCoreRegex = RegExp(r'(\d+(?:\.\d+)*)');
  static final RegExp _preReleaseTagFirstRegex = RegExp(
    r'^[-_.+](alpha|beta|rc|pre|preview|milestone|dev|snapshot)(?:[-_.]?(\d+(?:\.\d+)*))?',
    caseSensitive: false,
  );
  static final RegExp _preReleaseNumberFirstRegex = RegExp(
    r'^[-](\d+(?:\.\d+)*)\.(pre|dev|beta|alpha|rc)(?=$|[^a-zA-Z])',
    caseSensitive: false,
  );

  static int _preReleaseRankForTag(String tag) {
    switch (tag.toLowerCase()) {
      case 'rc':
        return 5;
      case 'pre':
      case 'preview':
        return 4;
      case 'beta':
        return 3;
      case 'milestone':
        return 2;
      case 'alpha':
        return 1;
      case 'dev':
      case 'snapshot':
        return 0;
      default:
        return 0;
    }
  }

  static ({
    List<BigInt> coreNumbers,
    int preReleaseRank,
    List<BigInt> preReleaseNumbers,
    String rest,
  })? _parseVersionInfo(String input) {
    final coreMatch = _versionCoreRegex.firstMatch(input);
    if (coreMatch == null) return null;

    final coreNumbers = coreMatch
        .group(1)!
        .split('.')
        .map(BigInt.parse)
        .toList();
    final rest = input.substring(coreMatch.end);

    final tagFirst = _preReleaseTagFirstRegex.firstMatch(rest);
    if (tagFirst != null) {
      final tag = tagFirst.group(1)!;
      final numPart = tagFirst.group(2);
      final preNumbers = (numPart != null && numPart.isNotEmpty)
          ? numPart.split('.').map(BigInt.parse).toList()
          : const <BigInt>[];
      return (
        coreNumbers: coreNumbers,
        preReleaseRank: _preReleaseRankForTag(tag),
        preReleaseNumbers: preNumbers,
        rest: rest.substring(tagFirst.end),
      );
    }

    final numFirst = _preReleaseNumberFirstRegex.firstMatch(rest);
    if (numFirst != null) {
      final numPart = numFirst.group(1)!;
      final tag = numFirst.group(2)!;
      return (
        coreNumbers: coreNumbers,
        preReleaseRank: _preReleaseRankForTag(tag),
        preReleaseNumbers: numPart.split('.').map(BigInt.parse).toList(),
        rest: rest.substring(numFirst.end),
      );
    }

    return (
      coreNumbers: coreNumbers,
      preReleaseRank: 100, // プレリリースなし（正式版）
      preReleaseNumbers: const <BigInt>[],
      rest: rest,
    );
  }

  /// 指定項目をクリーンアップ（削除 / ゴミ箱移動またはコマンド実行）
  Future<String> cleanItem(
    CacheItem item, {
    bool moveToTrash = false,
  }) async {
    final actionVerb = moveToTrash ? 'ゴミ箱へ移動しました' : '削除しました';
    switch (item.type) {
      case CacheCategoryType.xcodeDerivedData:
      case CacheCategoryType.cocoapodsRepos:
      case CacheCategoryType.swiftPackageManager:
      case CacheCategoryType.gradle:
        final path = item.targetPath;
        if (path == null) return '対象パスが未設定です';
        final result = await _deleteDirectoryContents(
          path,
          moveToTrash: moveToTrash,
        );
        return _formatContentsCleanResult(
          'キャッシュファイルを$actionVerb',
          result,
          moveToTrash: moveToTrash,
        );

      case CacheCategoryType.xcodePreviews:
        final cmdResult = await _tryRunCommand(
          'xcrun',
          ['simctl', '--set', 'previews', 'delete', 'all'],
        );
        final path = item.targetPath;
        final dirResult = path != null
            ? await _deleteDirectoryContents(path, moveToTrash: moveToTrash)
            : (deletedCount: 0, skippedCount: 0);
        return _formatCommandAndContentsCleanResult(
          'Xcode Previews キャッシュを$actionVerb',
          cmdResult: cmdResult,
          dirResult: dirResult,
          moveToTrash: moveToTrash,
        );

      case CacheCategoryType.iosDeviceSupport:
      case CacheCategoryType.gradleWrapperDists:
      case CacheCategoryType.gradleDaemonLogs:
      case CacheCategoryType.androidStudioCache:
      case CacheCategoryType.xcodeDocumentationCache:
      case CacheCategoryType.fvmVersions:
      case CacheCategoryType.xcodeArchives:
      case CacheCategoryType.androidSdkNdk:
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        // Xcode Archives で空になった日付フォルダも整理
        if (item.type == CacheCategoryType.xcodeArchives &&
            item.targetPath != null) {
          await _removeEmptySubdirectories(item.targetPath!);
        }
        _throwIfPathDeletionFailed(result, moveToTrash: moveToTrash);
        return '最新版を保護し、古い ${result.deletedCount} 件を$actionVerb';

      case CacheCategoryType.iosSimulatorRuntimes:
        await _tryRunCommand('xcrun', ['simctl', 'shutdown', 'all']);
        int deletedCount = 0;
        final errors = <String>[];
        for (final runtimeId in item.discoveredPaths) {
          final res = await _runCommandWithUserPath(
            'xcrun',
            ['simctl', 'runtime', 'delete', runtimeId],
          );
          if (res.exitCode == 0) {
            deletedCount++;
          } else {
            final err = (res.stderr as String).trim();
            errors.add('$runtimeId: ${err.isNotEmpty ? err : 'exit ${res.exitCode}'}');
          }
        }
        if (errors.isNotEmpty) {
          throw Exception(
            '一部ランタイムの削除に失敗しました（成功 $deletedCount 件）: ${errors.join(' / ')}',
          );
        }
        return '古いシミュレータランタイム $deletedCount 件を削除しました';

      case CacheCategoryType.androidSdkSystemImages:
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        if (item.targetPath != null) {
          await _removeEmptyDirectoriesRecursively(item.targetPath!);
        }
        _throwIfPathDeletionFailed(result, moveToTrash: moveToTrash);
        return '未使用のシステムイメージ ${result.deletedCount} 件を$actionVerb（使用中は保護）';

      case CacheCategoryType.androidAvdCache:
        final isRunning = await _checkAndroidEmulatorRunning();
        if (isRunning) {
          throw Exception(
            'Android エミュレータが起動中です。エミュレータを終了してから再度実行してください。',
          );
        }
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        _throwIfPathDeletionFailed(result, moveToTrash: moveToTrash);
        return 'AVD スナップショット・キャッシュ ${result.deletedCount} 件を$actionVerb';

      case CacheCategoryType.iosSimulators:
        // 起動中のシミュレータが存在すると erase all に失敗するため、事前にシャットダウン
        await _tryRunCommand('xcrun', ['simctl', 'shutdown', 'all']);
        final result = await _runCommandWithUserPath(
          'xcrun',
          ['simctl', 'erase', 'all'],
        );
        if (result.exitCode != 0) {
          throw Exception(
            'xcrun simctl erase all に失敗しました: ${result.stderr}'.trim(),
          );
        }
        return '全シミュレータを初期状態にリセットしました';

      case CacheCategoryType.iosUnavailableSimulators:
        final cmdResult = await _tryRunCommand(
          'xcrun',
          ['simctl', 'delete', 'unavailable'],
        );
        final pathResult = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        _throwIfPathDeletionFailed(pathResult, moveToTrash: moveToTrash);
        if (!cmdResult.succeeded && pathResult.deletedCount == 0) {
          throw Exception(
            'xcrun simctl delete unavailable に失敗しました: ${cmdResult.errorDetail}',
          );
        }
        final baseMsg = '不要なシミュレータと古い dyld キャッシュを$actionVerb（最新は保護）';
        return cmdResult.succeeded
            ? baseMsg
            : '$baseMsg（simctl 警告: ${cmdResult.errorDetail}）';

      case CacheCategoryType.cocoapods:
        final cmdResult = await _tryRunCommand(
          'pod',
          ['cache', 'clean', '--all'],
        );
        final path = item.targetPath;
        final dirResult = path != null
            ? await _deleteDirectoryContents(path, moveToTrash: moveToTrash)
            : (deletedCount: 0, skippedCount: 0);
        return _formatCommandAndContentsCleanResult(
          'CocoaPods キャッシュを$actionVerb',
          cmdResult: cmdResult,
          dirResult: dirResult,
          moveToTrash: moveToTrash,
        );

      case CacheCategoryType.pubCache:
        final cmdResult = await _tryRunCommand(
          'dart',
          ['pub', 'cache', 'clean', '-f'],
        );
        if (!cmdResult.succeeded && item.targetPath != null) {
          final dirResult = await _deleteDirectoryContents(
            item.targetPath!,
            moveToTrash: moveToTrash,
          );
          return _formatCommandAndContentsCleanResult(
            'Dart / Flutter パッケージキャッシュを$actionVerb',
            cmdResult: cmdResult,
            dirResult: dirResult,
            moveToTrash: moveToTrash,
          );
        }
        return 'Dart / Flutter パッケージキャッシュを削除しました';

      case CacheCategoryType.flutterBuildDirs:
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        _throwIfPathDeletionFailed(result, moveToTrash: moveToTrash);
        return '${result.deletedCount} 個の build/ ディレクトリを$actionVerb';

      case CacheCategoryType.flutterDartToolBuild:
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        _throwIfPathDeletionFailed(result, moveToTrash: moveToTrash);
        return '${result.deletedCount} 個の .dart_tool/build/ を$actionVerb';

      case CacheCategoryType.flutterAndroidGradleDirs:
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        _throwIfPathDeletionFailed(result, moveToTrash: moveToTrash);
        return '${result.deletedCount} 個の android/.gradle/ を$actionVerb';

      case CacheCategoryType.flutterPodsDirs:
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        _throwIfPathDeletionFailed(result, moveToTrash: moveToTrash);
        return '${result.deletedCount} 個の Pods/ ディレクトリを$actionVerb';

      case CacheCategoryType.homebrewCache:
        final cmdResult = await _tryRunCommand('brew', ['cleanup', '-s']);
        final path = item.targetPath;
        final dirResult = path != null
            ? await _deleteDirectoryContents(path, moveToTrash: moveToTrash)
            : (deletedCount: 0, skippedCount: 0);
        return _formatCommandAndContentsCleanResult(
          'Homebrew キャッシュを$actionVerb',
          cmdResult: cmdResult,
          dirResult: dirResult,
          moveToTrash: moveToTrash,
        );

      case CacheCategoryType.xcodeLogs:
        final targets = item.discoveredPaths.isNotEmpty
            ? item.discoveredPaths
            : _xcodeLogsCandidatePaths;
        final result = await _deleteMultipleDirectoryContents(
          targets,
          moveToTrash: moveToTrash,
        );
        return _formatContentsCleanResult(
          'Xcode / CoreSimulator ログを$actionVerb',
          result,
          moveToTrash: moveToTrash,
        );

      case CacheCategoryType.androidBuildCache:
        final targets = item.discoveredPaths.isNotEmpty
            ? item.discoveredPaths
            : _androidBuildCacheCandidatePaths;
        final result = await _deleteMultipleDirectoryContents(
          targets,
          moveToTrash: moveToTrash,
        );
        return _formatContentsCleanResult(
          'Android ビルドキャッシュを$actionVerb',
          result,
          moveToTrash: moveToTrash,
        );

      case CacheCategoryType.nodePackageCache:
        final targets = item.discoveredPaths.isNotEmpty
            ? item.discoveredPaths
            : _nodeCacheCandidatePaths;
        final result = await _deleteMultipleDirectoryContents(
          targets,
          moveToTrash: moveToTrash,
        );
        return _formatContentsCleanResult(
          'npm / Yarn / pnpm キャッシュを$actionVerb',
          result,
          moveToTrash: moveToTrash,
        );
    }
  }

  /// 空になったサブディレクトリ（Archives の日付フォルダなど）を削除
  Future<void> _removeEmptySubdirectories(String rootPath) async {
    final root = Directory(rootPath);
    if (!await root.exists()) return;
    await for (final entity in root.list(followLinks: false)) {
      if (entity is Directory) {
        try {
          final children = await entity
              .list(followLinks: false)
              .where((e) => !p.basename(e.path).startsWith('.'))
              .toList();
          if (children.isEmpty) {
            await entity.delete(recursive: true);
          }
        } catch (_) {}
      }
    }
  }

  /// 指定ルート配下の空ディレクトリ（ルート自体は残す）を下位階層から再帰削除
  Future<void> _removeEmptyDirectoriesRecursively(String rootPath) async {
    final root = Directory(rootPath);
    if (!await root.exists()) return;

    Future<bool> prune(Directory dir, {required bool isRoot}) async {
      final children = <FileSystemEntity>[];
      try {
        await for (final entity in dir.list(followLinks: false)) {
          children.add(entity);
        }
      } catch (_) {
        return false;
      }

      bool hasRemaining = false;
      for (final child in children) {
        if (p.basename(child.path).startsWith('.')) {
          continue;
        }
        if (child is Directory) {
          final removed = await prune(child, isRoot: false);
          if (!removed) {
            hasRemaining = true;
          }
        } else {
          hasRemaining = true;
        }
      }

      if (!isRoot && !hasRemaining) {
        try {
          await dir.delete(recursive: true);
          return true;
        } catch (_) {
          return false;
        }
      }
      return false;
    }

    await prune(root, isRoot: true);
  }

  /// Android エミュレータ (qemu-system) が起動中か判定
  Future<bool> _checkAndroidEmulatorRunning() async {
    if (_isAndroidEmulatorRunning != null) {
      return _isAndroidEmulatorRunning();
    }
    try {
      final res = await Process.run('pgrep', ['-f', 'qemu-system']);
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  /// 複数パスを Isolate 上で一括削除またはゴミ箱移動（個別失敗があっても後続を続行）
  Future<({int deletedCount, List<String> failedItems})> _deletePaths(
    List<String> paths, {
    bool moveToTrash = false,
  }) async {
    if (paths.isEmpty) {
      return (deletedCount: 0, failedItems: const <String>[]);
    }
    final resolvedTrashPath = moveToTrash ? trashPath : null;
    return Isolate.run(
      () => _deletePathsInIsolate(
        paths,
        moveToTrash: moveToTrash,
        trashPath: resolvedTrashPath,
      ),
    );
  }

  void _throwIfPathDeletionFailed(
    ({int deletedCount, List<String> failedItems}) result, {
    bool moveToTrash = false,
  }) {
    if (result.failedItems.isEmpty) return;
    final sample = result.failedItems.take(3).join(' / ');
    final suffix = result.failedItems.length > 3 ? ' 他' : '';
    final label = moveToTrash ? 'ゴミ箱移動' : '削除';
    throw Exception(
      '一部の$labelに失敗しました（成功 ${result.deletedCount} 件 / 失敗 ${result.failedItems.length} 件）: $sample$suffix',
    );
  }

  /// ディレクトリ自体は残し、中身（サブディレクトリ・ファイル）を Isolate で安全に削除またはゴミ箱移動
  Future<({int deletedCount, int skippedCount})> _deleteDirectoryContents(
    String dirPath, {
    bool moveToTrash = false,
  }) async {
    final resolvedTrashPath = moveToTrash ? trashPath : null;
    return Isolate.run(() {
      final dir = Directory(dirPath);
      if (!dir.existsSync()) {
        return (deletedCount: 0, skippedCount: 0);
      }
      int deletedCount = 0;
      int skippedCount = 0;
      for (final entity in dir.listSync(followLinks: false)) {
        try {
          if (moveToTrash && resolvedTrashPath != null) {
            _moveEntityToTrashSync(entity, resolvedTrashPath);
          } else {
            entity.deleteSync(recursive: true);
          }
          deletedCount++;
        } catch (_) {
          skippedCount++;
        }
      }
      return (deletedCount: deletedCount, skippedCount: skippedCount);
    });
  }

  Future<({int deletedCount, int skippedCount})>
      _deleteMultipleDirectoryContents(
    List<String> dirPaths, {
    bool moveToTrash = false,
  }) async {
    int deletedCount = 0;
    int skippedCount = 0;
    for (final dirPath in dirPaths) {
      final res = await _deleteDirectoryContents(
        dirPath,
        moveToTrash: moveToTrash,
      );
      deletedCount += res.deletedCount;
      skippedCount += res.skippedCount;
    }
    return (deletedCount: deletedCount, skippedCount: skippedCount);
  }

  String _formatContentsCleanResult(
    String baseMessage,
    ({int deletedCount, int skippedCount}) result, {
    bool moveToTrash = false,
  }) {
    if (result.skippedCount > 0 && result.deletedCount == 0) {
      final action = moveToTrash ? 'ゴミ箱へ移動' : '削除';
      throw Exception(
        '使用中または権限不足のため$actionできませんでした（${result.skippedCount} 件スキップ）',
      );
    }
    if (result.skippedCount > 0) {
      return '$baseMessage（使用中などの理由で ${result.skippedCount} 件をスキップ）';
    }
    return baseMessage;
  }

  String _formatCommandAndContentsCleanResult(
    String baseMessage, {
    required ({bool succeeded, String? errorDetail}) cmdResult,
    required ({int deletedCount, int skippedCount}) dirResult,
    bool moveToTrash = false,
  }) {
    if (dirResult.skippedCount > 0 && dirResult.deletedCount == 0) {
      final action = moveToTrash ? 'ゴミ箱へ移動' : '削除';
      final cmdNote = !cmdResult.succeeded && cmdResult.errorDetail != null
          ? '・コマンド失敗: ${cmdResult.errorDetail}'
          : '';
      throw Exception(
        '使用中または権限不足のため$actionできませんでした（${dirResult.skippedCount} 件スキップ$cmdNote）',
      );
    }
    final notes = <String>[];
    if (dirResult.skippedCount > 0) {
      notes.add('使用中などの理由で ${dirResult.skippedCount} 件をスキップ');
    }
    if (!cmdResult.succeeded &&
        dirResult.deletedCount > 0 &&
        cmdResult.errorDetail != null) {
      notes.add('コマンド警告: ${cmdResult.errorDetail}');
    }
    return notes.isEmpty ? baseMessage : '$baseMessage（${notes.join('・')}）';
  }

  Future<({bool succeeded, String? errorDetail})> _tryRunCommand(
    String executable,
    List<String> arguments,
  ) async {
    try {
      final res = await _runCommandWithUserPath(executable, arguments);
      if (res.exitCode == 0) {
        return (succeeded: true, errorDetail: null);
      }
      final stderrText = (res.stderr as String).trim();
      final detail =
          stderrText.isNotEmpty ? stderrText : 'exit ${res.exitCode}';
      return (succeeded: false, errorDetail: detail);
    } catch (e) {
      return (succeeded: false, errorDetail: e.toString());
    }
  }

  /// macOS GUI アプリからでも Homebrew / Flutter / CocoaPods 等のパスが通るように環境変数を補完して実行
  Future<ProcessResult> _runCommandWithUserPath(
    String executable,
    List<String> arguments,
  ) async {
    final currentPath = Platform.environment['PATH'] ?? '/usr/bin:/bin';
    final extraPaths = [
      '/opt/homebrew/bin',
      '/usr/local/bin',
      '/usr/bin',
      '/bin',
      '/usr/sbin',
      '/sbin',
      if (homePath.isNotEmpty) p.join(homePath, '.pub-cache/bin'),
      if (homePath.isNotEmpty) p.join(homePath, 'fvm/default/bin'),
      if (homePath.isNotEmpty) p.join(homePath, 'development/flutter/bin'),
      if (homePath.isNotEmpty) p.join(homePath, 'flutter/bin'),
    ];
    final mergedPath = {...extraPaths, ...currentPath.split(':')}.join(':');

    return Process.run(
      executable,
      arguments,
      environment: {
        ...Platform.environment,
        'PATH': mergedPath,
      },
    );
  }
}

/// Isolate 用: ディレクトリサイズを再帰計算
int _calculateSizeInIsolate(String dirPath) {
  final dir = Directory(dirPath);
  if (!dir.existsSync()) return 0;
  int total = 0;
  try {
    for (final entity
        in dir.listSync(recursive: true, followLinks: false)) {
      if (entity is File) {
        try {
          total += entity.lengthSync();
        } catch (_) {}
      }
    }
  } catch (_) {}
  return total;
}

/// ファイル・ディレクトリをゴミ箱フォルダへ移動する（同名衝突時はタイムスタンプ・連番を付与）
void _moveEntityToTrashSync(FileSystemEntity entity, String trashDirPath) {
  final trashDir = Directory(trashDirPath);
  if (!trashDir.existsSync()) {
    trashDir.createSync(recursive: true);
  }

  final baseName = p.basename(entity.path);
  var destPath = p.join(trashDirPath, baseName);
  if (FileSystemEntity.typeSync(destPath, followLinks: false) !=
      FileSystemEntityType.notFound) {
    final now = DateTime.now();
    final stamp = '${now.year}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}'
        '${now.second.toString().padLeft(2, '0')}';
    final ext = p.extension(baseName);
    final stem = ext.isNotEmpty
        ? baseName.substring(0, baseName.length - ext.length)
        : baseName;
    int counter = 1;
    do {
      destPath = p.join(trashDirPath, '${stem}_${stamp}_$counter$ext');
      counter++;
    } while (FileSystemEntity.typeSync(destPath, followLinks: false) !=
        FileSystemEntityType.notFound);
  }

  entity.renameSync(destPath);
}

/// Isolate 用: 複数パスを安全に削除またはゴミ箱移動（1 件失敗しても後続を続行）
({int deletedCount, List<String> failedItems}) _deletePathsInIsolate(
  List<String> paths, {
  bool moveToTrash = false,
  String? trashPath,
}) {
  int deletedCount = 0;
  final failedItems = <String>[];

  for (final targetPath in paths) {
    final entityType = FileSystemEntity.typeSync(
      targetPath,
      followLinks: false,
    );
    if (entityType == FileSystemEntityType.notFound) {
      continue;
    }
    try {
      if (moveToTrash && trashPath != null) {
        final FileSystemEntity entity;
        if (entityType == FileSystemEntityType.directory) {
          entity = Directory(targetPath);
        } else if (entityType == FileSystemEntityType.file) {
          entity = File(targetPath);
        } else if (entityType == FileSystemEntityType.link) {
          entity = Link(targetPath);
        } else {
          continue;
        }
        _moveEntityToTrashSync(entity, trashPath);
      } else {
        if (entityType == FileSystemEntityType.directory) {
          Directory(targetPath).deleteSync(recursive: true);
        } else if (entityType == FileSystemEntityType.file) {
          File(targetPath).deleteSync();
        } else if (entityType == FileSystemEntityType.link) {
          Link(targetPath).deleteSync();
        } else {
          continue;
        }
      }
      deletedCount++;
    } on FileSystemException catch (e) {
      final reason = e.osError?.message ?? e.message;
      failedItems.add('${p.basename(targetPath)} ($reason)');
    } catch (e) {
      failedItems.add('${p.basename(targetPath)} ($e)');
    }
  }

  return (deletedCount: deletedCount, failedItems: failedItems);
}

/// Isolate 用: 指定ルート配下の Flutter プロジェクト（`pubspec.yaml` + `.dart_tool`/`.metadata`/`pubspec.lock`）ルート一覧を検索
List<String> _findFlutterProjectRootsInIsolate(String rootPath) {
  final rootDir = Directory(rootPath);
  if (!rootDir.existsSync()) return const [];

  // 現在実行中のこのアプリ自身のバイナリが含まれるプロジェクトは誤削除防止のため除外
  final runningExecutable = Platform.resolvedExecutable;

  final foundRoots = <String>[];
  const ignoredDirNames = {
    '.git',
    '.dart_tool',
    '.gradle',
    '.idea',
    '.vscode',
    'build',
    'node_modules',
    'Pods',
    'Library',
    'Applications',
    '.Trash',
  };

  void walk(Directory current, int depth) {
    if (depth > 6) return;

    List<FileSystemEntity> children;
    try {
      children = current.listSync(followLinks: false);
    } catch (_) {
      return;
    }

    bool hasPubspec = false;
    bool hasFlutterOrDartMarker = false;
    final subDirs = <Directory>[];

    for (final child in children) {
      final base = p.basename(child.path);
      if (child is File) {
        if (base == 'pubspec.yaml') {
          hasPubspec = true;
        } else if (base == '.metadata' || base == 'pubspec.lock') {
          hasFlutterOrDartMarker = true;
        }
      } else if (child is Directory) {
        if (base == '.dart_tool') {
          hasFlutterOrDartMarker = true;
        } else if (!base.startsWith('.') && !ignoredDirNames.contains(base)) {
          subDirs.add(child);
        }
      }
    }

    if (hasPubspec && hasFlutterOrDartMarker) {
      final isRunningProject = runningExecutable.startsWith(
        '${current.path}${Platform.pathSeparator}',
      );
      if (!isRunningProject) {
        foundRoots.add(current.path);
      }
    }

    for (final sub in subDirs) {
      walk(sub, depth + 1);
    }
  }

  walk(rootDir, 0);
  return foundRoots;
}
