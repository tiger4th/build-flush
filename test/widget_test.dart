import 'dart:async';

import 'package:build_flush/l10n/app_localizations.dart';
import 'package:build_flush/main.dart';
import 'package:build_flush/models/app_settings.dart';
import 'package:build_flush/models/cache_item.dart';
import 'package:build_flush/screens/dashboard_screen.dart';
import 'package:build_flush/services/cache_cleaner_service.dart';
import 'package:build_flush/services/settings_service.dart';
import 'package:build_flush/widgets/ecosystem_icon.dart';
import 'package:build_flush/widgets/settings_dialog.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeCacheCleanerService extends CacheCleanerService {
  _FakeCacheCleanerService({
    required this.scanResults,
    this.onClean,
    this.runningTools = const {},
  });

  final Map<CacheCategoryType, ScanResult> scanResults;
  final Future<String> Function(CacheItem item)? onClean;
  final Set<RunningDevTool> runningTools;
  final List<CacheCategoryType> scanHistory = [];

  @override
  Future<Set<RunningDevTool>> detectRunningDevTools() async => runningTools;

  @override
  Future<DiskSpaceInfo?> fetchDiskSpaceInfo() async {
    return const DiskSpaceInfo(
      totalBytes: 500 * 1024 * 1024 * 1024,
      availableBytes: 200 * 1024 * 1024 * 1024,
    );
  }

  @override
  List<CacheItem> createInitialItems({
    List<String>? customProjectsRoots,
    AppLocalizations? l10n,
  }) {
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
  Future<ScanResult> scanItem(
    CacheItem item, {
    int keepLatestCount = 1,
    AppLocalizations? l10n,
  }) async {
    scanHistory.add(item.type);
    return scanResults[item.type] ??
        const ScanResult(sizeBytes: 0, exists: false);
  }

  @override
  Future<String> cleanItem(
    CacheItem item, {
    bool moveToTrash = false,
    AppLocalizations? l10n,
  }) async {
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

    await tester.pumpWidget(
      const BuildFlushApp(
        autoScanOnInit: false,
        locale: Locale('ja'),
      ),
    );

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

  testWidgets('Search, impact filter, hide-zero, and size sort work properly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const gb = 1024 * 1024 * 1024;
    final service = _FakeCacheCleanerService(
      scanResults: {
        CacheCategoryType.iosUnavailableSimulators: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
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

    // 「0 MB を隠す」で 0 MB の Homebrew が隠れる
    await tester.tap(find.text('0 MB を隠す'));
    await tester.pumpAndSettle();
    expect(find.text('Homebrew キャッシュ'), findsNothing);
    expect(find.text('クリーンアップ対象項目 (2 / 3)'), findsOneWidget);

    // 「サイズ順」に切り替えると 5.00 GB の項目が先頭になる
    await tester.tap(find.byKey(const Key('sort_mode_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('サイズ順').last);
    await tester.pumpAndSettle();
    final simTop = tester.getTopLeft(find.text('iOS シミュレータのキャッシュ・データ')).dy;
    final unavailableTop = tester
        .getTopLeft(find.text('不要な iOS シミュレータ・古い dyld キャッシュ削除'))
        .dy;
    expect(simTop, lessThan(unavailableTop));

    // 影響度フィルタ「要確認」
    await tester.tap(find.text('要確認'));
    await tester.pumpAndSettle();
    expect(find.text('iOS シミュレータのキャッシュ・データ'), findsOneWidget);
    expect(
      find.text('不要な iOS シミュレータ・古い dyld キャッシュ削除'),
      findsNothing,
    );

    // 検索フィルタで一致 0 件 → 空状態とリセットボタン
    await tester.enterText(find.byType(TextField), '存在しないキーワード');
    await tester.pumpAndSettle();
    expect(find.text('条件に一致する項目がありません'), findsOneWidget);

    await tester.tap(find.text('フィルタをリセット'));
    await tester.pumpAndSettle();
    expect(find.text('クリーンアップ対象項目 (3)'), findsOneWidget);
    expect(find.text('Homebrew キャッシュ'), findsOneWidget);
  });

  testWidgets('Expanding card allows excluding individual discovered paths',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const gb = 1024 * 1024 * 1024;
    const pathA = '/tmp/builds/app_a/build';
    const pathB = '/tmp/builds/app_b/build';
    final service = _SingleProjectFakeService(
      scanResults: {
        CacheCategoryType.flutterBuildDirs: const ScanResult(
          sizeBytes: 3 * gb,
          exists: true,
          discoveredPaths: [pathA, pathB],
          discoveredPathSizes: {
            pathA: 1 * gb,
            pathB: 2 * gb,
          },
        ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('3.00 GB'), findsOneWidget);
    await tester.tap(find.text('内訳 (2/2)'));
    await tester.pumpAndSettle();

    expect(find.text(pathA), findsOneWidget);
    expect(find.text(pathB), findsOneWidget);

    // pathA（1 GB）のチェックを外すと実効サイズが 2.00 GB になる
    final pathACheckbox = find.descendant(
      of: find.ancestor(of: find.text(pathA), matching: find.byType(Row)).first,
      matching: find.byType(Checkbox),
    );
    await tester.tap(pathACheckbox);
    await tester.pumpAndSettle();

    expect(find.text('内訳 (1/2)'), findsOneWidget);
    expect(find.text('3.00 GB'), findsNothing);
    expect(find.text('2.00 GB'), findsNWidgets(2));

    // 確認ダイアログのコマンド一覧に除外した pathA が含まれない
    await tester.tap(find.text('削除').first);
    await tester.pumpAndSettle();
    final dialog = find.byType(Dialog);
    expect(
      find.descendant(of: dialog, matching: find.textContaining(pathA)),
      findsNothing,
    );
    expect(
      find.descendant(of: dialog, matching: find.textContaining(pathB)),
      findsOneWidget,
    );
  });

  testWidgets('Shows running dev tool warning badge and dialog alert',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const gb = 1024 * 1024 * 1024;
    final service = _FakeCacheCleanerService(
      runningTools: const {RunningDevTool.xcode},
      scanResults: {
        CacheCategoryType.iosUnavailableSimulators: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
        ),
        CacheCategoryType.iosSimulators: const ScanResult(
          sizeBytes: 2 * gb,
          exists: true,
        ),
        CacheCategoryType.homebrewCache: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
        ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Xcode 起動中'), findsWidgets);

    await tester.tap(find.text('削除').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('起動中の開発ツールを検出: Xcode'), findsOneWidget);
  });

  testWidgets('Settings dialog persists moveToTrash and updates confirm button',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settingsService = _InMemorySettingsService();

    const gb = 1024 * 1024 * 1024;
    final service = _SingleProjectFakeService(
      scanResults: {
        CacheCategoryType.flutterBuildDirs: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
          discoveredPaths: ['/tmp/builds/app_a/build'],
        ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          service: service,
          settingsService: settingsService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(CupertinoIcons.slider_horizontal_3));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ゴミ箱へ移動 (~/.Trash)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final saved = await settingsService.load();
    expect(saved.moveToTrash, isTrue);
    expect(find.text('ゴミ箱モード'), findsOneWidget);

    await tester.tap(find.text('削除').first);
    await tester.pumpAndSettle();
    expect(find.text('ゴミ箱へ移動'), findsOneWidget);
    expect(find.textContaining('mv /tmp/builds/app_a/build ~/.Trash/'),
        findsOneWidget);
  });

  testWidgets(
      'Trash mode confirm dialogs distinguish trash-only and CLI direct-delete items',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settingsService = _InMemorySettingsService();
    await settingsService.save(const AppSettings(moveToTrash: true));

    const gb = 1024 * 1024 * 1024;
    final service = _TrashModeMixedFakeService(
      scanResults: {
        CacheCategoryType.flutterBuildDirs: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
          discoveredPaths: ['/tmp/builds/app_a/build'],
        ),
        CacheCategoryType.iosUnavailableSimulators: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
          discoveredPaths: ['/tmp/dyld/old'],
        ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          service: service,
          settingsService: settingsService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. 個別ダイアログ: CLI 直接削除を伴う項目は「クリーンアップを実行」＋注意ボックス＋実態に合う本文
    await tester.tap(find.text('削除').at(1));
    await tester.pumpAndSettle();
    expect(find.text('クリーンアップを実行'), findsOneWidget);
    expect(find.text('ゴミ箱へ移動'), findsNothing);
    expect(
      find.text('※ CLI コマンドによる削除はゴミ箱へ移動されず直接削除されます。'),
      findsOneWidget,
    );
    expect(
      find.text('不要なシミュレータを直接削除し、古い dyld 共有キャッシュをゴミ箱へ移動します（削減見込み: 1.00 GB）:'),
      findsOneWidget,
    );
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();

    // 2. 一括ダイアログ: ゴミ箱移動のみ選択時は「選択項目をゴミ箱へ移動」かつ注記なし
    final checkboxes = find.byType(Checkbox);
    await tester.tap(checkboxes.at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🚀 選択した項目を一括クリーンアップ'));
    await tester.pumpAndSettle();
    expect(find.text('選択項目をゴミ箱へ移動'), findsOneWidget);
    expect(find.text('一括クリーンアップを実行'), findsNothing);
    expect(
      find.text('※ CLI コマンドによる削除はゴミ箱へ移動されず直接削除されます。'),
      findsNothing,
    );
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();

    // 3. 一括ダイアログ: CLI 直接削除が混ざると「一括クリーンアップを実行」＋注記あり
    await tester.tap(checkboxes.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🚀 選択した項目を一括クリーンアップ'));
    await tester.pumpAndSettle();
    expect(find.text('一括クリーンアップを実行'), findsOneWidget);
    expect(find.text('選択項目をゴミ箱へ移動'), findsNothing);
    expect(
      find.text('※ CLI コマンドによる削除はゴミ箱へ移動されず直接削除されます。'),
      findsOneWidget,
    );
  });

  testWidgets('Batch clean shows progress and supports cancellation',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final firstCleanCompleter = Completer<String>();
    final cleanedOrder = <CacheCategoryType>[];
    const gb = 1024 * 1024 * 1024;

    final service = _FakeCacheCleanerService(
      scanResults: {
        CacheCategoryType.iosUnavailableSimulators: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
        ),
        CacheCategoryType.iosSimulators: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
        ),
        CacheCategoryType.homebrewCache: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
        ),
      },
      onClean: (item) async {
        cleanedOrder.add(item.type);
        if (cleanedOrder.length == 1) {
          return firstCleanCompleter.future;
        }
        return '完了';
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('すべて選択'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('🚀 選択した項目を一括クリーンアップ'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('一括クリーンアップを実行'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('クリーンアップ中 (0 / 3)...'), findsOneWidget);
    expect(find.text('中断'), findsOneWidget);

    await tester.tap(find.text('中断'));
    await tester.pump();
    expect(find.text('中断中...'), findsOneWidget);

    firstCleanCompleter.complete('1件目完了');
    await tester.pumpAndSettle();

    expect(cleanedOrder.length, 1);
    expect(find.textContaining('クリーンアップを中断しました'), findsOneWidget);
    expect(find.textContaining('完了 1 件 / 未処理 2 件'), findsOneWidget);
  });

  testWidgets('English locale renders all primary UI in English at 820x600',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(820, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const BuildFlushApp(
        autoScanOnInit: false,
        locale: Locale('en'),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('BuildFlush'), findsOneWidget);
    expect(find.text('Cleanup Targets (28)'), findsOneWidget);
    expect(
      find.text('iOS DeviceSupport (Old Symbol Data)'),
      findsOneWidget,
    );
    expect(find.text('Select Recommended'), findsOneWidget);
    expect(find.text('Select All'), findsOneWidget);
    expect(find.text('🚀 Clean Selected Items'), findsOneWidget);
  });

  testWidgets('Settings dialog switches language between English and Japanese',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settingsService = _InMemorySettingsService();

    await tester.pumpWidget(
      BuildFlushApp(
        autoScanOnInit: false,
        locale: const Locale('ja'),
        settingsService: settingsService,
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('クリーンアップ対象項目 (28)'), findsOneWidget);

    await tester.tap(find.byIcon(CupertinoIcons.slider_horizontal_3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const Key('settings_language_dropdown')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.getTopLeft(find.text('English').last).dy,
      lessThan(tester.getTopLeft(find.text('日本語').last).dy),
    );
    await tester.tap(find.text('English').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('保存'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect((await settingsService.load()).localeCode, 'en');
    expect(find.text('Cleanup Targets (28)'), findsOneWidget);
    expect(find.text('Select Recommended'), findsOneWidget);
    expect(find.text('iOS DeviceSupport (Old Symbol Data)'), findsOneWidget);
  });

  testWidgets(
      'SettingsDialog supports adding, removing, clearing, and auto-detecting project folders',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const home = '/Users/tester';
    const defaultRoots = ['$home/Developer', '$home/git'];
    final pickedQueue = <String>['$home/work', '$home/StudioProjects'];
    AppSettings? savedSettings;

    Future<void> openDialog({
      required AppSettings initial,
      Future<String?> Function()? onPickDirectory,
    }) async {
      savedSettings = null;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  savedSettings = await showDialog<AppSettings>(
                    context: context,
                    builder: (_) => SettingsDialog(
                      initialSettings: initial,
                      defaultProjectsRoots: defaultRoots,
                      homePath: home,
                      onPickDirectory: onPickDirectory,
                    ),
                  );
                },
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();
    }

    // 1. 自動検出モードからフォルダを 2 件追加し、1 件削除して保存
    await openDialog(
      initial: const AppSettings(),
      onPickDirectory: () async => pickedQueue.removeAt(0),
    );
    expect(find.text('~/Developer'), findsOneWidget);
    expect(find.text('~/git'), findsOneWidget);

    await tester.tap(find.text('フォルダを追加'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('フォルダを追加'));
    await tester.pumpAndSettle();
    expect(find.text('~/work'), findsOneWidget);
    expect(find.text('~/StudioProjects'), findsOneWidget);

    await tester.tap(find.byTooltip('このフォルダを削除').first);
    await tester.pumpAndSettle();
    expect(find.text('~/Developer'), findsNothing);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(
      savedSettings?.projectsRootPaths,
      ['$home/git', '$home/work', '$home/StudioProjects'],
    );

    // 2. 全削除すると明示的な空リスト [] を保存する
    await openDialog(
      initial: const AppSettings(projectsRootPaths: ['$home/only']),
    );
    expect(find.text('~/only'), findsOneWidget);
    await tester.tap(find.byTooltip('このフォルダを削除'));
    await tester.pumpAndSettle();
    expect(
      find.text('対象フォルダが未設定です。プロジェクト内キャッシュを検出するにはフォルダを追加してください。'),
      findsOneWidget,
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(savedSettings?.projectsRootPaths, isNotNull);
    expect(savedSettings?.projectsRootPaths, isEmpty);

    // 3. 「自動検出」ボタンを押して保存すると null（自動検出モード）に戻る
    await openDialog(
      initial: const AppSettings(projectsRootPaths: []),
    );
    await tester.tap(find.text('自動検出'));
    await tester.pumpAndSettle();
    expect(find.text('~/Developer'), findsOneWidget);
    expect(find.text('~/git'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(savedSettings?.projectsRootPaths, isNull);
  });

  testWidgets(
      'Status message colors follow statusTone instead of impact accentColor',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const gb = 1024 * 1024 * 1024;
    late _FakeCacheCleanerService service;
    service = _FakeCacheCleanerService(
      scanResults: {
        // 推奨（緑バッジ）でも警告トーンならアンバー
        CacheCategoryType.iosUnavailableSimulators: const ScanResult(
          sizeBytes: 0,
          exists: false,
          statusMessage: 'ランタイム情報を取得できませんでした',
          statusTone: CacheStatusTone.warning,
        ),
        // 要確認（赤バッジ）でも通常メッセージならニュートラルグレー
        CacheCategoryType.iosSimulators: const ScanResult(
          sizeBytes: 0,
          exists: true,
          statusMessage: 'クリーンな状態です',
        ),
        // 削除成功時は緑
        CacheCategoryType.homebrewCache: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
        ),
      },
      onClean: (item) async {
        service.scanResults[item.type] =
            const ScanResult(sizeBytes: 0, exists: true);
        return 'Homebrew キャッシュを削除しました';
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle();

    final cleanText = tester.widget<Text>(find.text('クリーンな状態です'));
    expect(cleanText.style?.color, isNot(const Color(0xFFFF453A)));
    expect(cleanText.style?.color, Colors.black54);

    final warnText = tester.widget<Text>(find.text('ランタイム情報を取得できませんでした'));
    expect(warnText.style?.color, const Color(0xFFFF9F0A));
    expect(warnText.style?.color, isNot(const Color(0xFF30D158)));
    expect(
      find.byIcon(CupertinoIcons.exclamationmark_triangle_fill),
      findsOneWidget,
    );

    await tester.tap(find.text('削除').at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('削除する'));
    await tester.pumpAndSettle();

    final successText = tester.widget<Text>(find.text('Homebrew キャッシュを削除しました'));
    expect(successText.style?.color, const Color(0xFF30D158));
    expect(find.byIcon(CupertinoIcons.checkmark_circle_fill), findsOneWidget);
  });

  testWidgets('Status message info tone renders blue text with info icon',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = _SingleProjectFakeService(
      scanResults: {
        CacheCategoryType.flutterBuildDirs: const ScanResult(
          sizeBytes: 0,
          exists: false,
          statusMessage: '対象フォルダが未設定です（設定から追加すると検出できます）',
          statusTone: CacheStatusTone.info,
        ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle();

    final infoText =
        tester.widget<Text>(find.text('対象フォルダが未設定です（設定から追加すると検出できます）'));
    expect(infoText.style?.color, const Color(0xFF0A84FF));
    expect(find.byIcon(CupertinoIcons.info_circle_fill), findsOneWidget);
  });

  testWidgets(
      'Settings dialog switches between light, dark, and system theme modes',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settingsService = _InMemorySettingsService();

    await tester.pumpWidget(
      BuildFlushApp(
        autoScanOnInit: false,
        locale: const Locale('ja'),
        themeMode: ThemeMode.light,
        settingsService: settingsService,
      ),
    );
    await tester.pump();
    await tester.pump();

    // ヘッダーにクイック切替ボタン（月・太陽アイコン）は置かない
    expect(find.byIcon(CupertinoIcons.moon), findsNothing);
    expect(find.byIcon(CupertinoIcons.sun_max), findsNothing);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );

    // 設定ダイアログからダーク → 保存
    await tester.tap(find.byIcon(CupertinoIcons.slider_horizontal_3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('settings_theme_dropdown')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('ダーク').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('保存'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect((await settingsService.load()).themeModeCode, 'dark');
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    // 設定ダイアログからライト → 保存
    await tester.tap(find.byIcon(CupertinoIcons.slider_horizontal_3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('settings_theme_dropdown')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('ライト').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('保存'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect((await settingsService.load()).themeModeCode, 'light');
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );

    // 設定ダイアログからシステム設定 → null 保存 & ThemeMode.system
    await tester.tap(find.byIcon(CupertinoIcons.slider_horizontal_3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('settings_theme_dropdown')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('システム設定').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('保存'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect((await settingsService.load()).themeModeCode, isNull);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.system,
    );
  });

  testWidgets(
      'Cards show ecosystem labels and filter bar supports ecosystem filtering and sorting',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const gb = 1024 * 1024 * 1024;
    final service = _FakeCacheCleanerService(
      scanResults: {
        CacheCategoryType.iosUnavailableSimulators: const ScanResult(
          sizeBytes: 1 * gb,
          exists: true,
        ),
        CacheCategoryType.iosSimulators: const ScanResult(
          sizeBytes: 2 * gb,
          exists: true,
        ),
        CacheCategoryType.homebrewCache: const ScanResult(
          sizeBytes: 3 * gb,
          exists: true,
        ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle();

    // カード左はエコシステムアイコン + Tooltip のみで、色は影響度カラーを維持
    expect(find.byTooltip('Xcode'), findsNWidgets(2));
    expect(find.byTooltip('CLI'), findsOneWidget);
    expect(find.text('Xcode'), findsNothing);
    expect(find.text('CLI'), findsNothing);
    expect(find.byIcon(Icons.apple), findsNWidgets(2));
    expect(find.byIcon(Icons.terminal), findsOneWidget);
    final appleIcon = tester.widget<Icon>(find.byIcon(Icons.apple).first);
    expect(appleIcon.color, CleanupImpactLevel.recommended.color);
    final simAppleIcon = tester.widget<Icon>(find.byIcon(Icons.apple).last);
    expect(simAppleIcon.color, CleanupImpactLevel.caution.color);
    final cliIcon = tester.widget<Icon>(find.byIcon(Icons.terminal));
    expect(cliIcon.color, CleanupImpactLevel.recommended.color);

    // エコシステムフィルタで CLI のみに絞り込み
    await tester.tap(find.byKey(const Key('ecosystem_filter_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CLI').last);
    await tester.pumpAndSettle();

    expect(find.text('クリーンアップ対象項目 (1 / 3)'), findsOneWidget);
    expect(find.text('Homebrew キャッシュ'), findsOneWidget);
    expect(find.text('iOS シミュレータのキャッシュ・データ'), findsNothing);

    // 全エコシステムに戻す
    await tester.tap(find.byKey(const Key('ecosystem_filter_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('全エコシステム').last);
    await tester.pumpAndSettle();
    expect(find.text('クリーンアップ対象項目 (3)'), findsOneWidget);

    // 並び替えプルダウンから直接「エコシステム順」を選択
    await tester.tap(find.byKey(const Key('sort_mode_dropdown')));
    await tester.pumpAndSettle();
    expect(find.text('サイズ順'), findsWidgets);
    await tester.tap(find.text('エコシステム順').last);
    await tester.pumpAndSettle();

    final simTop = tester.getTopLeft(find.text('iOS シミュレータのキャッシュ・データ')).dy;
    final brewTop = tester.getTopLeft(find.text('Homebrew キャッシュ')).dy;
    expect(simTop, lessThan(brewTop));
  });

  testWidgets('Flutter ecosystem renders custom chevron logo instead of dash',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = _SingleProjectFakeService(
      scanResults: const {},
    );

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.flutter_dash), findsNothing);
    final ecoIcon = tester.widget<EcosystemIcon>(
      find.byWidgetPredicate(
        (w) => w is EcosystemIcon && w.ecosystem == CacheEcosystem.flutter,
      ),
    );
    expect(ecoIcon.color, CleanupImpactLevel.caution.color);
    final customPaintFinder = find.descendant(
      of: find.byWidget(ecoIcon),
      matching: find.byType(CustomPaint),
    );
    expect(customPaintFinder, findsOneWidget);
    expect(tester.getSize(customPaintFinder), const Size(20, 20));
  });

  testWidgets(
      'English filter bar renders compactly and works at default window size (1024x760)',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1024, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const BuildFlushApp(
        autoScanOnInit: false,
        locale: Locale('en'),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);

    // 検索ボックスの幅がコンパクト化され、左寄せになっていること
    final searchFieldFinder = find.byType(TextField);
    expect(searchFieldFinder, findsOneWidget);
    expect(tester.getSize(searchFieldFinder).width, 170);
    expect(tester.getTopLeft(searchFieldFinder).dx, 24);

    // 全コントロールが表示されていること
    expect(find.byKey(const Key('ecosystem_filter_dropdown')), findsOneWidget);
    expect(find.byKey(const Key('sort_mode_dropdown')), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Recommended'), findsOneWidget);
    expect(find.text('Rebuild'), findsOneWidget);
    expect(find.text('Redownload'), findsOneWidget);
    expect(find.text('Caution'), findsOneWidget);
    expect(find.text('Hide 0 MB'), findsOneWidget);

    // チップのコンパクトなパディングが適用されていること
    final hideZeroChip = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Hide 0 MB'),
    );
    expect(
      hideZeroChip.padding,
      const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    );
    expect(
      hideZeroChip.labelPadding,
      const EdgeInsets.symmetric(horizontal: 4),
    );

    // Hide 0 MB の切り替えが動作し、例外が発生しないこと
    await tester.tap(find.text('Hide 0 MB'));
    await tester.pump();
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Hide 0 MB'))
          .selected,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Filter bar aligns search/filters left and Hide 0 MB/sort right on wide width',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1480, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const BuildFlushApp(
        autoScanOnInit: false,
        locale: Locale('en'),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);

    final searchRect = tester.getRect(find.byType(TextField));
    final hideZeroRect =
        tester.getRect(find.widgetWithText(FilterChip, 'Hide 0 MB'));
    final sortRect = tester.getRect(find.byKey(const Key('sort_mode_dropdown')));

    // 検索ボックスは左端（パディング 24）
    expect(searchRect.left, 24);
    // Hide 0 MB と並べ替えプルダウンは同じ行で、Hide 0 MB が左隣
    expect((hideZeroRect.center.dy - sortRect.center.dy).abs(), lessThan(2));
    expect((searchRect.center.dy - sortRect.center.dy).abs(), lessThan(2));
    expect(sortRect.left - hideZeroRect.right, closeTo(6, 2));
    // 並べ替えプルダウンは右端（1480 - 24 - ボーダー1px = 1455）付近
    expect(sortRect.right, closeTo(1480 - 24, 2));
  });
}

class _InMemorySettingsService extends SettingsService {
  _InMemorySettingsService() : super(filePath: '/tmp/in_memory_settings.json');

  AppSettings _stored = const AppSettings();

  @override
  Future<AppSettings> load() async => _stored;

  @override
  Future<void> save(AppSettings settings) async {
    _stored = settings;
  }
}

class _SingleProjectFakeService extends _FakeCacheCleanerService {
  _SingleProjectFakeService({required super.scanResults});

  @override
  List<CacheItem> createInitialItems({
    List<String>? customProjectsRoots,
    AppLocalizations? l10n,
  }) {
    return const [
      CacheItem(
        type: CacheCategoryType.flutterBuildDirs,
        title: 'Flutter プロジェクトの build/ ディレクトリ',
        subtitle: 'テスト用 build',
        commandOrPathHint: '/tmp/builds/**/build',
        targetPath: '/tmp/builds',
        icon: CupertinoIcons.folder_fill_badge_minus,
        impactLevel: CleanupImpactLevel.caution,
      ),
    ];
  }
}

class _ConcurrencyTrackingFakeService extends _FakeCacheCleanerService {
  _ConcurrencyTrackingFakeService({required this.itemCount})
      : super(scanResults: const {});

  final int itemCount;
  int currentConcurrent = 0;
  int maxConcurrent = 0;
  int totalScans = 0;

  @override
  List<CacheItem> createInitialItems({
    List<String>? customProjectsRoots,
    AppLocalizations? l10n,
  }) {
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
  Future<ScanResult> scanItem(
    CacheItem item, {
    int keepLatestCount = 1,
    AppLocalizations? l10n,
  }) async {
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
  List<CacheItem> createInitialItems({
    List<String>? customProjectsRoots,
    AppLocalizations? l10n,
  }) {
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
  List<CacheItem> createInitialItems({
    List<String>? customProjectsRoots,
    AppLocalizations? l10n,
  }) {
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

class _TrashModeMixedFakeService extends _FakeCacheCleanerService {
  _TrashModeMixedFakeService({required super.scanResults});

  @override
  List<CacheItem> createInitialItems({
    List<String>? customProjectsRoots,
    AppLocalizations? l10n,
  }) {
    return const [
      CacheItem(
        type: CacheCategoryType.flutterBuildDirs,
        title: 'Flutter プロジェクトの build/ ディレクトリ',
        subtitle: 'テスト用 build',
        commandOrPathHint: '/tmp/builds/**/build',
        targetPath: '/tmp/builds',
        icon: CupertinoIcons.folder_fill_badge_minus,
        impactLevel: CleanupImpactLevel.caution,
      ),
      CacheItem(
        type: CacheCategoryType.iosUnavailableSimulators,
        title: '不要な iOS シミュレータ・古い dyld キャッシュ削除',
        subtitle: 'テスト用シミュレータキャッシュ',
        commandOrPathHint: 'xcrun simctl delete unavailable',
        icon: CupertinoIcons.trash_slash_fill,
        impactLevel: CleanupImpactLevel.recommended,
      ),
    ];
  }
}
