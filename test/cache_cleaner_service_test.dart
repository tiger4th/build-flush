import 'dart:convert';
import 'dart:io';

import 'package:build_flush/l10n/app_localizations_en.dart';
import 'package:build_flush/models/app_settings.dart';
import 'package:build_flush/models/cache_item.dart';
import 'package:build_flush/services/cache_category_catalog.dart';
import 'package:build_flush/services/cache_cleaner_service.dart';
import 'package:build_flush/services/file_system_operations.dart';
import 'package:build_flush/services/settings_service.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void _writeSizedFile(String filePath, int bytes) {
  final file = File(filePath);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(List<int>.filled(bytes, 1));
}

CacheItem _itemByType(CacheCleanerService service, CacheCategoryType type) {
  return service.createInitialItems().firstWhere((e) => e.type == type);
}

void main() {
  late Directory tempHome;
  late String fakeSdkPath;
  late CacheCleanerService service;

  setUp(() {
    tempHome = Directory.systemTemp.createTempSync('build_flush_test_');
    fakeSdkPath = p.join(tempHome.path, 'Library/Android/sdk');
    service = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      isAndroidEmulatorRunning: () async => false,
    );
  });

  tearDown(() {
    if (tempHome.existsSync()) {
      tempHome.deleteSync(recursive: true);
    }
  });

  test('createInitialItems returns 28 items with all new Flutter categories',
      () {
    final items = service.createInitialItems();
    expect(items.length, 28);
    final types = items.map((e) => e.type).toSet();
    expect(
      types,
      containsAll([
        CacheCategoryType.xcodeLogs,
        CacheCategoryType.gradleDaemonLogs,
        CacheCategoryType.androidBuildCache,
        CacheCategoryType.flutterDartToolBuild,
        CacheCategoryType.flutterAndroidGradleDirs,
        CacheCategoryType.iosSimulatorRuntimes,
        CacheCategoryType.androidSdkNdk,
        CacheCategoryType.androidSdkSystemImages,
        CacheCategoryType.androidAvdCache,
        CacheCategoryType.flutterPodsDirs,
      ]),
    );
    expect(types.length, 28);
  });

  test(
      'androidStudioCache protects latest version in both Caches and Logs and removes older versions',
      () async {
    final oldCache =
        p.join(tempHome.path, 'Library/Caches/Google/AndroidStudio2024.1');
    final newCache =
        p.join(tempHome.path, 'Library/Caches/Google/AndroidStudio2025.2');
    final oldLog =
        p.join(tempHome.path, 'Library/Logs/Google/AndroidStudio2024.1');
    final newLog =
        p.join(tempHome.path, 'Library/Logs/Google/AndroidStudio2025.2');

    _writeSizedFile(p.join(oldCache, 'cache.bin'), 2048);
    _writeSizedFile(p.join(newCache, 'cache.bin'), 2048);
    _writeSizedFile(p.join(oldLog, 'idea.log'), 1024);
    _writeSizedFile(p.join(newLog, 'idea.log'), 1024);

    final item = _itemByType(service, CacheCategoryType.androidStudioCache);
    final scan = await service.scanItem(item);

    expect(scan.exists, isTrue);
    expect(scan.discoveredPaths, containsAll([oldCache, oldLog]));
    expect(scan.discoveredPaths, isNot(contains(newCache)));
    expect(scan.discoveredPaths, isNot(contains(newLog)));
    expect(scan.sizeBytes, greaterThan(0));

    await service.cleanItem(item.copyWith(discoveredPaths: scan.discoveredPaths));

    expect(Directory(oldCache).existsSync(), isFalse);
    expect(Directory(oldLog).existsSync(), isFalse);
    expect(Directory(newCache).existsSync(), isTrue);
    expect(Directory(newLog).existsSync(), isTrue);
  });

  test('xcodeLogs scans and deletes contents while keeping parent directories',
      () async {
    final deviceLogs =
        p.join(tempHome.path, 'Library/Developer/Xcode/iOS Device Logs');
    final simLogs = p.join(tempHome.path, 'Library/Logs/CoreSimulator');
    _writeSizedFile(p.join(deviceLogs, 'crash.ips'), 1024);
    _writeSizedFile(p.join(simLogs, 'sim.log'), 2048);

    final item = _itemByType(service, CacheCategoryType.xcodeLogs);
    final scan = await service.scanItem(item);

    expect(scan.exists, isTrue);
    expect(scan.discoveredPaths, containsAll([deviceLogs, simLogs]));
    expect(scan.sizeBytes, greaterThan(0));

    await service.cleanItem(item.copyWith(discoveredPaths: scan.discoveredPaths));

    expect(Directory(deviceLogs).existsSync(), isTrue);
    expect(Directory(simLogs).existsSync(), isTrue);
    expect(Directory(deviceLogs).listSync(), isEmpty);
    expect(Directory(simLogs).listSync(), isEmpty);
  });

  test('gradleDaemonLogs protects latest version and deletes older versions',
      () async {
    final oldDaemon = p.join(tempHome.path, '.gradle/daemon/8.10.2');
    final newDaemon = p.join(tempHome.path, '.gradle/daemon/8.12');
    _writeSizedFile(p.join(oldDaemon, 'daemon.out.log'), 1024);
    _writeSizedFile(p.join(newDaemon, 'daemon.out.log'), 1024);

    final item = _itemByType(service, CacheCategoryType.gradleDaemonLogs);
    final scan = await service.scanItem(item);

    expect(scan.discoveredPaths, [oldDaemon]);
    await service.cleanItem(item.copyWith(discoveredPaths: scan.discoveredPaths));

    expect(Directory(oldDaemon).existsSync(), isFalse);
    expect(Directory(newDaemon).existsSync(), isTrue);
  });

  test('androidBuildCache clears cache dirs and preserves debug.keystore',
      () async {
    final cacheDir = p.join(tempHome.path, '.android/cache');
    final buildCacheDir = p.join(tempHome.path, '.android/build-cache');
    final keystore = p.join(tempHome.path, '.android/debug.keystore');
    _writeSizedFile(p.join(cacheDir, 'a.bin'), 1024);
    _writeSizedFile(p.join(buildCacheDir, 'b.bin'), 1024);
    _writeSizedFile(keystore, 512);

    final item = _itemByType(service, CacheCategoryType.androidBuildCache);
    final scan = await service.scanItem(item);

    expect(scan.discoveredPaths, containsAll([cacheDir, buildCacheDir]));
    await service.cleanItem(item.copyWith(discoveredPaths: scan.discoveredPaths));

    expect(Directory(cacheDir).listSync(), isEmpty);
    expect(Directory(buildCacheDir).listSync(), isEmpty);
    expect(File(keystore).existsSync(), isTrue);
  });

  test(
      'project-scoped Flutter categories detect/clean targets and protect package_config.json',
      () async {
    final projectsRoot = p.join(tempHome.path, 'git');
    final appDir = p.join(projectsRoot, 'sample_app');
    _writeSizedFile(p.join(appDir, 'pubspec.yaml'), 64);
    _writeSizedFile(p.join(appDir, 'pubspec.lock'), 64);
    final pkgConfig = p.join(appDir, '.dart_tool/package_config.json');
    _writeSizedFile(pkgConfig, 128);
    final dartToolBuild = p.join(appDir, '.dart_tool/build');
    _writeSizedFile(p.join(dartToolBuild, 'generated.json'), 1024);
    final androidGradle = p.join(appDir, 'android/.gradle');
    _writeSizedFile(p.join(androidGradle, 'cache.bin'), 1024);
    final iosPods = p.join(appDir, 'ios/Pods');
    final macosPods = p.join(appDir, 'macos/Pods');
    _writeSizedFile(p.join(iosPods, 'Manifest.lock'), 1024);
    _writeSizedFile(p.join(macosPods, 'Manifest.lock'), 1024);

    final items =
        service.createInitialItems(customProjectsRoots: [projectsRoot]);

    final dtItem = items
        .firstWhere((e) => e.type == CacheCategoryType.flutterDartToolBuild);
    final dtScan = await service.scanItem(dtItem);
    expect(dtScan.discoveredPaths, [dartToolBuild]);
    await service
        .cleanItem(dtItem.copyWith(discoveredPaths: dtScan.discoveredPaths));
    expect(Directory(dartToolBuild).existsSync(), isFalse);
    expect(File(pkgConfig).existsSync(), isTrue);

    final gradleItem = items.firstWhere(
        (e) => e.type == CacheCategoryType.flutterAndroidGradleDirs);
    final gradleScan = await service.scanItem(gradleItem);
    expect(gradleScan.discoveredPaths, [androidGradle]);
    await service.cleanItem(
        gradleItem.copyWith(discoveredPaths: gradleScan.discoveredPaths));
    expect(Directory(androidGradle).existsSync(), isFalse);

    final podsItem =
        items.firstWhere((e) => e.type == CacheCategoryType.flutterPodsDirs);
    final podsScan = await service.scanItem(podsItem);
    expect(podsScan.discoveredPaths, containsAll([iosPods, macosPods]));
    await service
        .cleanItem(podsItem.copyWith(discoveredPaths: podsScan.discoveredPaths));
    expect(Directory(iosPods).existsSync(), isFalse);
    expect(Directory(macosPods).existsSync(), isFalse);
  });

  test('androidSdkNdk protects latest NDK and removes older versions', () async {
    final oldNdk = p.join(fakeSdkPath, 'ndk/26.1.10909125');
    final newNdk = p.join(fakeSdkPath, 'ndk/27.0.12077973');
    _writeSizedFile(p.join(oldNdk, 'source.properties'), 1024);
    _writeSizedFile(p.join(newNdk, 'source.properties'), 1024);

    final item = _itemByType(service, CacheCategoryType.androidSdkNdk);
    final scan = await service.scanItem(item);

    expect(scan.discoveredPaths, [oldNdk]);
    await service.cleanItem(item.copyWith(discoveredPaths: scan.discoveredPaths));

    expect(Directory(oldNdk).existsSync(), isFalse);
    expect(Directory(newNdk).existsSync(), isTrue);
  });

  test(
      'androidSdkSystemImages protects images referenced by AVD and prunes empty parent dirs',
      () async {
    final usedImage =
        p.join(fakeSdkPath, 'system-images/android-35/google_apis/arm64-v8a');
    final unusedImage =
        p.join(fakeSdkPath, 'system-images/android-33/google_apis/arm64-v8a');
    _writeSizedFile(p.join(usedImage, 'source.properties'), 1024);
    _writeSizedFile(p.join(unusedImage, 'source.properties'), 2048);

    final avdConfig =
        p.join(tempHome.path, '.android/avd/Pixel_Test.avd/config.ini');
    File(avdConfig)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        'image.sysdir.1=system-images/android-35/google_apis/arm64-v8a/\n',
      );

    final item = _itemByType(service, CacheCategoryType.androidSdkSystemImages);
    final scan = await service.scanItem(item);

    expect(scan.discoveredPaths, [unusedImage]);
    expect(scan.statusMessage, contains('使用中 1 件を保護'));

    await service.cleanItem(item.copyWith(discoveredPaths: scan.discoveredPaths));

    expect(Directory(usedImage).existsSync(), isTrue);
    expect(Directory(unusedImage).existsSync(), isFalse);
    // 空になった android-33 ディレクトリも削除され、android-35 と system-images は残る
    expect(
      Directory(p.join(fakeSdkPath, 'system-images/android-33')).existsSync(),
      isFalse,
    );
    expect(
      Directory(p.join(fakeSdkPath, 'system-images')).existsSync(),
      isTrue,
    );
  });

  test(
      'androidAvdCache deletes only snapshots and cache.img* and preserves userdata/config',
      () async {
    final avdDir = p.join(tempHome.path, '.android/avd/Pixel_Test.avd');
    final snapshotsDir = p.join(avdDir, 'snapshots');
    final cacheImg = p.join(avdDir, 'cache.img.qcow2');
    final userdataImg = p.join(avdDir, 'userdata-qemu.img');
    final configIni = p.join(avdDir, 'config.ini');

    _writeSizedFile(p.join(snapshotsDir, 'default_boot/ram.bin'), 2048);
    _writeSizedFile(cacheImg, 1024);
    _writeSizedFile(userdataImg, 4096);
    _writeSizedFile(configIni, 128);

    final item = _itemByType(service, CacheCategoryType.androidAvdCache);
    final scan = await service.scanItem(item);

    expect(scan.discoveredPaths, containsAll([snapshotsDir, cacheImg]));
    expect(scan.discoveredPaths, isNot(contains(userdataImg)));
    expect(scan.discoveredPaths, isNot(contains(configIni)));

    await service.cleanItem(item.copyWith(discoveredPaths: scan.discoveredPaths));

    expect(Directory(snapshotsDir).existsSync(), isFalse);
    expect(File(cacheImg).existsSync(), isFalse);
    expect(File(userdataImg).existsSync(), isTrue);
    expect(File(configIni).existsSync(), isTrue);
  });

  test('androidAvdCache throws and deletes nothing when emulator is running',
      () async {
    final runningService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      isAndroidEmulatorRunning: () async => true,
    );

    final avdDir = p.join(tempHome.path, '.android/avd/Pixel_Test.avd');
    final cacheImg = p.join(avdDir, 'cache.img');
    _writeSizedFile(cacheImg, 1024);

    final item =
        _itemByType(runningService, CacheCategoryType.androidAvdCache);
    final scan = await runningService.scanItem(item);

    expect(scan.discoveredPaths, [cacheImg]);
    await expectLater(
      runningService.cleanItem(item.copyWith(discoveredPaths: scan.discoveredPaths)),
      throwsA(isA<Exception>()),
    );
    expect(File(cacheImg).existsSync(), isTrue);
  });

  test(
      'parseDeletableSimulatorRuntimes protects latest per platform, bundled, and non-deletable runtimes',
      () {
    final sampleJson = jsonEncode({
      'IOS-LATEST': {
        'identifier': 'IOS-LATEST',
        'platformIdentifier': 'com.apple.platform.iphonesimulator',
        'version': '18.2',
        'build': '22C150',
        'kind': 'Disk Image',
        'deletable': true,
        'sizeBytes': 8000000000,
      },
      'IOS-OLD-DELETABLE': {
        'identifier': 'IOS-OLD-DELETABLE',
        'platformIdentifier': 'com.apple.platform.iphonesimulator',
        'version': '17.5',
        'build': '21F79',
        'kind': 'Disk Image',
        'deletable': true,
        'sizeBytes': 7000000000,
      },
      'IOS-OLD-BUNDLED': {
        'identifier': 'IOS-OLD-BUNDLED',
        'platformIdentifier': 'com.apple.platform.iphonesimulator',
        'version': '17.0',
        'build': '21A328',
        'kind': 'Bundled with Xcode',
        'deletable': true,
        'sizeBytes': 6000000000,
      },
      'IOS-OLD-LOCKED': {
        'identifier': 'IOS-OLD-LOCKED',
        'platformIdentifier': 'com.apple.platform.iphonesimulator',
        'version': '16.4',
        'build': '20E247',
        'kind': 'Disk Image',
        'deletable': false,
        'sizeBytes': 5000000000,
      },
      'WATCH-LATEST': {
        'identifier': 'WATCH-LATEST',
        'platformIdentifier': 'com.apple.platform.watchsimulator',
        'version': '11.2',
        'build': '22S99',
        'kind': 'Disk Image',
        'deletable': true,
        'sizeBytes': 3000000000,
      },
    });

    final parsed =
        CacheCleanerService.parseDeletableSimulatorRuntimes(sampleJson);
    expect(parsed.deletableIds, ['IOS-OLD-DELETABLE']);
    expect(parsed.totalBytes, 7000000000);
    expect(parsed.protectedLabels, contains('iphonesimulator 18.2'));
    expect(parsed.protectedLabels, contains('watchsimulator 11.2'));
    expect(
      parsed.deletableLabels['IOS-OLD-DELETABLE'],
      contains('iphonesimulator 17.5 (21F79)'),
    );
  });

  test(
      'parseDeletableSimulatorRuntimes compares build numbers naturally for same version',
      () {
    final sampleJson = jsonEncode({
      'IOS-BUILD-OLD': {
        'identifier': 'IOS-BUILD-OLD',
        'platformIdentifier': 'com.apple.platform.iphonesimulator',
        'version': '17.5',
        'build': '21E247',
        'kind': 'Disk Image',
        'deletable': true,
        'sizeBytes': 5000000000,
      },
      'IOS-BUILD-NEW': {
        'identifier': 'IOS-BUILD-NEW',
        'platformIdentifier': 'com.apple.platform.iphonesimulator',
        'version': '17.5',
        'build': '21F79',
        'kind': 'Disk Image',
        'deletable': true,
        'sizeBytes': 5000000000,
      },
    });

    final parsed =
        CacheCleanerService.parseDeletableSimulatorRuntimes(sampleJson);
    expect(parsed.deletableIds, ['IOS-BUILD-OLD']);
    expect(
      parsed.deletableLabels['IOS-BUILD-OLD'],
      contains('iphonesimulator 17.5 (21E247)'),
    );
  });

  test('compareVersionStrings and compareNatural handle edge cases accurately',
      () {
    expect(
      CacheCleanerService.compareVersionStrings(
        '17.5.1 (21F90)',
        '17.5 (21F79)',
      ),
      greaterThan(0),
    );
    expect(
      CacheCleanerService.compareVersionStrings(
        '17.5 (21F79)',
        '17.5 (21E247)',
      ),
      greaterThan(0),
    );
    expect(
      CacheCleanerService.compareNatural('23F79', '23E247'),
      greaterThan(0),
    );
    expect(
      CacheCleanerService.compareNatural('23F100', '23F79'),
      greaterThan(0),
    );
    expect(
      CacheCleanerService.compareVersionStrings(
        'gradle-8.10-all',
        'gradle-8.10-rc-1-all',
      ),
      greaterThan(0),
    );
    expect(
      CacheCleanerService.compareVersionStrings(
        '3.29.0',
        '3.29.0-0.1.pre',
      ),
      greaterThan(0),
    );
    expect(
      CacheCleanerService.compareVersionStrings(
        '27.0.11902837',
        '27.0.11902837-rc1',
      ),
      greaterThan(0),
    );
  });

  test('iosDeviceSupport protects 17.5.1 (21F90) over 17.5 (21F79)', () async {
    final oldDir = p.join(
      tempHome.path,
      'Library/Developer/Xcode/iOS DeviceSupport/17.5 (21F79)',
    );
    final newDir = p.join(
      tempHome.path,
      'Library/Developer/Xcode/iOS DeviceSupport/17.5.1 (21F90)',
    );
    _writeSizedFile(p.join(oldDir, 'Symbols.bin'), 1024);
    _writeSizedFile(p.join(newDir, 'Symbols.bin'), 1024);

    final item = _itemByType(service, CacheCategoryType.iosDeviceSupport);
    final scan = await service.scanItem(item);

    expect(scan.discoveredPaths, [oldDir]);
    expect(scan.statusMessage, contains('17.5.1 (21F90)'));
  });

  test('fvmVersions protects channel names alongside latest versioned SDK',
      () async {
    final stableDir = p.join(tempHome.path, 'fvm/versions/stable');
    final oldVersionDir = p.join(tempHome.path, 'fvm/versions/3.24.0');
    final newVersionDir = p.join(tempHome.path, 'fvm/versions/3.27.1');
    _writeSizedFile(p.join(stableDir, 'version'), 128);
    _writeSizedFile(p.join(oldVersionDir, 'version'), 1024);
    _writeSizedFile(p.join(newVersionDir, 'version'), 1024);

    final item = _itemByType(service, CacheCategoryType.fvmVersions);
    final scan = await service.scanItem(item);

    expect(scan.discoveredPaths, [oldVersionDir]);
    expect(scan.discoveredPaths, isNot(contains(stableDir)));
    expect(scan.discoveredPaths, isNot(contains(newVersionDir)));
    expect(scan.statusMessage, contains('stable'));
    expect(scan.statusMessage, contains('3.27.1'));
  });

  test('calculateDeduplicatedBytes subtracts overlap only when both present',
      () {
    const gb = 1024 * 1024 * 1024;
    const unavailable = CacheItem(
      type: CacheCategoryType.iosUnavailableSimulators,
      title: '不要なシミュレータ',
      subtitle: '',
      commandOrPathHint: '',
      icon: CupertinoIcons.trash,
      impactLevel: CleanupImpactLevel.recommended,
      sizeBytes: 2 * gb,
      overlappingBytesByType: {
        CacheCategoryType.iosSimulators: 1500 * 1024 * 1024,
      },
    );
    const allSims = CacheItem(
      type: CacheCategoryType.iosSimulators,
      title: '全シミュレータ',
      subtitle: '',
      commandOrPathHint: '',
      icon: CupertinoIcons.device_phone_portrait,
      impactLevel: CleanupImpactLevel.caution,
      sizeBytes: 5 * gb,
    );
    const excessOverlap = CacheItem(
      type: CacheCategoryType.iosUnavailableSimulators,
      title: '過剰重複テスト',
      subtitle: '',
      commandOrPathHint: '',
      icon: CupertinoIcons.trash,
      impactLevel: CleanupImpactLevel.recommended,
      sizeBytes: 1 * gb,
      overlappingBytesByType: {
        CacheCategoryType.iosSimulators: 10 * gb,
      },
    );

    // 両方含まれる場合は重複分 (1500MB) を差し引く
    expect(
      calculateDeduplicatedBytes([unavailable, allSims]),
      7 * gb - 1500 * 1024 * 1024,
    );
    // 片方のみならそのまま
    expect(calculateDeduplicatedBytes([unavailable]), 2 * gb);
    expect(calculateDeduplicatedBytes([allSims]), 5 * gb);
    // 過剰な重複値は対象サイズでクランプされる
    expect(calculateDeduplicatedBytes([excessOverlap, allSims]), 5 * gb);
  });

  test('flutter project discovery skips recursing inside build directories',
      () async {
    final projectsRoot = p.join(tempHome.path, 'git');
    final appDir = p.join(projectsRoot, 'main_app');
    final nestedFakeApp = p.join(appDir, 'build/nested_fake_project');
    _writeSizedFile(p.join(appDir, 'pubspec.yaml'), 64);
    _writeSizedFile(p.join(appDir, 'pubspec.lock'), 64);
    _writeSizedFile(p.join(appDir, 'build/app.out'), 512);
    _writeSizedFile(p.join(nestedFakeApp, 'pubspec.yaml'), 64);
    _writeSizedFile(p.join(nestedFakeApp, 'pubspec.lock'), 64);
    _writeSizedFile(p.join(nestedFakeApp, 'build/nested.out'), 512);

    final items =
        service.createInitialItems(customProjectsRoots: [projectsRoot]);
    final buildItem =
        items.firstWhere((e) => e.type == CacheCategoryType.flutterBuildDirs);
    final scan = await service.scanItem(buildItem);

    expect(scan.discoveredPaths, [p.join(appDir, 'build')]);
    expect(
      scan.discoveredPaths,
      isNot(contains(p.join(nestedFakeApp, 'build'))),
    );
  });

  test('concurrent scans of 4 project-scoped categories share a single walk',
      () async {
    final projectsRoot = p.join(tempHome.path, 'git');
    final appDir = p.join(projectsRoot, 'shared_app');
    _writeSizedFile(p.join(appDir, 'pubspec.yaml'), 64);
    _writeSizedFile(p.join(appDir, 'pubspec.lock'), 64);
    _writeSizedFile(p.join(appDir, 'build/out.bin'), 256);
    _writeSizedFile(p.join(appDir, '.dart_tool/build/gen.dart'), 256);
    _writeSizedFile(p.join(appDir, 'android/.gradle/cache.bin'), 256);
    _writeSizedFile(p.join(appDir, 'ios/Pods/Manifest.lock'), 256);

    final items =
        service.createInitialItems(customProjectsRoots: [projectsRoot]);
    final projectItems = items.where(
      (e) =>
          e.type == CacheCategoryType.flutterBuildDirs ||
          e.type == CacheCategoryType.flutterDartToolBuild ||
          e.type == CacheCategoryType.flutterAndroidGradleDirs ||
          e.type == CacheCategoryType.flutterPodsDirs,
    );

    final results = await Future.wait([
      for (final item in projectItems) service.scanItem(item),
    ]);

    expect(results.every((r) => r.discoveredPaths.isNotEmpty), isTrue);
    expect(service.debugProjectRootsScanCount, 1);

    service.clearProjectRootsCache();
    await service.scanItem(projectItems.first);
    expect(service.debugProjectRootsScanCount, 2);
  });

  test(
      'cleanItem continues deleting remaining paths and throws when one path fails',
      () async {
    final writableDir = p.join(tempHome.path, 'writable_build');
    final lockedParent = p.join(tempHome.path, 'locked_parent');
    final lockedChildDir = p.join(lockedParent, 'protected_build');
    _writeSizedFile(p.join(writableDir, 'ok.bin'), 1024);
    _writeSizedFile(p.join(lockedChildDir, 'locked.bin'), 1024);

    // 親ディレクトリを読み取り専用にして子ディレクトリの削除を失敗させる
    final chmodLock = Process.runSync('chmod', ['555', lockedParent]);
    expect(chmodLock.exitCode, 0);
    addTearDown(() {
      if (Directory(lockedParent).existsSync()) {
        Process.runSync('chmod', ['755', lockedParent]);
      }
      if (Directory(lockedChildDir).existsSync()) {
        Process.runSync('chmod', ['755', lockedChildDir]);
      }
    });

    final item = _itemByType(service, CacheCategoryType.flutterBuildDirs)
        .copyWith(discoveredPaths: [lockedChildDir, writableDir]);

    Object? thrown;
    try {
      await service.cleanItem(item);
    } catch (e) {
      thrown = e;
    }

    // 失敗後も後続の削除可能ディレクトリは削除され、かつ例外が通知される
    expect(Directory(writableDir).existsSync(), isFalse);
    expect(Directory(lockedChildDir).existsSync(), isTrue);
    expect(thrown, isA<Exception>());
    expect(thrown.toString(), contains('一部の削除に失敗しました'));
    expect(thrown.toString(), contains('成功 1 件 / 失敗 1 件'));
  });

  test('SettingsService saves, loads, returns defaults, and clamps values',
      () async {
    final settingsFile = p.join(tempHome.path, 'prefs/settings.json');
    final settingsService = SettingsService(filePath: settingsFile);

    // 未作成時はデフォルト設定
    final initial = await settingsService.load();
    expect(initial.projectsRootPaths, isNull);
    expect(initial.keepLatestCount, 1);
    expect(initial.moveToTrash, isFalse);

    // 保存して再読み込み
    await settingsService.save(
      const AppSettings(
        projectsRootPaths: ['/Users/example/projects'],
        keepLatestCount: 3,
        moveToTrash: true,
      ),
    );
    final loaded = await settingsService.load();
    expect(loaded.projectsRootPaths, ['/Users/example/projects']);
    expect(loaded.keepLatestCount, 3);
    expect(loaded.moveToTrash, isTrue);

    // 範囲外 keepLatestCount のクランプ
    File(settingsFile).writeAsStringSync(
      jsonEncode({'keepLatestCount': 99, 'moveToTrash': false}),
    );
    final clampedHigh = await settingsService.load();
    expect(clampedHigh.keepLatestCount, 5);

    File(settingsFile).writeAsStringSync(
      jsonEncode({'keepLatestCount': 0}),
    );
    final clampedLow = await settingsService.load();
    expect(clampedLow.keepLatestCount, 1);
  });

  test(
      'keepLatestCount=2 protects latest 2 versions and reports discoveredPathSizes',
      () async {
    final ds1 = p.join(
      tempHome.path,
      'Library/Developer/Xcode/iOS DeviceSupport/16.4 (20E247)',
    );
    final ds2 = p.join(
      tempHome.path,
      'Library/Developer/Xcode/iOS DeviceSupport/17.5 (21F79)',
    );
    final ds3 = p.join(
      tempHome.path,
      'Library/Developer/Xcode/iOS DeviceSupport/18.0 (22A3354)',
    );
    _writeSizedFile(p.join(ds1, 'Symbols.bin'), 2048);
    _writeSizedFile(p.join(ds2, 'Symbols.bin'), 1024);
    _writeSizedFile(p.join(ds3, 'Symbols.bin'), 1024);

    final item = _itemByType(service, CacheCategoryType.iosDeviceSupport);
    final scan = await service.scanItem(item, keepLatestCount: 2);

    expect(scan.discoveredPaths, [ds1]);
    expect(scan.discoveredPathSizes[ds1], isNotNull);
    expect(scan.discoveredPathSizes[ds1]!, greaterThan(0));
    expect(scan.statusMessage, contains('18.0 (22A3354)'));
    expect(scan.statusMessage, contains('17.5 (21F79)'));

    final fvmOld = p.join(tempHome.path, 'fvm/versions/3.19.0');
    final fvmMid = p.join(tempHome.path, 'fvm/versions/3.24.0');
    final fvmNew = p.join(tempHome.path, 'fvm/versions/3.27.1');
    _writeSizedFile(p.join(fvmOld, 'version'), 1024);
    _writeSizedFile(p.join(fvmMid, 'version'), 1024);
    _writeSizedFile(p.join(fvmNew, 'version'), 1024);

    final fvmItem = _itemByType(service, CacheCategoryType.fvmVersions);
    final fvmScan = await service.scanItem(fvmItem, keepLatestCount: 2);
    expect(fvmScan.discoveredPaths, [fvmOld]);
    expect(fvmScan.discoveredPathSizes[fvmOld]!, greaterThan(0));
  });

  test(
      'cleanItem with moveToTrash moves targets into trash and resolves name collisions',
      () async {
    final trashDir = p.join(tempHome.path, 'fake_trash');
    final trashService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      trashPath: trashDir,
      isAndroidEmulatorRunning: () async => false,
    );

    final existingInTrash = p.join(trashDir, 'build');
    _writeSizedFile(p.join(existingInTrash, 'previous.bin'), 128);

    final projectBuild = p.join(tempHome.path, 'git/app/build');
    _writeSizedFile(p.join(projectBuild, 'current.bin'), 256);

    final item = _itemByType(trashService, CacheCategoryType.flutterBuildDirs)
        .copyWith(discoveredPaths: [projectBuild]);

    final message = await trashService.cleanItem(item, moveToTrash: true);

    expect(message, contains('ゴミ箱へ移動しました'));
    expect(Directory(projectBuild).existsSync(), isFalse);
    expect(Directory(existingInTrash).existsSync(), isTrue);

    final trashEntries = Directory(trashDir).listSync();
    expect(trashEntries.length, 2);
    expect(
      trashEntries.any(
        (e) => File(p.join(e.path, 'current.bin')).existsSync(),
      ),
      isTrue,
    );
  });

  test('parseRunningDevToolsFromPs detects dev tools accurately', () {
    const samplePs = '''
/usr/sbin/syslogd
/Applications/Xcode.app/Contents/MacOS/Xcode
/Applications/Android Studio.app/Contents/MacOS/studio
/Library/Java/JavaVirtualMachines/temurin-17.jdk/bin/java org.gradle.launcher.daemon.bootstrap.GradleDaemon 8.10
/Users/dev/Library/Android/sdk/emulator/qemu/darwin-aarch64/qemu-system-aarch64 -avd Pixel_8
/Applications/Safari.app/Contents/MacOS/Safari
''';
    final detected = CacheCleanerService.parseRunningDevToolsFromPs(samplePs);
    expect(
      detected,
      equals({
        RunningDevTool.xcode,
        RunningDevTool.androidStudio,
        RunningDevTool.gradleDaemon,
        RunningDevTool.androidEmulator,
      }),
    );

    final empty = CacheCleanerService.parseRunningDevToolsFromPs(
      '/Applications/Safari.app/Contents/MacOS/Safari\n',
    );
    expect(empty, isEmpty);
  });

  test('fetchDiskSpaceInfo parses df -k / output and returns null on failure',
      () async {
    final okService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      processRunner: (executable, arguments, {environment}) async {
        expect(executable, 'df');
        expect(arguments, ['-k', '/']);
        return ProcessResult(
          1,
          0,
          'Filesystem 1024-blocks Used Available Capacity iused ifree %iused Mounted on\n'
              '/dev/disk3s1 488245288 244122644 195298115 56% 123 456 0% /\n',
          '',
        );
      },
    );
    final info = await okService.fetchDiskSpaceInfo();
    expect(info, isNotNull);
    expect(info!.totalBytes, 488245288 * 1024);
    expect(info.availableBytes, 195298115 * 1024);

    final failService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      processRunner: (executable, arguments, {environment}) async {
        return ProcessResult(2, 1, '', 'error');
      },
    );
    expect(await failService.fetchDiskSpaceInfo(), isNull);

    final malformedService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      processRunner: (executable, arguments, {environment}) async {
        return ProcessResult(3, 0, 'invalid output', '');
      },
    );
    expect(await malformedService.fetchDiskSpaceInfo(), isNull);
  });

  test('iosSimulators cleanItem shuts down then erases and throws on failure',
      () async {
    final calls = <String>[];
    final okService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      processRunner: (executable, arguments, {environment}) async {
        calls.add('$executable ${arguments.join(' ')}');
        return ProcessResult(1, 0, '', '');
      },
    );

    final item = _itemByType(okService, CacheCategoryType.iosSimulators);
    await okService.cleanItem(item);
    expect(
      calls,
      ['xcrun simctl shutdown all', 'xcrun simctl erase all'],
    );

    final failService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      processRunner: (executable, arguments, {environment}) async {
        if (arguments.contains('erase')) {
          return ProcessResult(2, 1, '', 'device locked');
        }
        return ProcessResult(1, 0, '', '');
      },
    );
    await expectLater(
      failService.cleanItem(item),
      throwsA(isA<Exception>()),
    );
  });

  test(
      'iosUnavailableSimulators records overlap bytes and throws when cmd fails with zero deletions',
      () async {
    const udid = '11111111-2222-3333-4444-555555555555';
    final devDir = p.join(
      tempHome.path,
      'Library/Developer/CoreSimulator/Devices/$udid',
    );
    _writeSizedFile(p.join(devDir, 'data.bin'), 4096);

    final cachesDir =
        p.join(tempHome.path, 'Library/Developer/CoreSimulator/Caches');
    Directory(cachesDir).createSync(recursive: true);

    final mockService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      processRunner: (executable, arguments, {environment}) async {
        if (executable == 'xcrun' && arguments.contains('list')) {
          return ProcessResult(
            1,
            0,
            '== Devices ==\n    iPhone 14 ($udid) (Shutdown) (unavailable, runtime profile not found)\n',
            '',
          );
        }
        if (executable == 'xcrun' && arguments.contains('delete')) {
          return ProcessResult(2, 1, '', 'simctl unavailable error');
        }
        return ProcessResult(3, 1, '', '');
      },
    );

    final item =
        _itemByType(mockService, CacheCategoryType.iosUnavailableSimulators);
    final scan = await mockService.scanItem(item);
    expect(scan.sizeBytes, 4096);
    expect(
      scan.overlappingBytesByType[CacheCategoryType.iosSimulators],
      4096,
    );

    await expectLater(
      mockService.cleanItem(item.copyWith(discoveredPaths: const [])),
      throwsA(isA<Exception>()),
    );
  });

  test('pubCache cleanItem uses CLI first and falls back to directory deletion',
      () async {
    final pubCacheDir = p.join(tempHome.path, '.pub-cache');
    final sampleFile = p.join(pubCacheDir, 'hosted/pkg.bin');
    _writeSizedFile(sampleFile, 1024);

    final cliOkService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      processRunner: (executable, arguments, {environment}) async {
        expect(executable, 'dart');
        expect(arguments, ['pub', 'cache', 'clean', '-f']);
        return ProcessResult(1, 0, '', '');
      },
    );
    final item = _itemByType(cliOkService, CacheCategoryType.pubCache);
    await cliOkService.cleanItem(item);
    // コマンド成功時は直接ディレクトリ削除にフォールバックしない
    expect(File(sampleFile).existsSync(), isTrue);

    final cliFailService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      processRunner: (executable, arguments, {environment}) async {
        return ProcessResult(2, 1, '', 'dart not found');
      },
    );
    await cliFailService.cleanItem(item);
    // コマンド失敗時はフォールバックで中身が削除される
    expect(Directory(pubCacheDir).listSync(), isEmpty);
  });

  test('detectRunningDevTools parses mocked ps output via ProcessRunner',
      () async {
    final mockService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      processRunner: (executable, arguments, {environment}) async {
        expect(executable, 'ps');
        expect(arguments, ['-eo', 'args']);
        return ProcessResult(
          1,
          0,
          '/Applications/Xcode.app/Contents/MacOS/Xcode\n'
              'java org.gradle.launcher.daemon.bootstrap.GradleDaemon\n',
          '',
        );
      },
    );

    final detected = await mockService.detectRunningDevTools();
    expect(
      detected,
      equals({RunningDevTool.xcode, RunningDevTool.gradleDaemon}),
    );
  });

  test('cache_category_catalog builds commands and related rescans accurately',
      () {
    const home = '/Users/dev';
    const runtimeItem = CacheItem(
      type: CacheCategoryType.iosSimulatorRuntimes,
      title: 'ランタイム',
      subtitle: '',
      commandOrPathHint: '',
      icon: CupertinoIcons.tray_2_fill,
      impactLevel: CleanupImpactLevel.caution,
      discoveredPaths: ['RT-1'],
      discoveredPathLabels: {'RT-1': 'iphonesimulator 17.5 (21F79) - 7.00 GB'},
    );
    expect(
      buildCleanupCommandsForItem(
        runtimeItem,
        homePath: home,
        moveToTrash: false,
      ),
      [
        'xcrun simctl shutdown all',
        '# iphonesimulator 17.5 (21F79) - 7.00 GB',
        'xcrun simctl runtime delete RT-1',
      ],
    );

    const buildItem = CacheItem(
      type: CacheCategoryType.flutterBuildDirs,
      title: 'build',
      subtitle: '',
      commandOrPathHint: '',
      icon: CupertinoIcons.folder,
      impactLevel: CleanupImpactLevel.caution,
      discoveredPaths: ['/Users/dev/git/app/build'],
    );
    expect(
      buildCleanupCommandsForItem(
        buildItem,
        homePath: home,
        moveToTrash: false,
      ),
      ['rm -rf ~/git/app/build'],
    );
    expect(
      buildCleanupCommandsForItem(
        buildItem,
        homePath: home,
        moveToTrash: true,
      ),
      ['mv ~/git/app/build ~/.Trash/'],
    );

    const pubItem = CacheItem(
      type: CacheCategoryType.pubCache,
      title: 'pub',
      subtitle: '',
      commandOrPathHint: '',
      targetPath: '/Users/dev/.pub-cache',
      icon: CupertinoIcons.layers_alt_fill,
      impactLevel: CleanupImpactLevel.redownloadNeeded,
    );
    expect(
      buildCleanupCommandsForItem(
        pubItem,
        homePath: home,
        moveToTrash: false,
      ),
      [
        'dart pub cache clean -f',
        '# コマンド失敗時のフォールバック: rm -rf ~/.pub-cache/*',
      ],
    );

    expect(
      relatedCategoriesToRescan(CacheCategoryType.iosSimulatorRuntimes),
      {
        CacheCategoryType.iosUnavailableSimulators,
        CacheCategoryType.iosSimulators,
      },
    );
  });

  test('SettingsService persists localeCode and ignores invalid values',
      () async {
    final settingsFile = p.join(tempHome.path, 'prefs/locale_settings.json');
    final settingsService = SettingsService(filePath: settingsFile);

    await settingsService.save(const AppSettings(localeCode: 'en'));
    expect((await settingsService.load()).localeCode, 'en');

    await settingsService.save(const AppSettings(localeCode: 'ja'));
    expect((await settingsService.load()).localeCode, 'ja');

    File(settingsFile).writeAsStringSync(
      jsonEncode({'localeCode': 'fr'}),
    );
    expect((await settingsService.load()).localeCode, isNull);
  });

  test('English localization returns English items, scan, and clean messages',
      () async {
    final en = AppLocalizationsEn();
    final items = createInitialCacheItems(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      projectsRoots: [p.join(tempHome.path, 'git')],
      l10n: en,
    );
    expect(items.length, 28);
    expect(
      items
          .firstWhere((e) => e.type == CacheCategoryType.iosDeviceSupport)
          .title,
      'iOS DeviceSupport (Old Symbol Data)',
    );
    expect(
      items
          .firstWhere((e) => e.type == CacheCategoryType.gradleDaemonLogs)
          .title,
      'Gradle Daemon Logs (Old Versions)',
    );

    final missingItem =
        items.firstWhere((e) => e.type == CacheCategoryType.xcodeDerivedData);
    final scanMissing = await service.scanItem(missingItem, l10n: en);
    expect(scanMissing.statusMessage, 'Directory not found');

    final buildDir = p.join(tempHome.path, 'git/en_app/build');
    _writeSizedFile(p.join(buildDir, 'out.bin'), 256);
    final buildItem = items
        .firstWhere((e) => e.type == CacheCategoryType.flutterBuildDirs)
        .copyWith(discoveredPaths: [buildDir]);

    final deleteMsg = await service.cleanItem(buildItem, l10n: en);
    expect(deleteMsg, contains('deleted'));

    final trashDir = p.join(tempHome.path, 'en_trash');
    final trashService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      trashPath: trashDir,
    );
    final buildDir2 = p.join(tempHome.path, 'git/en_app2/build');
    _writeSizedFile(p.join(buildDir2, 'out.bin'), 256);
    final trashMsg = await trashService.cleanItem(
      buildItem.copyWith(discoveredPaths: [buildDir2]),
      moveToTrash: true,
      l10n: en,
    );
    expect(trashMsg, contains('moved to Trash'));
  });

  test(
      'defaultProjectsRoots auto-detects common dev folders and returns empty when none exist',
      () {
    // 定番フォルダが存在しない場合はホーム直下へフォールバックせず空リスト
    expect(service.defaultProjectsRoots, isEmpty);

    final devDir = Directory(p.join(tempHome.path, 'Developer'))..createSync();
    final studioDir = Directory(p.join(tempHome.path, 'StudioProjects'))
      ..createSync();
    final gitDir = Directory(p.join(tempHome.path, 'git'))..createSync();
    Directory(p.join(tempHome.path, 'random_folder')).createSync();

    expect(
      service.defaultProjectsRoots,
      [devDir.path, studioDir.path, gitDir.path],
    );
  });

  test(
      'project-scoped scan aggregates multiple roots, deduplicates overlaps, and handles empty roots',
      () async {
    final rootA = p.join(tempHome.path, 'work');
    final rootB = p.join(tempHome.path, 'personal');
    final nestedRoot = p.join(rootA, 'nested');

    final appA = p.join(rootA, 'app_a');
    final appNested = p.join(nestedRoot, 'app_nested');
    final appB = p.join(rootB, 'app_b');

    for (final app in [appA, appNested, appB]) {
      _writeSizedFile(p.join(app, 'pubspec.yaml'), 64);
      _writeSizedFile(p.join(app, 'pubspec.lock'), 64);
      _writeSizedFile(p.join(app, 'build/out.bin'), 256);
    }

    // 未設定（空リスト）の場合は未設定メッセージを返す
    final emptyItems = service.createInitialItems(customProjectsRoots: const []);
    final emptyBuildItem = emptyItems
        .firstWhere((e) => e.type == CacheCategoryType.flutterBuildDirs);
    expect(emptyBuildItem.targetPath, isNull);
    expect(emptyBuildItem.targetPaths, isEmpty);
    final emptyScan = await service.scanItem(emptyBuildItem);
    expect(emptyScan.exists, isFalse);
    expect(emptyScan.discoveredPaths, isEmpty);
    expect(emptyScan.statusMessage, '対象フォルダが未設定です（設定から追加すると検出できます）');
    expect(emptyScan.statusTone, CacheStatusTone.info);

    // 複数ルート（包含関係あり）でも重複なく 1 回ずつ検出
    final multiItems = service.createInitialItems(
      customProjectsRoots: [rootA, nestedRoot, rootB],
    );
    final multiBuildItem = multiItems
        .firstWhere((e) => e.type == CacheCategoryType.flutterBuildDirs);
    expect(multiBuildItem.targetPaths, [rootA, nestedRoot, rootB]);
    expect(multiBuildItem.commandOrPathHint, contains('（他 2 フォルダ）'));

    final multiScan = await service.scanItem(multiBuildItem);
    expect(multiScan.exists, isTrue);
    expect(multiScan.discoveredPaths.length, 3);
    expect(
      multiScan.discoveredPaths,
      containsAll([
        p.join(appA, 'build'),
        p.join(appNested, 'build'),
        p.join(appB, 'build'),
      ]),
    );
  });

  test('flutter project discovery skips Flutter SDK and fvm directories',
      () async {
    final root = p.join(tempHome.path, 'Developer');
    final realApp = p.join(root, 'real_app');
    _writeSizedFile(p.join(realApp, 'pubspec.yaml'), 64);
    _writeSizedFile(p.join(realApp, 'pubspec.lock'), 64);
    _writeSizedFile(p.join(realApp, 'build/app.out'), 256);

    // Flutter SDK 本体（bin/flutter を持つディレクトリ）配下の example
    final flutterSdk = p.join(root, 'flutter');
    _writeSizedFile(p.join(flutterSdk, 'bin/flutter'), 32);
    final sdkExample = p.join(flutterSdk, 'examples/hello_world');
    _writeSizedFile(p.join(sdkExample, 'pubspec.yaml'), 64);
    _writeSizedFile(p.join(sdkExample, 'pubspec.lock'), 64);
    _writeSizedFile(p.join(sdkExample, 'build/example.out'), 256);

    // fvm 配下のキャッシュ済み SDK
    final fvmExample = p.join(root, 'fvm/versions/stable/examples/demo');
    _writeSizedFile(p.join(fvmExample, 'pubspec.yaml'), 64);
    _writeSizedFile(p.join(fvmExample, 'pubspec.lock'), 64);
    _writeSizedFile(p.join(fvmExample, 'build/fvm.out'), 256);

    final items = service.createInitialItems(customProjectsRoots: [root]);
    final buildItem =
        items.firstWhere((e) => e.type == CacheCategoryType.flutterBuildDirs);
    final scan = await service.scanItem(buildItem);

    expect(scan.discoveredPaths, [p.join(realApp, 'build')]);
    expect(
      scan.discoveredPaths,
      isNot(contains(p.join(sdkExample, 'build'))),
    );
    expect(
      scan.discoveredPaths,
      isNot(contains(p.join(fvmExample, 'build'))),
    );
  });

  test(
      'SettingsService persists multiple and empty projectsRootPaths and migrates legacy key',
      () async {
    final settingsFile = p.join(tempHome.path, 'prefs/roots_settings.json');
    final settingsService = SettingsService(filePath: settingsFile);

    // 複数フォルダ保存（重複・末尾スラッシュ正規化）
    await settingsService.save(
      const AppSettings(
        projectsRootPaths: [
          '/Users/example/work/',
          '/Users/example/personal',
          '/Users/example/work',
        ],
      ),
    );
    final loadedMulti = await settingsService.load();
    expect(
      loadedMulti.projectsRootPaths,
      ['/Users/example/work', '/Users/example/personal'],
    );

    // 明示的な空リスト [] は null（自動検出）ではなく [] として保持
    await settingsService.save(const AppSettings(projectsRootPaths: []));
    final loadedEmpty = await settingsService.load();
    expect(loadedEmpty.projectsRootPaths, isNotNull);
    expect(loadedEmpty.projectsRootPaths, isEmpty);

    // 旧キー projectsRootPath からの後方互換マイグレーション
    File(settingsFile).writeAsStringSync(
      jsonEncode({
        'projectsRootPath': '/Users/example/legacy/',
        'keepLatestCount': 2,
      }),
    );
    final migrated = await settingsService.load();
    expect(migrated.projectsRootPaths, ['/Users/example/legacy']);
    expect(migrated.keepLatestCount, 2);
  });

  test('ScanResult sets statusTone appropriately for neutral vs warning states',
      () async {
    // 存在しないフォルダ指定時は warning
    final missingRoot = p.join(tempHome.path, 'does_not_exist');
    final missingItems =
        service.createInitialItems(customProjectsRoots: [missingRoot]);
    final missingBuild = missingItems
        .firstWhere((e) => e.type == CacheCategoryType.flutterBuildDirs);
    final missingScan = await service.scanItem(missingBuild);
    expect(missingScan.statusTone, CacheStatusTone.warning);

    // 通常のクリーンな状態（空ディレクトリ）は neutral
    final cleanDir = p.join(tempHome.path, 'clean_derived');
    Directory(cleanDir).createSync(recursive: true);
    final derivedItem =
        _itemByType(service, CacheCategoryType.xcodeDerivedData)
            .copyWith(targetPath: cleanDir);
    final cleanScan = await service.scanItem(derivedItem);
    expect(cleanScan.statusMessage, 'クリーンな状態です');
    expect(cleanScan.statusTone, CacheStatusTone.neutral);
  });

  test('SettingsService persists themeModeCode and ignores invalid values',
      () async {
    final settingsFile = p.join(tempHome.path, 'prefs/theme_settings.json');
    final settingsService = SettingsService(filePath: settingsFile);

    await settingsService.save(const AppSettings(themeModeCode: 'dark'));
    expect((await settingsService.load()).themeModeCode, 'dark');

    await settingsService.save(const AppSettings(themeModeCode: 'light'));
    expect((await settingsService.load()).themeModeCode, 'light');

    File(settingsFile).writeAsStringSync(
      jsonEncode({'themeModeCode': 'sepia'}),
    );
    expect((await settingsService.load()).themeModeCode, isNull);
  });

  test('all 28 categories map to expected ecosystems', () {
    final counts = <CacheEcosystem, int>{};
    for (final type in CacheCategoryType.values) {
      counts.update(type.ecosystem, (v) => v + 1, ifAbsent: () => 1);
    }

    expect(CacheCategoryType.values.length, 28);
    expect(counts[CacheEcosystem.xcode], 12);
    expect(counts[CacheEcosystem.android], 8);
    expect(counts[CacheEcosystem.flutter], 6);
    expect(counts[CacheEcosystem.cliTools], 2);

    expect(CacheCategoryType.xcodeDerivedData.ecosystem, CacheEcosystem.xcode);
    expect(CacheCategoryType.androidAvdCache.ecosystem, CacheEcosystem.android);
    expect(CacheCategoryType.flutterBuildDirs.ecosystem, CacheEcosystem.flutter);
    expect(CacheCategoryType.homebrewCache.ecosystem, CacheEcosystem.cliTools);
  });

  test('cleanItem passes expanded GUI PATH entries to processRunner',
      () async {
    String? capturedPath;
    final pathService = CacheCleanerService(
      homePath: tempHome.path,
      androidSdkPath: fakeSdkPath,
      processRunner: (executable, arguments, {environment}) async {
        capturedPath = environment?['PATH'];
        return ProcessResult(0, 0, '', '');
      },
    );

    final brewCacheDir = p.join(tempHome.path, 'Library/Caches/Homebrew');
    Directory(brewCacheDir).createSync(recursive: true);
    final brewItem = _itemByType(pathService, CacheCategoryType.homebrewCache)
        .copyWith(targetPath: brewCacheDir);

    await pathService.cleanItem(brewItem);

    expect(capturedPath, isNotNull);
    final pathEntries = capturedPath!.split(':').toSet();
    expect(pathEntries, contains('/opt/homebrew/sbin'));
    expect(pathEntries, contains('/usr/local/sbin'));
    expect(pathEntries, contains(p.join(tempHome.path, 'develop/flutter/bin')));
    expect(pathEntries, contains(p.join(tempHome.path, '.rbenv/shims')));
    expect(pathEntries, contains(p.join(tempHome.path, '.asdf/shims')));
    expect(
      pathEntries,
      contains(p.join(tempHome.path, '.local/share/mise/shims')),
    );
    expect(pathEntries, contains(p.join(tempHome.path, '.volta/bin')));
  });

  test('copyAndDeleteEntitySync copies nested dir/symlink and file then deletes source',
      () {
    final srcDir = Directory(p.join(tempHome.path, 'src_dir'));
    final nestedFile = File(p.join(srcDir.path, 'sub/data.txt'));
    nestedFile.parent.createSync(recursive: true);
    nestedFile.writeAsStringSync('hello');

    final srcLink = Link(p.join(srcDir.path, 'sub/link.txt'));
    srcLink.createSync('data.txt');

    final destDir = p.join(tempHome.path, 'dest_dir');
    copyAndDeleteEntitySync(srcDir, destDir);

    expect(srcDir.existsSync(), isFalse);
    final copiedFile = File(p.join(destDir, 'sub/data.txt'));
    expect(copiedFile.existsSync(), isTrue);
    expect(copiedFile.readAsStringSync(), 'hello');
    final copiedLink = Link(p.join(destDir, 'sub/link.txt'));
    expect(
      FileSystemEntity.typeSync(copiedLink.path, followLinks: false),
      FileSystemEntityType.link,
    );
    expect(copiedLink.targetSync(), 'data.txt');

    final srcFile = File(p.join(tempHome.path, 'single.txt'));
    srcFile.writeAsStringSync('world');
    final destFile = p.join(tempHome.path, 'dest_single.txt');
    copyAndDeleteEntitySync(srcFile, destFile);

    expect(srcFile.existsSync(), isFalse);
    expect(File(destFile).existsSync(), isTrue);
    expect(File(destFile).readAsStringSync(), 'world');
  });

  test(
      'buildSingleCleanConfirmMessage distinguishes direct delete and trash for unavailable simulators',
      () {
    const item = CacheItem(
      type: CacheCategoryType.iosUnavailableSimulators,
      title: '不要な iOS シミュレータ・古い dyld キャッシュ削除',
      subtitle: '',
      commandOrPathHint: '',
      icon: CupertinoIcons.trash_slash_fill,
      impactLevel: CleanupImpactLevel.recommended,
      sizeBytes: 2 * 1024 * 1024 * 1024,
      exists: true,
    );

    final trashMsgJa = buildSingleCleanConfirmMessage(
      item,
      keepLatestCount: 1,
      moveToTrash: true,
    );
    expect(
      trashMsgJa,
      '不要なシミュレータを直接削除し、古い dyld 共有キャッシュをゴミ箱へ移動します（削減見込み: 2.00 GB）:',
    );

    final deleteMsgJa = buildSingleCleanConfirmMessage(
      item,
      keepLatestCount: 1,
      moveToTrash: false,
    );
    expect(
      deleteMsgJa,
      '不要なシミュレータと古い dyld 共有キャッシュを削除します（削減見込み: 2.00 GB）:',
    );

    final en = AppLocalizationsEn();
    final trashMsgEn = buildSingleCleanConfirmMessage(
      item,
      keepLatestCount: 1,
      moveToTrash: true,
      l10n: en,
    );
    expect(
      trashMsgEn,
      'Unavailable simulators will be deleted directly and old dyld shared caches will be moved to Trash (estimated savings: 2.00 GB):',
    );
  });
}
