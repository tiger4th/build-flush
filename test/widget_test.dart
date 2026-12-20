import 'package:build_flush/main.dart';
import 'package:build_flush/models/cache_item.dart';
import 'package:build_flush/screens/dashboard_screen.dart';
import 'package:build_flush/services/cache_cleaner_service.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeCacheCleanerService extends CacheCleanerService {
  _FakeCacheCleanerService({
    required this.scanResults,
    this.onClean,
  });

  final Map<CacheCategoryType, ScanResult> scanResults;
  final Future<String> Function(CacheItem item)? onClean;
  final List<CacheCategoryType> scanHistory = [];

  @override
  Future<DiskSpaceInfo?> fetchDiskSpaceInfo() async {
    return const DiskSpaceInfo(
      totalBytes: 500 * 1024 * 1024 * 1024,
      availableBytes: 200 * 1024 * 1024 * 1024,
    );
  }

  @override
  List<CacheItem> createInitialItems({String? customProjectsRoot}) {
    return const [
      CacheItem(
        type: CacheCategoryType.iosUnavailableSimulators,
        title: '不要な iOS シミュレータ・古い dyld キャッシュ削除',
        subtitle: 'テスト用シミュレータキャッシュ',
        commandOrPathHint: 'xcrun simctl delete unavailable',
        icon: CupertinoIcons.trash_slash_fill,
        impactLevel: CleanupImpactLevel.recommended,
      ),
      CacheItem(
        type: CacheCategoryType.iosSimulators,
        title: 'iOS シミュレータのキャッシュ・データ',
        subtitle: 'テスト用全シミュレータデータ',
        commandOrPathHint: 'xcrun simctl erase all',
        icon: CupertinoIcons.device_phone_portrait,
        impactLevel: CleanupImpactLevel.caution,
      ),
      CacheItem(
        type: CacheCategoryType.homebrewCache,
        title: 'Homebrew キャッシュ',
        subtitle: 'テスト用 Homebrew キャッシュ',
        commandOrPathHint: 'brew cleanup -s',
        icon: CupertinoIcons.bag_fill,
        impactLevel: CleanupImpactLevel.recommended,
      ),
    ];
  }

  @override
  Future<ScanResult> scanItem(CacheItem item) async {
    scanHistory.add(item.type);
    return scanResults[item.type] ??
        const ScanResult(sizeBytes: 0, exists: false);
  }

  @override
  Future<String> cleanItem(CacheItem item) async {
    if (onClean != null) {
      return onClean!(item);
    }
    return 'クリーンアップ完了';
  }
}

void main() {
  test('formatBytes formats sizes into readable units', () {
    expect(formatBytes(0), '0 MB');
    expect(formatBytes(512 * 1024), '512 KB');
    expect(formatBytes(15 * 1024 * 1024), '15.0 MB');
    expect(formatBytes(2 * 1024 * 1024 * 1024), '2.00 GB');
  });

  testWidgets('Dashboard renders header, cache items, and footer',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const BuildFlushApp(autoScanOnInit: false));

    expect(find.text('BuildFlush'), findsOneWidget);
    expect(find.text('クリーンアップ対象項目 (28)'), findsOneWidget);
    expect(find.text('iOS DeviceSupport（古い実機シンボルデータ）'), findsOneWidget);
    expect(find.text('Gradle Daemon ログ（古いバージョン）'), findsOneWidget);
    expect(find.text('推奨項目のみ選択'), findsOneWidget);
    expect(find.text('🚀 選択した項目を一括クリーンアップ'), findsOneWidget);
  });

  testWidgets(
      'Cleaning iosUnavailableSimulators rescans iosSimulators without rescanning unrelated items',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const gb = 1024 * 1024 * 1024;
    late _FakeCacheCleanerService service;
    service = _FakeCacheCleanerService(
      scanResults: {
        CacheCategoryType.iosUnavailableSimulators: const ScanResult(
          sizeBytes: 2 * gb,
          exists: true,
        ),
        CacheCategoryType.iosSimulators: const ScanResult(
          sizeBytes: 5 * gb,
          exists: true,
        ),
        CacheCategoryType.homebrewCache: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
        ),
      },
      onClean: (item) async {
        service.scanResults[CacheCategoryType.iosUnavailableSimulators] =
            const ScanResult(sizeBytes: 0, exists: true);
        service.scanResults[CacheCategoryType.iosSimulators] =
            const ScanResult(sizeBytes: 3 * gb, exists: true);
        return '不要なシミュレータと古い dyld キャッシュを削除しました（最新は保護）';
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('5.00 GB'), findsOneWidget);
    service.scanHistory.clear();

    await tester.tap(find.text('削除').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('削除する'));
    await tester.pumpAndSettle();

    expect(
      service.scanHistory,
      containsAll([
        CacheCategoryType.iosUnavailableSimulators,
        CacheCategoryType.iosSimulators,
      ]),
    );
    expect(
      service.scanHistory,
      isNot(contains(CacheCategoryType.homebrewCache)),
    );
    expect(find.text('3.00 GB'), findsOneWidget);
    expect(find.text('5.00 GB'), findsNothing);
    expect(find.text('0 MB'), findsOneWidget);
    expect(
      find.text('不要なシミュレータと古い dyld キャッシュを削除しました（最新は保護）'),
      findsOneWidget,
    );
    expect(find.textContaining('クリーンアップが完了しました'), findsOneWidget);
  });

  testWidgets('Rescans item and clears cleaning status when cleanItem throws',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const mb = 1024 * 1024;
    const gb = 1024 * mb;
    late _FakeCacheCleanerService service;
    service = _FakeCacheCleanerService(
      scanResults: {
        CacheCategoryType.iosUnavailableSimulators: const ScanResult(
          sizeBytes: 0,
          exists: true,
        ),
        CacheCategoryType.iosSimulators: const ScanResult(
          sizeBytes: 0,
          exists: true,
        ),
        CacheCategoryType.homebrewCache: const ScanResult(
          sizeBytes: 2 * gb,
          exists: true,
        ),
      },
      onClean: (item) async {
        service.scanResults[CacheCategoryType.homebrewCache] = const ScanResult(
          sizeBytes: 500 * mb,
          exists: true,
          statusMessage: '一部ファイルが残存しています',
        );
        throw Exception('削除エラーが発生しました');
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('2.00 GB'), findsOneWidget);
    service.scanHistory.clear();

    await tester.tap(find.text('削除').at(2));
    await tester.pumpAndSettle();

    await tester.tap(find.text('削除する'));
    await tester.pumpAndSettle();

    expect(service.scanHistory, [CacheCategoryType.homebrewCache]);
    expect(find.text('500.0 MB'), findsOneWidget);
    expect(find.text('クリーンアップ中...'), findsNothing);
    expect(find.text('一部ファイルが残存しています'), findsOneWidget);
    expect(find.textContaining('削除エラーが発生しました'), findsOneWidget);
    expect(find.textContaining('クリーンアップが完了しました'), findsNothing);
    expect(find.textContaining('クリーンアップに失敗しました'), findsOneWidget);
  });

  testWidgets('Shows warning banner when batch clean partially fails',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const gb = 1024 * 1024 * 1024;
    late _FakeCacheCleanerService service;
    service = _FakeCacheCleanerService(
      scanResults: {
        CacheCategoryType.iosUnavailableSimulators: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
        ),
        CacheCategoryType.iosSimulators: const ScanResult(
          sizeBytes: 0,
          exists: true,
        ),
        CacheCategoryType.homebrewCache: const ScanResult(
          sizeBytes: 2 * gb,
          exists: true,
        ),
      },
      onClean: (item) async {
        if (item.type == CacheCategoryType.homebrewCache) {
          throw Exception('権限エラー');
        }
        service.scanResults[item.type] =
            const ScanResult(sizeBytes: 0, exists: true);
        return '削除完了';
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('推奨項目のみ選択'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('🚀 選択した項目を一括クリーンアップ'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('一括クリーンアップを実行'));
    await tester.pumpAndSettle();

    expect(find.textContaining('一部のクリーンアップでエラーが発生しました'), findsOneWidget);
    expect(find.textContaining('成功 1 件 / 失敗 1 件'), findsOneWidget);
    expect(find.textContaining('クリーンアップが完了しました'), findsNothing);
  });

  testWidgets('Deduplicates overlapping simulator sizes in header and footer',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const mb = 1024 * 1024;
    const gb = 1024 * mb;
    final service = _FakeCacheCleanerService(
      scanResults: {
        CacheCategoryType.iosUnavailableSimulators: const ScanResult(
          sizeBytes: 2 * gb,
          exists: true,
          overlappingBytesByType: {
            CacheCategoryType.iosSimulators: 1536 * mb,
          },
        ),
        CacheCategoryType.iosSimulators: const ScanResult(
          sizeBytes: 5 * gb,
          exists: true,
        ),
        CacheCategoryType.homebrewCache: const ScanResult(
          sizeBytes: 0,
          exists: true,
        ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle();

    // 合計は 2 GB + 5 GB - 1.5 GB = 5.50 GB
    expect(find.textContaining('対象キャッシュ合計: 5.50 GB'), findsOneWidget);

    // 片方だけ選択した場合は重複を引かない (2.00 GB)
    await tester.tap(find.text('不要な iOS シミュレータ・古い dyld キャッシュ削除'));
    await tester.pumpAndSettle();
    expect(find.text('合計 2.00 GB 削減可能'), findsOneWidget);

    // 両方選択した場合は重複分を差し引く (5.50 GB)
    await tester.tap(find.text('iOS シミュレータのキャッシュ・データ'));
    await tester.pumpAndSettle();
    expect(find.text('合計 5.50 GB 削減可能'), findsOneWidget);
  });

  testWidgets(
      'Confirm dialog for iosSimulatorRuntimes shows labels and hides Finder icon',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const gb = 1024 * 1024 * 1024;
    final runtimeService = _RuntimeFakeCacheCleanerService(
      scanResults: {
        CacheCategoryType.iosSimulatorRuntimes: const ScanResult(
          sizeBytes: 7 * gb,
          exists: true,
          discoveredPaths: ['11111111-2222-3333-4444-555555555555'],
          discoveredPathLabels: {
            '11111111-2222-3333-4444-555555555555':
                'iphonesimulator 17.5 (21F79) - 7.00 GB',
          },
        ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: runtimeService)),
    );
    await tester.pumpAndSettle();

    // ランタイム項目では「Finder で開く」ボタンを表示しない
    expect(find.byIcon(CupertinoIcons.arrow_up_right_square), findsNothing);

    await tester.tap(find.text('削除').first);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('# iphonesimulator 17.5 (21F79) - 7.00 GB'),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        'xcrun simctl runtime delete 11111111-2222-3333-4444-555555555555',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('xcrun simctl shutdown all'), findsOneWidget);
  });

  testWidgets('Confirm dialog for pubCache labels rm command as fallback',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const gb = 1024 * 1024 * 1024;
    final pubService = _PubCacheFakeCacheCleanerService(
      scanResults: {
        CacheCategoryType.pubCache: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
        ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: pubService)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('削除').first);
    await tester.pumpAndSettle();

    final dialog = find.byType(Dialog);
    expect(
      find.descendant(
        of: dialog,
        matching: find.textContaining('dart pub cache clean -f'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: dialog,
        matching: find.textContaining('# コマンド失敗時のフォールバック:'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Limits concurrent scans to at most 5 workers',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = _ConcurrencyTrackingFakeService(itemCount: 12);

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(service.totalScans, 12);
    expect(service.maxConcurrent, greaterThan(1));
    expect(service.maxConcurrent, lessThanOrEqualTo(5));
  });

  testWidgets('Dashboard does not overflow at minimum window size 820x600',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(820, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const gb = 1024 * 1024 * 1024;
    late _FakeCacheCleanerService service;
    service = _FakeCacheCleanerService(
      scanResults: {
        CacheCategoryType.iosUnavailableSimulators: const ScanResult(
          sizeBytes: 2 * gb,
          exists: true,
        ),
        CacheCategoryType.iosSimulators: const ScanResult(
          sizeBytes: 5 * gb,
          exists: true,
        ),
        CacheCategoryType.homebrewCache: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
        ),
      },
      onClean: (item) async {
        service.scanResults[item.type] =
            const ScanResult(sizeBytes: 0, exists: true);
        return '削除完了';
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle();

    // ステータスバナーと「選択中」凡例を同時に表示したフル状態で溢れないことを確認
    await tester.tap(find.text('削除').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('削除する'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('推奨項目のみ選択'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('クリーンアップが完了しました'), findsOneWidget);
    expect(find.textContaining('選択中:'), findsOneWidget);
  });
}

class _ConcurrencyTrackingFakeService extends _FakeCacheCleanerService {
  _ConcurrencyTrackingFakeService({required this.itemCount})
      : super(scanResults: const {});

  final int itemCount;
  int currentConcurrent = 0;
  int maxConcurrent = 0;
  int totalScans = 0;

  @override
  List<CacheItem> createInitialItems({String? customProjectsRoot}) {
    final allTypes = CacheCategoryType.values.take(itemCount).toList();
    return [
      for (int i = 0; i < allTypes.length; i++)
        CacheItem(
          type: allTypes[i],
          title: 'テスト項目 ${i + 1}',
          subtitle: '同時実行数計測用',
          commandOrPathHint: '/tmp/test_$i',
          icon: CupertinoIcons.doc,
          impactLevel: CleanupImpactLevel.recommended,
        ),
    ];
  }

  @override
  Future<ScanResult> scanItem(CacheItem item) async {
    totalScans++;
    currentConcurrent++;
    if (currentConcurrent > maxConcurrent) {
      maxConcurrent = currentConcurrent;
    }
    try {
      await Future<void>.delayed(const Duration(milliseconds: 25));
      return const ScanResult(sizeBytes: 1024 * 1024, exists: true);
    } finally {
      currentConcurrent--;
    }
  }
}

class _PubCacheFakeCacheCleanerService extends _FakeCacheCleanerService {
  _PubCacheFakeCacheCleanerService({required super.scanResults});

  @override
  List<CacheItem> createInitialItems({String? customProjectsRoot}) {
    return const [
      CacheItem(
        type: CacheCategoryType.pubCache,
        title: 'Dart / Flutter パッケージキャッシュ',
        subtitle: 'テスト用 pub cache',
        commandOrPathHint: 'dart pub cache clean -f (~/.pub-cache)',
        targetPath: '/tmp/fake_home/.pub-cache',
        icon: CupertinoIcons.layers_alt_fill,
        impactLevel: CleanupImpactLevel.redownloadNeeded,
      ),
    ];
  }
}

class _RuntimeFakeCacheCleanerService extends _FakeCacheCleanerService {
  _RuntimeFakeCacheCleanerService({required super.scanResults});

  @override
  List<CacheItem> createInitialItems({String? customProjectsRoot}) {
    return const [
      CacheItem(
        type: CacheCategoryType.iosSimulatorRuntimes,
        title: 'iOS シミュレータランタイム（古い OS イメージ）',
        subtitle: 'テスト用ランタイム',
        commandOrPathHint: 'xcrun simctl runtime list / delete',
        icon: CupertinoIcons.tray_2_fill,
        impactLevel: CleanupImpactLevel.caution,
      ),
    ];
  }
}
