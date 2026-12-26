import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';
import '../l10n/l10n_helper.dart';
import '../models/cache_item.dart';
import 'cache_category_catalog.dart';
import 'file_system_operations.dart';
import 'process_runner.dart';
import 'version_comparator.dart' as vc;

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
    this.statusTone = CacheStatusTone.neutral,
  });

  final int sizeBytes;
  final bool exists;
  final List<String> discoveredPaths;
  final Map<String, String> discoveredPathLabels;
  final Map<String, int> discoveredPathSizes;
  final Map<CacheCategoryType, int> overlappingBytesByType;
  final String? statusMessage;
  final CacheStatusTone statusTone;
}

/// Mac 開発者キャッシュのスキャン・削除を担当するサービス
class CacheCleanerService {
  CacheCleanerService({
    String? homePath,
    String? androidSdkPath,
    String? trashPath,
    this._isAndroidEmulatorRunning,
    this._detectRunningTools,
    ProcessRunner? processRunner,
  })  : homePath = homePath ?? Platform.environment['HOME'] ?? '',
        _customAndroidSdkPath = androidSdkPath,
        _customTrashPath = trashPath,
        _processRunner = processRunner ?? defaultProcessRunner;

  final String homePath;
  final String? _customAndroidSdkPath;
  final String? _customTrashPath;
  final Future<bool> Function()? _isAndroidEmulatorRunning;
  final Future<Set<RunningDevTool>> Function()? _detectRunningTools;
  final ProcessRunner _processRunner;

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
      final res = await _processRunner('ps', const ['-eo', 'args']);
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
      () => findFlutterProjectRootsInIsolate(normalized),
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

  /// デフォルトで自動検出する定番の Flutter プロジェクト親フォルダ候補名
  static const List<String> defaultProjectsRootCandidateNames = [
    'Developer',
    'Projects',
    'StudioProjects',
    'Development',
    'git',
    'repos',
    'workspace',
    'work',
    'src',
    'dev',
  ];

  /// デフォルトの Flutter プロジェクト検索ルート一覧（存在する定番フォルダをすべて検出。見つからなければ空リスト）
  List<String> get defaultProjectsRoots {
    final detected = <String>[];
    final seen = <String>{};
    for (final name in defaultProjectsRootCandidateNames) {
      final dir = Directory(p.join(homePath, name));
      if (dir.existsSync()) {
        final normalized = p.normalize(dir.path);
        if (seen.add(normalized)) {
          detected.add(normalized);
        }
      }
    }
    return List.unmodifiable(detected);
  }

  /// 初期のキャッシュ項目一覧を生成（推奨度順・全28項目）
  List<CacheItem> createInitialItems({
    List<String>? customProjectsRoots,
    AppLocalizations? l10n,
  }) {
    return createInitialCacheItems(
      homePath: homePath,
      androidSdkPath: androidSdkPath,
      projectsRoots: customProjectsRoots ?? defaultProjectsRoots,
      l10n: l10n,
    );
  }

  String _shortenHome(String fullPath) =>
      shortenHomePath(fullPath, homePath: homePath);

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
      final result = await _processRunner('df', const ['-k', '/']);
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
    AppLocalizations? l10n,
  }) async {
    final t = l10n ?? defaultFallbackL10n();
    final keep = keepLatestCount < 1 ? 1 : keepLatestCount;
    final projectRootPaths = item.targetPaths.isNotEmpty
        ? item.targetPaths
        : (item.targetPath != null && item.targetPath!.isNotEmpty
            ? [item.targetPath!]
            : const <String>[]);

    if (item.type == CacheCategoryType.flutterBuildDirs) {
      return _scanFlutterProjectSubdirs(
        projectRootPaths,
        relativeSubpaths: const ['build'],
        label: 'build/',
        l10n: t,
      );
    }

    if (item.type == CacheCategoryType.flutterDartToolBuild) {
      return _scanFlutterProjectSubdirs(
        projectRootPaths,
        relativeSubpaths: const ['.dart_tool/build'],
        label: '.dart_tool/build/',
        l10n: t,
      );
    }

    if (item.type == CacheCategoryType.flutterAndroidGradleDirs) {
      return _scanFlutterProjectSubdirs(
        projectRootPaths,
        relativeSubpaths: const ['android/.gradle'],
        label: 'android/.gradle/',
        l10n: t,
      );
    }

    if (item.type == CacheCategoryType.flutterPodsDirs) {
      return _scanFlutterProjectSubdirs(
        projectRootPaths,
        relativeSubpaths: const ['ios/Pods', 'macos/Pods'],
        label: 'Pods/',
        l10n: t,
      );
    }

    if (item.type == CacheCategoryType.nodePackageCache) {
      return _scanMultipleDirectories(_nodeCacheCandidatePaths, l10n: t);
    }

    if (item.type == CacheCategoryType.xcodeLogs) {
      return _scanMultipleDirectories(_xcodeLogsCandidatePaths, l10n: t);
    }

    if (item.type == CacheCategoryType.androidBuildCache) {
      return _scanMultipleDirectories(
        _androidBuildCacheCandidatePaths,
        l10n: t,
      );
    }

    if (item.type == CacheCategoryType.iosUnavailableSimulators) {
      return _scanUnavailableSimulatorsAndCache(
        item.targetPath,
        keepLatestCount: keep,
        l10n: t,
      );
    }

    if (item.type == CacheCategoryType.iosSimulatorRuntimes) {
      return _scanSimulatorRuntimes(keepLatestCount: keep, l10n: t);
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
        l10n: t,
      );
    }

    if (item.type == CacheCategoryType.androidStudioCache) {
      return _scanAndroidStudioCachesKeepLatest(
        keepLatestCount: keep,
        l10n: t,
      );
    }

    if (item.type == CacheCategoryType.xcodeDocumentationCache) {
      return _scanXcodeDocumentationCachesKeepLatest(
        keepLatestCount: keep,
        l10n: t,
      );
    }

    if (item.type == CacheCategoryType.androidSdkSystemImages) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanUnusedAndroidSystemImages(targetPath, l10n: t);
    }

    if (item.type == CacheCategoryType.androidAvdCache) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanAndroidAvdCaches(targetPath, l10n: t);
    }

    if (item.type == CacheCategoryType.fvmVersions) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanFvmVersionsKeepLatest(
        targetPath,
        keepLatestCount: keep,
        l10n: t,
      );
    }

    if (item.type == CacheCategoryType.xcodeArchives) {
      final targetPath = item.targetPath;
      if (targetPath == null || targetPath.isEmpty) {
        return const ScanResult(sizeBytes: 0, exists: false);
      }
      return _scanXcodeArchivesKeepLatest(
        targetPath,
        keepLatestCount: keep,
        l10n: t,
      );
    }

    final targetPath = item.targetPath;
    if (targetPath == null || targetPath.isEmpty) {
      return const ScanResult(sizeBytes: 0, exists: false);
    }

    final exists = await Directory(targetPath).exists();
    if (!exists) {
      return ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: t.statusDirNotFound,
      );
    }

    final sizeBytes = await _computeDirectorySize(targetPath);
    return ScanResult(
      sizeBytes: sizeBytes,
      exists: true,
      statusMessage: sizeBytes == 0 ? t.statusClean : null,
    );
  }

  /// 不要なシミュレータ数と CoreSimulator/Caches/dyld 内の古いキャッシュをスキャン（最新 OS ビルドは保護）
  Future<ScanResult> _scanUnavailableSimulatorsAndCache(
    String? cachePath, {
    int keepLatestCount = 1,
    required AppLocalizations l10n,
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
      parts.add(l10n.statusUnavailableCount(unavailableCount));
    }
    if (olderCacheDirs.isNotEmpty) {
      parts.add(l10n.statusOlderDyldCount(olderCacheDirs.length));
    }

    final statusMsg = parts.isNotEmpty
        ? l10n.statusDetectedJoined(parts.join(l10n.listSeparator))
        : l10n.statusNoUnavailableSimulators;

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
  Future<ScanResult> _scanMultipleDirectories(
    List<String> paths, {
    required AppLocalizations l10n,
  }) async {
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
      return ScanResult(
        sizeBytes: 0,
        exists: false,
        discoveredPaths: const [],
        statusMessage: l10n.statusDirNotFound,
      );
    }

    final labels = foundPaths.map((p) => _shortenHome(p)).join(', ');
    return ScanResult(
      sizeBytes: totalBytes,
      exists: true,
      discoveredPaths: foundPaths,
      discoveredPathSizes: pathSizes,
      statusMessage: totalBytes > 0
          ? l10n.statusDetectedJoined(labels)
          : l10n.statusClean,
    );
  }

  /// `du -sk` を優先して高速計測し、失敗時は Isolate で再帰計測
  Future<int> _computeDirectorySize(String dirPath) async {
    try {
      final result = await _processRunner('du', ['-sk', dirPath]);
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

    return Isolate.run(() => calculateSizeInIsolate(dirPath));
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
  Future<ScanResult> _scanSimulatorRuntimes({
    int keepLatestCount = 1,
    required AppLocalizations l10n,
  }) async {
    try {
      final res = await _runCommandWithUserPath(
        'xcrun',
        ['simctl', 'runtime', 'list', '-j'],
      );
      if (res.exitCode != 0) {
        return ScanResult(
          sizeBytes: 0,
          exists: false,
          statusMessage: l10n.statusRuntimesFetchFailed,
          statusTone: CacheStatusTone.warning,
        );
      }

      final parsed = parseDeletableSimulatorRuntimes(
        res.stdout as String,
        keepLatestCount: keepLatestCount,
      );
      if (parsed.deletableIds.isEmpty) {
        final protectedText = parsed.protectedLabels.isNotEmpty
            ? l10n.statusProtectedParen(parsed.protectedLabels.join(', '))
            : '';
        return ScanResult(
          sizeBytes: 0,
          exists: true,
          discoveredPaths: const [],
          statusMessage: l10n.statusNoDeletableRuntimes(protectedText),
        );
      }

      final protectedText = parsed.protectedLabels.isNotEmpty
          ? l10n.statusProtectedPrefix(parsed.protectedLabels.join(', '))
          : '';
      return ScanResult(
        sizeBytes: parsed.totalBytes,
        exists: true,
        discoveredPaths: parsed.deletableIds,
        discoveredPathLabels: parsed.deletableLabels,
        discoveredPathSizes: parsed.deletableSizes,
        statusMessage: l10n.statusOldRuntimesDetected(
          protectedText,
          parsed.deletableIds.length,
        ),
      );
    } catch (_) {
      return ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: l10n.statusRuntimesFetchFailed,
        statusTone: CacheStatusTone.warning,
      );
    }
  }

  /// Isolate 上で指定フォルダ一覧配下の Flutter プロジェクトの対象サブディレクトリを探索しサイズ計測
  Future<ScanResult> _scanFlutterProjectSubdirs(
    List<String> rootPaths, {
    required List<String> relativeSubpaths,
    required String label,
    required AppLocalizations l10n,
  }) async {
    if (rootPaths.isEmpty) {
      return ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: l10n.statusProjectsFolderNotSet,
        statusTone: CacheStatusTone.info,
      );
    }

    final existingRoots = <String>[];
    for (final rootPath in rootPaths) {
      if (await Directory(rootPath).exists()) {
        existingRoots.add(rootPath);
      }
    }
    if (existingRoots.isEmpty) {
      return ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: l10n.statusSelectedFolderNotFound,
        statusTone: CacheStatusTone.warning,
      );
    }

    final uniqueProjectRoots = <String>{};
    for (final rootPath in existingRoots) {
      final roots = await _discoverFlutterProjectRoots(rootPath);
      for (final projectRoot in roots) {
        uniqueProjectRoots.add(p.normalize(projectRoot));
      }
    }
    final sortedProjectRoots = uniqueProjectRoots.toList()..sort();

    final seenDirs = <String>{};
    final foundDirs = <String>[];
    for (final projectRoot in sortedProjectRoots) {
      for (final rel in relativeSubpaths) {
        final target = Directory(p.join(projectRoot, rel));
        if (await target.exists()) {
          final normalizedTarget = p.normalize(target.path);
          if (seenDirs.add(normalizedTarget)) {
            foundDirs.add(normalizedTarget);
          }
        }
      }
    }

    if (foundDirs.isEmpty) {
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: l10n.statusProjectSubdirsNotFound(label),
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
      statusMessage: l10n.statusProjectSubdirsFound(foundDirs.length, label),
    );
  }

  /// iOS DeviceSupport や Gradle Wrapper のように直下にバージョンごとのサブディレクトリが並ぶ項目で、
  /// 最新 N 件を保護し、古いサブディレクトリのみをスキャン対象とする
  Future<ScanResult> _scanVersionedSubdirectoriesKeepLatest(
    String dirPath, {
    required bool byVersionNumber,
    int keepLatestCount = 1,
    required AppLocalizations l10n,
  }) async {
    final dir = Directory(dirPath);
    if (!await dir.exists()) {
      return ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: l10n.statusDirNotFound,
      );
    }

    final subDirs = <Directory>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is Directory && !p.basename(entity.path).startsWith('.')) {
        subDirs.add(entity);
      }
    }

    if (subDirs.isEmpty) {
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: l10n.statusClean,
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
        statusMessage: l10n.statusLatestOnlyProtected(protectedNames),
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
      statusMessage: l10n.statusLatestProtectedOlderFound(
        protectedNames,
        olderPaths.length,
      ),
    );
  }

  /// `~/Library/Caches/Google/AndroidStudio*` および `~/Library/Logs/Google/AndroidStudio*`
  /// のそれぞれで最新 N バージョンを保護して古いものを検出
  Future<ScanResult> _scanAndroidStudioCachesKeepLatest({
    int keepLatestCount = 1,
    required AppLocalizations l10n,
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
      final categoryLabel = parentPath.contains('/Logs/')
          ? l10n.statusCategoryLog
          : l10n.statusCategoryCache;
      protectedLabels.add('$categoryLabel: $protectedName');

      for (final oldDir in studioDirs.skip(keepLatestCount)) {
        olderPaths.add(oldDir.path);
      }
    }

    if (!anyExists) {
      return ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: l10n.statusDirNotFound,
      );
    }

    if (!foundAnyStudioDir) {
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: l10n.statusAndroidStudioNotFound,
      );
    }

    if (olderPaths.isEmpty) {
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage:
            l10n.statusLatestOnlyProtected(protectedLabels.join(', ')),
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
      statusMessage: l10n.statusLatestProtectedOlderFound(
        protectedLabels.join(', '),
        olderPaths.length,
      ),
    );
  }

  /// 既存 AVD (`~/.android/avd/*.avd/config.ini`) から参照されていない Android システムイメージを検出
  Future<ScanResult> _scanUnusedAndroidSystemImages(
    String systemImagesRoot, {
    required AppLocalizations l10n,
  }) async {
    final imagesDir = Directory(systemImagesRoot);
    if (!await imagesDir.exists()) {
      return ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: l10n.statusDirNotFound,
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
            return ScanResult(
              sizeBytes: 0,
              exists: true,
              discoveredPaths: const [],
              statusMessage: l10n.statusAvdReadFailedProtected,
              statusTone: CacheStatusTone.warning,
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
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: l10n.statusSystemImagesNotFound,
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
        statusMessage: l10n.statusAllSystemImagesUsed(usedCount),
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
      statusMessage: l10n.statusSystemImagesUnusedFound(
        usedCount,
        unusedPaths.length,
      ),
    );
  }

  /// `~/.android/avd/*.avd` 内の `snapshots` および `cache.img*` のみをスキャン（本体・アプリデータは保護）
  Future<ScanResult> _scanAndroidAvdCaches(
    String avdRootPath, {
    required AppLocalizations l10n,
  }) async {
    final avdRoot = Directory(avdRootPath);
    if (!await avdRoot.exists()) {
      return ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: l10n.statusDirNotFound,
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
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: l10n.statusNoAvdsFound,
      );
    }

    if (targetPaths.isEmpty) {
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: l10n.statusClean,
      );
    }

    return ScanResult(
      sizeBytes: totalBytes,
      exists: true,
      discoveredPaths: targetPaths,
      discoveredPathSizes: pathSizes,
      statusMessage: l10n.statusAvdCachesFound(avdCount, targetPaths.length),
    );
  }

  /// Xcode DocumentationCache 内の古いバージョンキャッシュを検出（各候補ディレクトリで最新 N 件を保護）
  Future<ScanResult> _scanXcodeDocumentationCachesKeepLatest({
    int keepLatestCount = 1,
    required AppLocalizations l10n,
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
      return ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: l10n.statusDirNotFound,
      );
    }

    if (olderPaths.isEmpty) {
      final msg = protectedNames.isNotEmpty
          ? l10n.statusLatestOnlyProtected(protectedNames.join(', '))
          : l10n.statusClean;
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
      statusMessage: l10n.statusLatestProtectedOlderFound(
        protectedNames.join(', '),
        olderPaths.length,
      ),
    );
  }

  /// `~/fvm/versions` 内の古い Flutter SDK を検出（最新バージョン N 件・チャンネル名・`~/fvm/default` の参照先を保護）
  Future<ScanResult> _scanFvmVersionsKeepLatest(
    String versionsPath, {
    int keepLatestCount = 1,
    required AppLocalizations l10n,
  }) async {
    final dir = Directory(versionsPath);
    if (!await dir.exists()) {
      return ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: l10n.statusDirNotFound,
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
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: l10n.statusClean,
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
        statusMessage: l10n.statusFvmProtectedOnly(protectedLabel),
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
      statusMessage: l10n.statusFvmOlderFound(
        protectedLabel,
        olderPaths.length,
      ),
    );
  }

  /// Xcode Archives (`~/Library/Developer/Xcode/Archives/YYYY-MM-DD/*.xcarchive`) を検索し、
  /// 作成・更新日時が最も新しい `.xcarchive` N 件を保護して残りを削除対象にする
  Future<ScanResult> _scanXcodeArchivesKeepLatest(
    String archivesRoot, {
    int keepLatestCount = 1,
    required AppLocalizations l10n,
  }) async {
    final dir = Directory(archivesRoot);
    if (!await dir.exists()) {
      return ScanResult(
        sizeBytes: 0,
        exists: false,
        statusMessage: l10n.statusDirNotFound,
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
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        discoveredPaths: const [],
        statusMessage: l10n.statusClean,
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
        statusMessage: l10n.statusLatestOnlyProtected(protectedNames),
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
      statusMessage: l10n.statusLatestProtectedOlderFound(
        protectedNames,
        olderPaths.length,
      ),
    );
  }

  /// 文字列中の数値トークンと非数値トークンを自然順比較（例: `23E247` < `23F79` < `23F100`）
  static int compareNatural(String a, String b) => vc.compareNatural(a, b);

  /// バージョン文字列を比較する
  static int compareVersionStrings(String a, String b) =>
      vc.compareVersionStrings(a, b);

  /// 指定項目をクリーンアップ（削除 / ゴミ箱移動またはコマンド実行）
  Future<String> cleanItem(
    CacheItem item, {
    bool moveToTrash = false,
    AppLocalizations? l10n,
  }) async {
    final t = l10n ?? defaultFallbackL10n();
    final actionVerb =
        moveToTrash ? t.actionVerbMovedToTrash : t.actionVerbDeleted;
    switch (item.type) {
      case CacheCategoryType.xcodeDerivedData:
      case CacheCategoryType.cocoapodsRepos:
      case CacheCategoryType.swiftPackageManager:
      case CacheCategoryType.gradle:
        final path = item.targetPath;
        if (path == null) return t.cleanTargetUnset;
        final result = await _deleteDirectoryContents(
          path,
          moveToTrash: moveToTrash,
        );
        return _formatContentsCleanResult(
          t.cleanCacheFilesDone(actionVerb),
          result,
          moveToTrash: moveToTrash,
          l10n: t,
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
          t.cleanXcodePreviewsDone(actionVerb),
          cmdResult: cmdResult,
          dirResult: dirResult,
          moveToTrash: moveToTrash,
          l10n: t,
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
        _throwIfPathDeletionFailed(
          result,
          moveToTrash: moveToTrash,
          l10n: t,
        );
        return t.cleanVersionedDone(result.deletedCount, actionVerb);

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
            t.cleanRuntimesPartialError(deletedCount, errors.join(' / ')),
          );
        }
        return t.cleanRuntimesDone(deletedCount);

      case CacheCategoryType.androidSdkSystemImages:
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        if (item.targetPath != null) {
          await _removeEmptyDirectoriesRecursively(item.targetPath!);
        }
        _throwIfPathDeletionFailed(
          result,
          moveToTrash: moveToTrash,
          l10n: t,
        );
        return t.cleanSystemImagesDone(result.deletedCount, actionVerb);

      case CacheCategoryType.androidAvdCache:
        final isRunning = await _checkAndroidEmulatorRunning();
        if (isRunning) {
          throw Exception(t.cleanEmulatorRunningError);
        }
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        _throwIfPathDeletionFailed(
          result,
          moveToTrash: moveToTrash,
          l10n: t,
        );
        return t.cleanAvdCacheDone(result.deletedCount, actionVerb);

      case CacheCategoryType.iosSimulators:
        // 起動中のシミュレータが存在すると erase all に失敗するため、事前にシャットダウン
        await _tryRunCommand('xcrun', ['simctl', 'shutdown', 'all']);
        final result = await _runCommandWithUserPath(
          'xcrun',
          ['simctl', 'erase', 'all'],
        );
        if (result.exitCode != 0) {
          throw Exception(
            t.cleanSimctlEraseFailed((result.stderr as String).trim()),
          );
        }
        return t.cleanSimulatorsDone;

      case CacheCategoryType.iosUnavailableSimulators:
        final cmdResult = await _tryRunCommand(
          'xcrun',
          ['simctl', 'delete', 'unavailable'],
        );
        final pathResult = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        _throwIfPathDeletionFailed(
          pathResult,
          moveToTrash: moveToTrash,
          l10n: t,
        );
        if (!cmdResult.succeeded && pathResult.deletedCount == 0) {
          throw Exception(
            t.cleanSimctlDeleteUnavailableFailed(cmdResult.errorDetail ?? ''),
          );
        }
        final baseMsg = t.cleanUnavailableSimsDone(actionVerb);
        return cmdResult.succeeded
            ? baseMsg
            : t.cleanWithSimctlWarning(baseMsg, cmdResult.errorDetail ?? '');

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
          t.cleanCocoapodsDone(actionVerb),
          cmdResult: cmdResult,
          dirResult: dirResult,
          moveToTrash: moveToTrash,
          l10n: t,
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
            t.cleanPubCacheDone(actionVerb),
            cmdResult: cmdResult,
            dirResult: dirResult,
            moveToTrash: moveToTrash,
            l10n: t,
          );
        }
        return t.cleanPubCacheDeleted;

      case CacheCategoryType.flutterBuildDirs:
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        _throwIfPathDeletionFailed(
          result,
          moveToTrash: moveToTrash,
          l10n: t,
        );
        return t.cleanProjectBuildDone(result.deletedCount, actionVerb);

      case CacheCategoryType.flutterDartToolBuild:
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        _throwIfPathDeletionFailed(
          result,
          moveToTrash: moveToTrash,
          l10n: t,
        );
        return t.cleanProjectDartToolBuildDone(result.deletedCount, actionVerb);

      case CacheCategoryType.flutterAndroidGradleDirs:
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        _throwIfPathDeletionFailed(
          result,
          moveToTrash: moveToTrash,
          l10n: t,
        );
        return t.cleanProjectGradleDone(result.deletedCount, actionVerb);

      case CacheCategoryType.flutterPodsDirs:
        final result = await _deletePaths(
          item.discoveredPaths,
          moveToTrash: moveToTrash,
        );
        _throwIfPathDeletionFailed(
          result,
          moveToTrash: moveToTrash,
          l10n: t,
        );
        return t.cleanProjectPodsDone(result.deletedCount, actionVerb);

      case CacheCategoryType.homebrewCache:
        final cmdResult = await _tryRunCommand('brew', ['cleanup', '-s']);
        final path = item.targetPath;
        final dirResult = path != null
            ? await _deleteDirectoryContents(path, moveToTrash: moveToTrash)
            : (deletedCount: 0, skippedCount: 0);
        return _formatCommandAndContentsCleanResult(
          t.cleanHomebrewDone(actionVerb),
          cmdResult: cmdResult,
          dirResult: dirResult,
          moveToTrash: moveToTrash,
          l10n: t,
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
          t.cleanXcodeLogsDone(actionVerb),
          result,
          moveToTrash: moveToTrash,
          l10n: t,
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
          t.cleanAndroidBuildCacheDone(actionVerb),
          result,
          moveToTrash: moveToTrash,
          l10n: t,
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
          t.cleanNodeCacheDone(actionVerb),
          result,
          moveToTrash: moveToTrash,
          l10n: t,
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
      final res = await _processRunner('pgrep', const ['-f', 'qemu-system']);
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
      () => deletePathsInIsolate(
        paths,
        moveToTrash: moveToTrash,
        trashPath: resolvedTrashPath,
      ),
    );
  }

  void _throwIfPathDeletionFailed(
    ({int deletedCount, List<String> failedItems}) result, {
    bool moveToTrash = false,
    required AppLocalizations l10n,
  }) {
    if (result.failedItems.isEmpty) return;
    final sample = result.failedItems.take(3).join(' / ');
    final suffix = result.failedItems.length > 3 ? l10n.cleanMoreSuffix : '';
    final label =
        moveToTrash ? l10n.cleanActionLabelTrash : l10n.cleanActionLabelDelete;
    throw Exception(
      l10n.cleanPartialPathError(
        label,
        result.deletedCount,
        result.failedItems.length,
        sample,
        suffix,
      ),
    );
  }

  /// ディレクトリ自体は残し、中身（サブディレクトリ・ファイル）を Isolate で安全に削除またはゴミ箱移動
  Future<({int deletedCount, int skippedCount})> _deleteDirectoryContents(
    String dirPath, {
    bool moveToTrash = false,
  }) async {
    final resolvedTrashPath = moveToTrash ? trashPath : null;
    return Isolate.run(
      () => deleteDirectoryContentsInIsolate(
        dirPath,
        moveToTrash: moveToTrash,
        trashPath: resolvedTrashPath,
      ),
    );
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
    required AppLocalizations l10n,
  }) {
    if (result.skippedCount > 0 && result.deletedCount == 0) {
      final action = moveToTrash
          ? l10n.cleanActionLabelTrash
          : l10n.cleanActionLabelDelete;
      throw Exception(
        l10n.cleanAllSkippedError(action, result.skippedCount, ''),
      );
    }
    if (result.skippedCount > 0) {
      return l10n.cleanWithNotes(
        baseMessage,
        l10n.cleanSkippedNote(result.skippedCount),
      );
    }
    return baseMessage;
  }

  String _formatCommandAndContentsCleanResult(
    String baseMessage, {
    required ({bool succeeded, String? errorDetail}) cmdResult,
    required ({int deletedCount, int skippedCount}) dirResult,
    bool moveToTrash = false,
    required AppLocalizations l10n,
  }) {
    if (dirResult.skippedCount > 0 && dirResult.deletedCount == 0) {
      final action = moveToTrash
          ? l10n.cleanActionLabelTrash
          : l10n.cleanActionLabelDelete;
      final cmdNote = !cmdResult.succeeded && cmdResult.errorDetail != null
          ? l10n.cleanCmdFailureNote(cmdResult.errorDetail!)
          : '';
      throw Exception(
        l10n.cleanAllSkippedError(action, dirResult.skippedCount, cmdNote),
      );
    }
    final notes = <String>[];
    if (dirResult.skippedCount > 0) {
      notes.add(l10n.cleanSkippedNote(dirResult.skippedCount));
    }
    if (!cmdResult.succeeded &&
        dirResult.deletedCount > 0 &&
        cmdResult.errorDetail != null) {
      notes.add(l10n.cleanCmdWarningNote(cmdResult.errorDetail!));
    }
    return notes.isEmpty
        ? baseMessage
        : l10n.cleanWithNotes(baseMessage, notes.join(l10n.listSeparator));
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
      '/opt/homebrew/sbin',
      '/usr/local/bin',
      '/usr/local/sbin',
      '/usr/bin',
      '/bin',
      '/usr/sbin',
      '/sbin',
      if (homePath.isNotEmpty) p.join(homePath, '.pub-cache/bin'),
      if (homePath.isNotEmpty) p.join(homePath, 'fvm/default/bin'),
      if (homePath.isNotEmpty) p.join(homePath, 'development/flutter/bin'),
      if (homePath.isNotEmpty) p.join(homePath, 'develop/flutter/bin'),
      if (homePath.isNotEmpty) p.join(homePath, 'flutter/bin'),
      if (homePath.isNotEmpty) p.join(homePath, '.rbenv/shims'),
      if (homePath.isNotEmpty) p.join(homePath, '.asdf/shims'),
      if (homePath.isNotEmpty) p.join(homePath, '.local/share/mise/shims'),
      if (homePath.isNotEmpty) p.join(homePath, '.volta/bin'),
    ];
    final mergedPath = {...extraPaths, ...currentPath.split(':')}.join(':');

    return _processRunner(
      executable,
      arguments,
      environment: {
        ...Platform.environment,
        'PATH': mergedPath,
      },
    );
  }
}
