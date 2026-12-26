import 'package:build_flush/l10n/app_localizations.dart';
import 'package:build_flush/l10n/l10n_helper.dart';
import 'package:build_flush/main.dart';
import 'package:build_flush/models/app_settings.dart';
import 'package:build_flush/models/cache_item.dart';
import 'package:build_flush/services/cache_cleaner_service.dart';
import 'package:build_flush/services/settings_service.dart';
import 'package:material_ui/material_ui.dart';

/// スクリーンショット撮影用のデモ起動エントリポイント
///
/// 実行方法:
///   flutter run -d macos -t tool/demo_main.dart
///
/// 実ファイル・実ディレクトリには一切触れず、メモリ上のダミーデータのみを表示します。
void main() {
  runApp(
    BuildFlushApp(
      service: _DemoCacheCleanerService(),
      settingsService: _InMemorySettingsService(),
      selectRecommendedOnInitialScan: true,
      relocalizeItemsOnLocaleChange: true,
    ),
  );
}

class _InMemorySettingsService extends SettingsService {
  _InMemorySettingsService() : super(filePath: '/dev/null');

  AppSettings _settings = const AppSettings(
    projectsRootPaths: ['/Users/developer/Projects'],
    keepLatestCount: 1,
    moveToTrash: false,
  );

  @override
  Future<AppSettings> load() async => _settings;

  @override
  Future<void> save(AppSettings settings) async {
    _settings = settings;
  }
}

class _DemoCacheCleanerService extends CacheCleanerService {
  _DemoCacheCleanerService()
      : super(
          homePath: _demoHome,
          androidSdkPath: _demoAndroidSdk,
        );

  static const String _demoHome = '/Users/developer';
  static const String _demoAndroidSdk = '/Users/developer/Library/Android/sdk';
  static const int _mb = 1024 * 1024;
  static const int _gb = 1024 * _mb;

  static int _gbVal(double value) => (value * _gb).round();
  static int _mbVal(int value) => value * _mb;

  final Set<CacheCategoryType> _cleanedTypes = {};
  int _freedBytes = 0;

  @override
  List<String> get defaultProjectsRoots => const ['/Users/developer/Projects'];

  @override
  Future<DiskSpaceInfo?> fetchDiskSpaceInfo() async {
    const total = 512 * _gb;
    final available = (118 * _gb + _freedBytes).clamp(0, total);
    return DiskSpaceInfo(totalBytes: total, availableBytes: available);
  }

  @override
  Future<Set<RunningDevTool>> detectRunningDevTools() async {
    return const {RunningDevTool.xcode};
  }

  @override
  Future<ScanResult> scanItem(
    CacheItem item, {
    int keepLatestCount = 1,
    AppLocalizations? l10n,
  }) async {
    final t = l10n ?? defaultFallbackL10n();
    if (_cleanedTypes.contains(item.type)) {
      return ScanResult(
        sizeBytes: 0,
        exists: true,
        statusMessage: t.statusClean,
      );
    }

    final sep = t.listSeparator;
    switch (item.type) {
      // 推奨・再生成なし（初期状態で自動選択される）
      case CacheCategoryType.iosDeviceSupport:
        final paths = {
          '$_demoHome/Library/Developer/Xcode/iOS DeviceSupport/18.0 (22A3354)':
              _gbVal(4.1),
          '$_demoHome/Library/Developer/Xcode/iOS DeviceSupport/17.5 (21F79)':
              _gbVal(3.8),
          '$_demoHome/Library/Developer/Xcode/iOS DeviceSupport/17.2 (21C62)':
              _gbVal(3.5),
        };
        return ScanResult(
          sizeBytes: _gbVal(11.4),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage: t.statusLatestProtectedOlderFound('18.2', paths.length),
        );

      case CacheCategoryType.iosUnavailableSimulators:
        final paths = {
          '$_demoHome/Library/Developer/CoreSimulator/Caches/dyld/24C101/21F79':
              _gbVal(1.3),
          '$_demoHome/Library/Developer/CoreSimulator/Caches/dyld/24C101/21C62':
              _gbVal(1.2),
        };
        return ScanResult(
          sizeBytes: _gbVal(4.6),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          overlappingBytesByType: {
            CacheCategoryType.iosSimulators: _gbVal(2.1),
          },
          statusMessage: t.statusDetectedJoined(
            [
              t.statusUnavailableCount(4),
              t.statusOlderDyldCount(2),
            ].join(sep),
          ),
        );

      case CacheCategoryType.gradleWrapperDists:
        final paths = {
          '$_demoHome/.gradle/wrapper/dists/gradle-8.9-all': _mbVal(720),
          '$_demoHome/.gradle/wrapper/dists/gradle-8.7-all': _mbVal(640),
          '$_demoHome/.gradle/wrapper/dists/gradle-8.4-bin': _mbVal(585),
        };
        return ScanResult(
          sizeBytes: _gbVal(1.9),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage:
              t.statusLatestProtectedOlderFound('8.11.1', paths.length),
        );

      case CacheCategoryType.gradleDaemonLogs:
        final paths = {
          '$_demoHome/.gradle/daemon/8.9': _mbVal(260),
          '$_demoHome/.gradle/daemon/8.7': _mbVal(220),
        };
        return ScanResult(
          sizeBytes: _mbVal(480),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage:
              t.statusLatestProtectedOlderFound('8.11.1', paths.length),
        );

      case CacheCategoryType.androidStudioCache:
        final paths = {
          '$_demoHome/Library/Caches/Google/AndroidStudio2024.2': _gbVal(1.8),
          '$_demoHome/Library/Caches/Google/AndroidStudio2024.1': _gbVal(1.0),
        };
        return ScanResult(
          sizeBytes: _gbVal(2.8),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage: t.statusLatestProtectedOlderFound(
            'AndroidStudio2024.3',
            paths.length,
          ),
        );

      case CacheCategoryType.xcodeDocumentationCache:
        final paths = {
          '$_demoHome/Library/Caches/com.apple.dt.XCode/DocumentationCache/16.0':
              _mbVal(910),
          '$_demoHome/Library/Caches/com.apple.dt.XCode/DocumentationCache/15.4':
              _mbVal(728),
        };
        return ScanResult(
          sizeBytes: _gbVal(1.6),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage: t.statusLatestProtectedOlderFound('16.2', paths.length),
        );

      case CacheCategoryType.xcodeLogs:
        final paths = {
          '$_demoHome/Library/Developer/Xcode/iOS Device Logs': _mbVal(490),
          '$_demoHome/Library/Logs/CoreSimulator': _mbVal(350),
        };
        return ScanResult(
          sizeBytes: _mbVal(840),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage: t.statusDetectedJoined(
            '~/Library/Developer/Xcode/iOS Device Logs, ~/Library/Logs/CoreSimulator',
          ),
        );

      case CacheCategoryType.homebrewCache:
        return ScanResult(
          sizeBytes: _gbVal(2.4),
          exists: true,
        );

      // 次回ビルド時のみ再生成
      case CacheCategoryType.xcodeDerivedData:
        return ScanResult(
          sizeBytes: _gbVal(14.8),
          exists: true,
        );

      case CacheCategoryType.xcodePreviews:
        return ScanResult(
          sizeBytes: _gbVal(3.2),
          exists: true,
        );

      case CacheCategoryType.androidBuildCache:
        return ScanResult(
          sizeBytes: _gbVal(1.1),
          exists: true,
        );

      case CacheCategoryType.flutterDartToolBuild:
        final paths = {
          '$_demoHome/Projects/shop_app/.dart_tool/build': _mbVal(540),
          '$_demoHome/Projects/weather_app/.dart_tool/build': _mbVal(380),
        };
        return ScanResult(
          sizeBytes: _mbVal(920),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage:
              t.statusProjectSubdirsFound(paths.length, '.dart_tool/build/'),
        );

      case CacheCategoryType.flutterAndroidGradleDirs:
        final paths = {
          '$_demoHome/Projects/shop_app/android/.gradle': _gbVal(1.4),
          '$_demoHome/Projects/weather_app/android/.gradle': _gbVal(1.0),
        };
        return ScanResult(
          sizeBytes: _gbVal(2.4),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage:
              t.statusProjectSubdirsFound(paths.length, 'android/.gradle/'),
        );

      // パッケージ再取得が発生
      case CacheCategoryType.cocoapods:
        return ScanResult(
          sizeBytes: _gbVal(1.7),
          exists: true,
        );

      case CacheCategoryType.cocoapodsRepos:
        return ScanResult(
          sizeBytes: _mbVal(980),
          exists: true,
        );

      case CacheCategoryType.swiftPackageManager:
        return ScanResult(
          sizeBytes: _gbVal(2.9),
          exists: true,
        );

      case CacheCategoryType.gradle:
        return ScanResult(
          sizeBytes: _gbVal(6.8),
          exists: true,
        );

      case CacheCategoryType.pubCache:
        return ScanResult(
          sizeBytes: _gbVal(2.1),
          exists: true,
        );

      case CacheCategoryType.nodePackageCache:
        final paths = {
          '$_demoHome/.npm/_cacache': _gbVal(1.6),
          '$_demoHome/Library/Caches/Yarn': _gbVal(1.1),
          '$_demoHome/Library/pnpm/store': _mbVal(820),
        };
        return ScanResult(
          sizeBytes: _gbVal(3.5),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage: t.statusDetectedJoined(
            '~/.npm/_cacache, ~/Library/Caches/Yarn, ~/Library/pnpm/store',
          ),
        );

      // 要確認（対象パス・履歴・データ初期化）
      case CacheCategoryType.flutterBuildDirs:
        final paths = {
          '$_demoHome/Projects/shop_app/build': _gbVal(2.1),
          '$_demoHome/Projects/weather_app/build': _gbVal(1.5),
          '$_demoHome/Projects/notes_app/build': _gbVal(1.2),
        };
        return ScanResult(
          sizeBytes: _gbVal(4.8),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage: t.statusProjectSubdirsFound(paths.length, 'build/'),
        );

      case CacheCategoryType.flutterPodsDirs:
        final paths = {
          '$_demoHome/Projects/shop_app/ios/Pods': _gbVal(1.1),
          '$_demoHome/Projects/weather_app/ios/Pods': _mbVal(715),
        };
        return ScanResult(
          sizeBytes: _gbVal(1.8),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage: t.statusProjectSubdirsFound(paths.length, 'Pods/'),
        );

      case CacheCategoryType.fvmVersions:
        final paths = {
          '$_demoHome/fvm/versions/3.27.4': _gbVal(2.0),
          '$_demoHome/fvm/versions/3.24.5': _gbVal(1.9),
        };
        return ScanResult(
          sizeBytes: _gbVal(3.9),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage: t.statusFvmOlderFound('3.29.0, stable', paths.length),
        );

      case CacheCategoryType.xcodeArchives:
        final paths = {
          '$_demoHome/Library/Developer/Xcode/Archives/2026-10-12/ShopApp.xcarchive':
              _gbVal(2.9),
          '$_demoHome/Library/Developer/Xcode/Archives/2026-08-03/ShopApp.xcarchive':
              _gbVal(2.3),
        };
        return ScanResult(
          sizeBytes: _gbVal(5.2),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage: t.statusLatestProtectedOlderFound(
            'ShopApp 2026-12-01.xcarchive',
            paths.length,
          ),
        );

      case CacheCategoryType.iosSimulatorRuntimes:
        const id1 = 'iOS-17-5-21F79';
        const id2 = 'iOS-17-2-21C62';
        return ScanResult(
          sizeBytes: _gbVal(13.6),
          exists: true,
          discoveredPaths: const [id1, id2],
          discoveredPathLabels: {
            id1: 'iOS 17.5 (21F79) - ${formatBytes(_gbVal(7.1))}',
            id2: 'iOS 17.2 (21C62) - ${formatBytes(_gbVal(6.5))}',
          },
          discoveredPathSizes: {
            id1: _gbVal(7.1),
            id2: _gbVal(6.5),
          },
          statusMessage: t.statusOldRuntimesDetected(
            t.statusProtectedPrefix('iOS 18.2'),
            2,
          ),
        );

      case CacheCategoryType.iosSimulators:
        return ScanResult(
          sizeBytes: _gbVal(7.4),
          exists: true,
        );

      case CacheCategoryType.androidSdkNdk:
        final paths = {
          '$_demoAndroidSdk/ndk/26.1.10909125': _gbVal(2.9),
        };
        return ScanResult(
          sizeBytes: _gbVal(2.9),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage: t.statusLatestProtectedOlderFound(
            '27.2.12479018',
            paths.length,
          ),
        );

      case CacheCategoryType.androidSdkSystemImages:
        final paths = {
          '$_demoAndroidSdk/system-images/android-33/google_apis/arm64-v8a':
              _gbVal(3.4),
        };
        return ScanResult(
          sizeBytes: _gbVal(3.4),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage: t.statusSystemImagesUnusedFound(1, paths.length),
        );

      case CacheCategoryType.androidAvdCache:
        final paths = {
          '$_demoHome/.android/avd/Pixel_8.avd/snapshots': _mbVal(680),
          '$_demoHome/.android/avd/Pixel_8.avd/cache.img.qcow2': _mbVal(310),
          '$_demoHome/.android/avd/Pixel_7.avd/snapshots': _mbVal(340),
        };
        return ScanResult(
          sizeBytes: _gbVal(1.3),
          exists: true,
          discoveredPaths: paths.keys.toList(),
          discoveredPathSizes: paths,
          statusMessage: t.statusAvdCachesFound(2, paths.length),
        );
    }
  }

  @override
  Future<String> cleanItem(
    CacheItem item, {
    bool moveToTrash = false,
    AppLocalizations? l10n,
  }) async {
    final t = l10n ?? defaultFallbackL10n();
    await Future<void>.delayed(const Duration(milliseconds: 250));
    _cleanedTypes.add(item.type);
    _freedBytes += item.effectiveSizeBytes;
    final actionVerb =
        moveToTrash ? t.actionVerbMovedToTrash : t.actionVerbDeleted;
    return t.cleanCacheFilesDone(actionVerb);
  }
}
