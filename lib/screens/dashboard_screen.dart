import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../models/app_settings.dart';
import '../models/cache_item.dart';
import '../services/cache_cleaner_service.dart';
import '../services/settings_service.dart';

enum _BannerSeverity { success, warning, error }

enum _SortMode { impactOrder, sizeDesc }

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    this.autoScanOnInit = true,
    this.service,
    this.settingsService,
  });

  final bool autoScanOnInit;
  final CacheCleanerService? service;
  final SettingsService? settingsService;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final CacheCleanerService _service =
      widget.service ?? CacheCleanerService();

  late List<CacheItem> _items;
  AppSettings _settings = const AppSettings();
  Set<RunningDevTool> _runningTools = const {};
  DiskSpaceInfo? _diskSpaceInfo;
  bool _isBatchWorking = false;
  int _batchProcessedCount = 0;
  int _batchTotalCount = 0;
  bool _cancelRequested = false;
  String? _bannerMessage;
  _BannerSeverity _bannerSeverity = _BannerSeverity.success;

  // 絞り込み・並び替え・展開状態
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';
  CleanupImpactLevel? _impactFilter;
  bool _hideZeroSize = false;
  _SortMode _sortMode = _SortMode.impactOrder;
  final Set<CacheCategoryType> _expandedTypes = {};

  @override
  void initState() {
    super.initState();
    _items = _service.createInitialItems();
    if (widget.settingsService != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadSettingsAndMaybeScan();
      });
    } else if (widget.autoScanOnInit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scanAll();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadSettingsAndMaybeScan() async {
    final loaded = await widget.settingsService!.load();
    if (!mounted) return;
    setState(() {
      _settings = loaded;
      final savedRoot = loaded.projectsRootPath;
      if (savedRoot != null && savedRoot.isNotEmpty) {
        _applyProjectsRootToItems(savedRoot);
      }
    });
    if (widget.autoScanOnInit) {
      await _scanAll();
    }
  }

  List<int> _applyProjectsRootToItems(String rootPath) {
    final affectedIndices = <int>[];
    for (int i = 0; i < _items.length; i++) {
      if (_isProjectScopedCategory(_items[i].type)) {
        affectedIndices.add(i);
        _items[i] = _items[i].copyWith(
          targetPath: rootPath,
          commandOrPathHint: _projectScopedHint(_items[i].type, rootPath),
        );
      }
    }
    return affectedIndices;
  }

  Future<void> _saveSettings(AppSettings updated) async {
    await widget.settingsService?.save(updated);
  }

  bool get _hasActiveFilters =>
      _searchQuery.trim().isNotEmpty || _impactFilter != null || _hideZeroSize;

  List<int> get _visibleItemIndices {
    final query = _searchQuery.trim().toLowerCase();
    final indices = <int>[];
    for (int i = 0; i < _items.length; i++) {
      final item = _items[i];
      if (_impactFilter != null && item.impactLevel != _impactFilter) {
        continue;
      }
      if (_hideZeroSize && item.effectiveSizeBytes <= 0 && !item.isScanning) {
        continue;
      }
      if (query.isNotEmpty) {
        final matchesTitle = item.title.toLowerCase().contains(query);
        final matchesSubtitle = item.subtitle.toLowerCase().contains(query);
        final matchesHint =
            item.commandOrPathHint.toLowerCase().contains(query);
        if (!matchesTitle && !matchesSubtitle && !matchesHint) {
          continue;
        }
      }
      indices.add(i);
    }

    if (_sortMode == _SortMode.sizeDesc) {
      indices.sort((a, b) {
        final cmp = _items[b]
            .effectiveSizeBytes
            .compareTo(_items[a].effectiveSizeBytes);
        if (cmp != 0) return cmp;
        return a.compareTo(b);
      });
    }
    return indices;
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _impactFilter = null;
      _hideZeroSize = false;
    });
  }

  List<RunningDevTool> _runningToolsForItems(Iterable<CacheItem> items) {
    if (_runningTools.isEmpty) return const [];
    final affected = <RunningDevTool>{};
    for (final item in items) {
      for (final tool in _runningTools) {
        if (tool.affectedCategories.contains(item.type)) {
          affected.add(tool);
        }
      }
    }
    return RunningDevTool.values.where(affected.contains).toList();
  }

  bool get _isAnyScanning => _items.any((e) => e.isScanning);
  bool get _isAnyCleaning =>
      _isBatchWorking || _items.any((e) => e.isCleaning);

  int get _totalDetectedBytes => calculateDeduplicatedBytes(_items);

  int get _selectedBytes =>
      calculateDeduplicatedBytes(_items.where((item) => item.isSelected));

  int get _selectedCount => _items.where((item) => item.isSelected).length;

  static const int _maxScanConcurrency = 5;

  /// 全項目・ディスク容量・起動中ツールを並列スキャン（同時実行数を制限）
  Future<void> _scanAll() async {
    if (_isAnyCleaning) return;

    _service.clearProjectRootsCache();

    setState(() {
      _bannerMessage = null;
      _items = _items
          .map(
            (item) => item.copyWith(
              isScanning: true,
              clearErrorMessage: true,
              clearStatusMessage: true,
            ),
          )
          .toList();
    });

    final diskFuture = _service.fetchDiskSpaceInfo();
    final runningToolsFuture = _service.detectRunningDevTools();

    await _scanIndices(
      [for (int i = 0; i < _items.length; i++) i],
      markScanning: false,
    );

    final diskInfo = await diskFuture;
    final runningTools = await runningToolsFuture;
    if (!mounted) return;
    setState(() {
      _diskSpaceInfo = diskInfo;
      _runningTools = runningTools;
    });
  }

  Future<void> _scanIndices(
    List<int> indices, {
    bool markScanning = true,
  }) async {
    if (indices.isEmpty) return;

    int cursor = 0;
    final workerCount = indices.length < _maxScanConcurrency
        ? indices.length
        : _maxScanConcurrency;

    Future<void> runWorker() async {
      while (mounted) {
        if (cursor >= indices.length) return;
        final targetIndex = indices[cursor++];
        await _scanSingleIndex(targetIndex, markScanning: markScanning);
      }
    }

    await Future.wait([
      for (int w = 0; w < workerCount; w++) runWorker(),
    ]);
  }

  Future<void> _scanSingleIndex(
    int index, {
    bool markScanning = true,
  }) async {
    if (markScanning) {
      final current = _items[index];
      setState(() {
        _items[index] = current.copyWith(
          isScanning: true,
          clearErrorMessage: true,
        );
      });
    }

    try {
      final result = await _service.scanItem(
        _items[index],
        keepLatestCount: _settings.keepLatestCount,
      );
      if (!mounted) return;
      setState(() {
        final existingPaths = result.discoveredPaths.toSet();
        final filteredExcluded = _items[index]
            .excludedPaths
            .where(existingPaths.contains)
            .toSet();
        final updated = _items[index].copyWith(
          sizeBytes: result.sizeBytes,
          exists: result.exists,
          discoveredPaths: result.discoveredPaths,
          discoveredPathLabels: result.discoveredPathLabels,
          discoveredPathSizes: result.discoveredPathSizes,
          excludedPaths: filteredExcluded,
          overlappingBytesByType: result.overlappingBytesByType,
          isScanning: false,
          statusMessage: result.statusMessage,
          clearStatusMessage: result.statusMessage == null,
        );
        // サイズが 0 になった項目は自動で選択解除
        final shouldKeepSelected =
            updated.isSelected && updated.canClean;
        _items[index] = updated.copyWith(isSelected: shouldKeepSelected);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _items[index] = _items[index].copyWith(
          isScanning: false,
          errorMessage: e.toString(),
        );
      });
    }
  }

  static bool _isProjectScopedCategory(CacheCategoryType type) {
    return type == CacheCategoryType.flutterBuildDirs ||
        type == CacheCategoryType.flutterDartToolBuild ||
        type == CacheCategoryType.flutterAndroidGradleDirs ||
        type == CacheCategoryType.flutterPodsDirs;
  }

  String _projectScopedHint(CacheCategoryType type, String rootPath) {
    final shortened = _shortenPath(rootPath);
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

  /// Flutter プロジェクトのルートディレクトリを変更（プロジェクト系項目すべてに連動）
  Future<void> _pickFlutterProjectsDirectory(int index) async {
    final selectedUri = await FilePicker.pickDirectory(
      dialogTitle: 'Flutter プロジェクトが含まれる親フォルダを選択',
      initialDirectory: _items[index].targetPath,
    );
    if (selectedUri == null || !mounted) return;
    final selectedDirectory = p.normalize(selectedUri.toFilePath());
    _service.clearProjectRootsCache(selectedDirectory);

    final updatedSettings =
        _settings.copyWith(projectsRootPath: selectedDirectory);
    late final List<int> affectedIndices;
    setState(() {
      _settings = updatedSettings;
      affectedIndices = _applyProjectsRootToItems(selectedDirectory);
    });
    await _saveSettings(updatedSettings);

    await _scanIndices(affectedIndices);
  }

  /// 設定ダイアログ（ゴミ箱移動モード・最新バージョン保護件数・プロジェクト親フォルダ）
  Future<void> _showSettingsDialog() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dialogBg = isDark ? const Color(0xFF25272F) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.1);

    final previousKeep = _settings.keepLatestCount;
    final previousRoot = _settings.projectsRootPath;
    var tempMoveToTrash = _settings.moveToTrash;
    var tempKeepLatest = _settings.keepLatestCount;
    var tempProjectsRoot = _settings.projectsRootPath;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final currentRootDisplay = _shortenPath(
            tempProjectsRoot ?? _service.defaultProjectsRoot,
          );
          return Dialog(
            backgroundColor: dialogBg,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: borderColor),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 460, maxWidth: 540),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A84FF)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: const Icon(
                            CupertinoIcons.slider_horizontal_3,
                            color: Color(0xFF0A84FF),
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          '設定',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'ゴミ箱へ移動 (~/.Trash)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'ファイル・フォルダ削除時に完全削除せずゴミ箱へ移動します（CLI コマンドによる削除は対象外）',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                      value: tempMoveToTrash,
                      onChanged: (val) =>
                          setDialogState(() => tempMoveToTrash = val),
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '最新バージョンの保護件数',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'DeviceSupport・Gradle・FVM・Archives などで保護する最新件数',
                                style: TextStyle(
                                  fontSize: 12,
                                  color:
                                      isDark ? Colors.white60 : Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        DropdownButton<int>(
                          value: tempKeepLatest,
                          items: [
                            for (int n = 1; n <= 5; n++)
                              DropdownMenuItem(
                                value: n,
                                child: Text('$n 件'),
                              ),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => tempKeepLatest = val);
                            }
                          },
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    const Text(
                      'Flutter プロジェクト親フォルダ',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            currentRootDisplay,
                            style: TextStyle(
                              fontSize: 12,
                              fontFamily: 'Menlo',
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final uri = await FilePicker.pickDirectory(
                              dialogTitle: 'Flutter プロジェクトが含まれる親フォルダを選択',
                              initialDirectory: tempProjectsRoot ??
                                  _service.defaultProjectsRoot,
                            );
                            if (uri == null) return;
                            setDialogState(() {
                              tempProjectsRoot = p.normalize(uri.toFilePath());
                            });
                          },
                          icon: const Icon(
                            CupertinoIcons.folder_open,
                            size: 14,
                          ),
                          label: const Text(
                            '変更',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('キャンセル'),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: const Text('保存'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (saved != true || !mounted) return;

    final updated = _settings.copyWith(
      moveToTrash: tempMoveToTrash,
      keepLatestCount: tempKeepLatest,
      projectsRootPath: tempProjectsRoot,
      clearProjectsRootPath: tempProjectsRoot == null,
    );

    setState(() {
      _settings = updated;
      if (updated.projectsRootPath != null &&
          updated.projectsRootPath!.isNotEmpty) {
        _applyProjectsRootToItems(updated.projectsRootPath!);
      }
    });
    await _saveSettings(updated);

    final rootChanged = updated.projectsRootPath != previousRoot;
    final keepChanged = updated.keepLatestCount != previousKeep;
    if (rootChanged && updated.projectsRootPath != null) {
      _service.clearProjectRootsCache(updated.projectsRootPath!);
    }
    if (keepChanged || rootChanged) {
      if (keepChanged) {
        await _scanAll();
      } else {
        final affected = [
          for (int i = 0; i < _items.length; i++)
            if (_isProjectScopedCategory(_items[i].type)) i,
        ];
        await _scanIndices(affected);
      }
    }
  }

  String _shortenPath(String path) {
    final home = _service.homePath;
    if (home.isNotEmpty && path.startsWith(home)) {
      return '~${path.substring(home.length)}';
    }
    return path;
  }

  String _toDeleteOrTrashCommand(String path, {bool contentsOnly = false}) {
    final shortened = _shortenPath(path);
    final target = contentsOnly ? '$shortened/*' : shortened;
    final quoted = target.contains(' ') ? '"$target"' : target;
    if (_settings.moveToTrash) {
      return 'mv $quoted ~/.Trash/';
    }
    return 'rm -rf $quoted';
  }

  static bool _usesCliDirectDelete(CacheCategoryType type) {
    return type == CacheCategoryType.iosSimulators ||
        type == CacheCategoryType.iosSimulatorRuntimes ||
        type == CacheCategoryType.iosUnavailableSimulators ||
        type == CacheCategoryType.xcodePreviews ||
        type == CacheCategoryType.homebrewCache ||
        type == CacheCategoryType.cocoapods ||
        type == CacheCategoryType.pubCache;
  }

  /// 指定された項目で実際に実行される CLI コマンド一覧を生成
  List<String> _buildCommandsForItem(CacheItem item) {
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
        return activePaths.map(_toDeleteOrTrashCommand).toList();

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
          ...activePaths.map(_toDeleteOrTrashCommand),
        ];

      case CacheCategoryType.xcodePreviews:
        return [
          'xcrun simctl --set previews delete all',
          if (item.targetPath != null)
            _toDeleteOrTrashCommand(item.targetPath!, contentsOnly: true),
        ];

      case CacheCategoryType.homebrewCache:
        return [
          'brew cleanup -s',
          if (item.targetPath != null)
            _toDeleteOrTrashCommand(item.targetPath!, contentsOnly: true),
        ];

      case CacheCategoryType.cocoapods:
        return [
          'pod cache clean --all',
          if (item.targetPath != null)
            _toDeleteOrTrashCommand(item.targetPath!, contentsOnly: true),
        ];

      case CacheCategoryType.pubCache:
        return [
          'dart pub cache clean -f',
          if (item.targetPath != null)
            '# コマンド失敗時のフォールバック: ${_toDeleteOrTrashCommand(item.targetPath!, contentsOnly: true)}',
        ];

      case CacheCategoryType.nodePackageCache:
      case CacheCategoryType.xcodeLogs:
      case CacheCategoryType.androidBuildCache:
      case CacheCategoryType.xcodeDerivedData:
      case CacheCategoryType.cocoapodsRepos:
      case CacheCategoryType.swiftPackageManager:
      case CacheCategoryType.gradle:
        if (activePaths.isNotEmpty) {
          return activePaths
              .map((p) => _toDeleteOrTrashCommand(p, contentsOnly: true))
              .toList();
        }
        return [
          if (item.targetPath != null)
            _toDeleteOrTrashCommand(item.targetPath!, contentsOnly: true)
          else
            item.commandOrPathHint,
        ];
    }
  }

  /// 個別削除
  Future<void> _confirmAndCleanSingle(int index) async {
    final item = _items[index];
    if (!item.canClean || _isAnyCleaning) return;

    final actionText = _settings.moveToTrash ? 'ゴミ箱へ移動します' : '削除します';
    final effectiveSize = item.effectiveSizeBytes;
    final activeCount = item.activeDiscoveredPaths.length;

    String detailMessage;
    if (item.type == CacheCategoryType.iosSimulators) {
      detailMessage =
          'すべての iOS シミュレータのデータが工場出荷状態にリセットされます（削減見込み: ${formatBytes(effectiveSize)}）:';
    } else if (item.type == CacheCategoryType.iosDeviceSupport ||
        item.type == CacheCategoryType.gradleWrapperDists ||
        item.type == CacheCategoryType.gradleDaemonLogs ||
        item.type == CacheCategoryType.androidStudioCache ||
        item.type == CacheCategoryType.xcodeDocumentationCache ||
        item.type == CacheCategoryType.fvmVersions ||
        item.type == CacheCategoryType.xcodeArchives ||
        item.type == CacheCategoryType.androidSdkNdk) {
      detailMessage =
          '最新 ${_settings.keepLatestCount} 件は自動で保護し、以下の古い $activeCount 件を$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
    } else if (item.type == CacheCategoryType.iosSimulatorRuntimes) {
      detailMessage =
          '各プラットフォームの最新 ${_settings.keepLatestCount} 件およびバンドル分を保護し、以下の古いシミュレータランタイム $activeCount 件を削除します（削減見込み: ${formatBytes(effectiveSize)}）:';
    } else if (item.type == CacheCategoryType.androidSdkSystemImages) {
      detailMessage =
          '既存 AVD で使用中のシステムイメージを保護し、未使用の $activeCount 件を$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
    } else if (item.type == CacheCategoryType.androidAvdCache) {
      detailMessage =
          'AVD 本体・アプリデータは保護し、以下のスナップショット・キャッシュ $activeCount 件のみを$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
    } else if (item.type == CacheCategoryType.flutterBuildDirs) {
      detailMessage =
          '以下の $activeCount 個の build/ ディレクトリを$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
    } else if (item.type == CacheCategoryType.flutterDartToolBuild) {
      detailMessage =
          'package_config.json は保護し、以下の $activeCount 個の .dart_tool/build/ を$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
    } else if (item.type == CacheCategoryType.flutterAndroidGradleDirs) {
      detailMessage =
          '以下の $activeCount 個の android/.gradle/ を$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
    } else if (item.type == CacheCategoryType.flutterPodsDirs) {
      detailMessage =
          '以下の $activeCount 個の Pods/ ディレクトリを$actionText（次回 pod install で復元・削減見込み: ${formatBytes(effectiveSize)}）:';
    } else if (item.type == CacheCategoryType.iosUnavailableSimulators) {
      detailMessage =
          '不要なシミュレータと古い dyld 共有キャッシュを$actionText（削減見込み: ${formatBytes(effectiveSize)}）:';
    } else {
      detailMessage =
          '削減見込み: ${formatBytes(effectiveSize)}\n削除しても次回のビルド・実行時に必要なファイルは自動再生成されます。';
    }

    final runningWarnings = _runningToolsForItems([item]);
    final confirmed = await _showConfirmDialog(
      title: '「${item.title}」をクリーンアップしますか？',
      message: detailMessage,
      items: _buildCommandsForItem(item),
      runningToolWarnings: runningWarnings,
      showTrashCliNote:
          _settings.moveToTrash && _usesCliDirectDelete(item.type),
      confirmLabel: _settings.moveToTrash ? 'ゴミ箱へ移動' : '削除する',
    );
    if (confirmed != true || !mounted) return;

    await _executeCleanForIndices([index]);
  }

  /// 選択した項目を一括クリーンアップ
  Future<void> _confirmAndCleanSelected() async {
    final selectedIndices = <int>[];
    for (int i = 0; i < _items.length; i++) {
      if (_items[i].isSelected && _items[i].canClean) {
        selectedIndices.add(i);
      }
    }
    if (selectedIndices.isEmpty || _isAnyCleaning) return;

    final selectedItems = [for (final i in selectedIndices) _items[i]];
    final commandLines = <String>[];
    for (int idx = 0; idx < selectedItems.length; idx++) {
      final item = selectedItems[idx];
      if (idx > 0) {
        commandLines.add('');
      }
      commandLines
          .add('# ${item.title} (${formatBytes(item.effectiveSizeBytes)})');
      commandLines.addAll(_buildCommandsForItem(item));
    }

    final runningWarnings = _runningToolsForItems(selectedItems);
    final hasCliDelete =
        selectedItems.any((e) => _usesCliDirectDelete(e.type));

    final confirmed = await _showConfirmDialog(
      title: '選択した ${selectedIndices.length} 項目を一括クリーンアップしますか？',
      message:
          '以下のコマンド・${_settings.moveToTrash ? 'ゴミ箱移動' : '削除'}処理を実行します（合計 約 ${formatBytes(_selectedBytes)} 削減）:',
      items: commandLines,
      runningToolWarnings: runningWarnings,
      showTrashCliNote: _settings.moveToTrash && hasCliDelete,
      confirmLabel: _settings.moveToTrash ? '選択項目をゴミ箱へ移動' : '一括クリーンアップを実行',
    );
    if (confirmed != true || !mounted) return;

    await _executeCleanForIndices(selectedIndices);
  }

  static Set<CacheCategoryType> _relatedTypesToRescan(CacheCategoryType type) {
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

  Future<void> _executeCleanForIndices(List<int> indices) async {
    final beforeBytes = calculateDeduplicatedBytes([
      for (final i in indices) _items[i],
    ]);

    setState(() {
      _isBatchWorking = true;
      _batchProcessedCount = 0;
      _batchTotalCount = indices.length;
      _cancelRequested = false;
      _bannerMessage = null;
      for (final i in indices) {
        _items[i] = _items[i].copyWith(
          isCleaning: true,
          clearErrorMessage: true,
          statusMessage: 'クリーンアップ中...',
        );
      }
    });

    int successCount = 0;
    int failureCount = 0;
    bool wasCanceled = false;
    final processedIndices = <int>[];

    for (int pos = 0; pos < indices.length; pos++) {
      if (_cancelRequested) {
        wasCanceled = true;
        final remaining = indices.sublist(pos);
        if (mounted) {
          setState(() {
            for (final remIdx in remaining) {
              _items[remIdx] = _items[remIdx].copyWith(
                isCleaning: false,
                statusMessage: 'ユーザーにより中断されました',
              );
            }
          });
        }
        break;
      }

      final i = indices[pos];
      processedIndices.add(i);
      final targetItem = _items[i].copyWith(
        discoveredPaths: _items[i].activeDiscoveredPaths,
      );

      try {
        final msg = await _service.cleanItem(
          targetItem,
          moveToTrash: _settings.moveToTrash,
        );
        successCount++;
        ScanResult? scanResult;
        try {
          scanResult = await _service.scanItem(
            _items[i],
            keepLatestCount: _settings.keepLatestCount,
          );
        } catch (_) {}
        if (!mounted) return;
        setState(() {
          _batchProcessedCount++;
          final existingPaths = scanResult?.discoveredPaths.toSet();
          final filteredExcluded = existingPaths != null
              ? _items[i].excludedPaths.where(existingPaths.contains).toSet()
              : null;
          _items[i] = _items[i].copyWith(
            isCleaning: false,
            isSelected: false,
            sizeBytes: scanResult?.sizeBytes,
            exists: scanResult?.exists,
            discoveredPaths: scanResult?.discoveredPaths,
            discoveredPathLabels: scanResult?.discoveredPathLabels,
            discoveredPathSizes: scanResult?.discoveredPathSizes,
            excludedPaths: filteredExcluded,
            overlappingBytesByType: scanResult?.overlappingBytesByType,
            statusMessage: msg,
          );
        });
      } catch (e) {
        failureCount++;
        ScanResult? scanResult;
        try {
          scanResult = await _service.scanItem(
            _items[i],
            keepLatestCount: _settings.keepLatestCount,
          );
        } catch (_) {}
        if (!mounted) return;
        setState(() {
          _batchProcessedCount++;
          final existingPaths = scanResult?.discoveredPaths.toSet();
          final filteredExcluded = existingPaths != null
              ? _items[i].excludedPaths.where(existingPaths.contains).toSet()
              : null;
          final updated = _items[i].copyWith(
            isCleaning: false,
            sizeBytes: scanResult?.sizeBytes,
            exists: scanResult?.exists,
            discoveredPaths: scanResult?.discoveredPaths,
            discoveredPathLabels: scanResult?.discoveredPathLabels,
            discoveredPathSizes: scanResult?.discoveredPathSizes,
            excludedPaths: filteredExcluded,
            overlappingBytesByType: scanResult?.overlappingBytesByType,
            statusMessage: scanResult?.statusMessage,
            clearStatusMessage: scanResult?.statusMessage == null,
            errorMessage: e.toString(),
          );
          _items[i] = updated.copyWith(
            isSelected: updated.isSelected && updated.canClean,
          );
        });
      }
    }

    final cleanedSet = processedIndices.toSet();
    final relatedTypes = <CacheCategoryType>{};
    for (final i in processedIndices) {
      relatedTypes.addAll(_relatedTypesToRescan(_items[i].type));
    }
    final relatedIndices = <int>[
      for (int i = 0; i < _items.length; i++)
        if (!cleanedSet.contains(i) && relatedTypes.contains(_items[i].type)) i,
    ];

    final diskFuture = _service.fetchDiskSpaceInfo();
    if (relatedIndices.isNotEmpty) {
      await _scanIndices(relatedIndices);
    }

    final diskInfo = await diskFuture;
    if (!mounted) return;

    final afterBytes = calculateDeduplicatedBytes([
      for (final i in indices) _items[i],
    ]);
    final freedBytes = (beforeBytes - afterBytes).clamp(0, beforeBytes);

    final _BannerSeverity severity;
    final String message;
    if (wasCanceled) {
      final remainingCount = indices.length - processedIndices.length;
      severity = _BannerSeverity.warning;
      message =
          'クリーンアップを中断しました（完了 $successCount 件 / 未処理 $remainingCount 件・約 ${formatBytes(freedBytes)} 削減）';
    } else if (failureCount == 0) {
      severity = _BannerSeverity.success;
      message =
          'クリーンアップが完了しました（約 ${formatBytes(freedBytes)} の空き容量を確保）';
    } else if (successCount > 0) {
      severity = _BannerSeverity.warning;
      message =
          '一部のクリーンアップでエラーが発生しました（成功 $successCount 件 / 失敗 $failureCount 件・約 ${formatBytes(freedBytes)} 削減）';
    } else {
      severity = _BannerSeverity.error;
      message = freedBytes > 0
          ? 'クリーンアップに失敗しました（失敗 $failureCount 件・約 ${formatBytes(freedBytes)} 削減済み）'
          : 'クリーンアップに失敗しました（$failureCount 件のエラーを確認してください）';
    }

    setState(() {
      _isBatchWorking = false;
      _cancelRequested = false;
      _diskSpaceInfo = diskInfo;
      _bannerSeverity = severity;
      _bannerMessage = message;
    });
  }

  Future<bool?> _showConfirmDialog({
    required String title,
    required String message,
    List<String> items = const [],
    List<RunningDevTool> runningToolWarnings = const [],
    bool showTrashCliNote = false,
    required String confirmLabel,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dialogBg =
        isDark ? const Color(0xFF25272F) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.1);

    return showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: dialogBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: 560,
            maxWidth: 660,
            maxHeight: 520,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF453A).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        CupertinoIcons.trash_fill,
                        color: Color(0xFFFF453A),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (runningToolWarnings.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF9F0A).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: const Color(0xFFFF9F0A).withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          CupertinoIcons.exclamationmark_triangle_fill,
                          color: Color(0xFFFF9F0A),
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '起動中の開発ツールを検出: ${runningToolWarnings.map((t) => t.label).join('・')} — ビルド中断やファイルロックの原因になる可能性があります。',
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                if (showTrashCliNote) ...[
                  const SizedBox(height: 8),
                  Text(
                    '※ CLI コマンドによる削除はゴミ箱へ移動されず直接削除されます。',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                ],
                if (items.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Flexible(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.black.withValues(alpha: 0.28)
                            : const Color(0xFFF5F6F8),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: borderColor),
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final itemText in items)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 3.5),
                                child: _buildHighlightedCommandLine(
                                  itemText,
                                  isDark,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text('キャンセル'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFF453A),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        confirmLabel,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// CLI コマンド文字列（`rm -rf ...` や `mv ...` や `xcrun simctl ...`）をシンタックスハイライト表示する
  Widget _buildHighlightedCommandLine(String line, bool isDark) {
    const commandNames = {'rm', 'mv', 'xcrun', 'pod', 'brew', 'dart'};
    const subcommands = {
      'simctl',
      'previews',
      'runtime',
      'shutdown',
      'erase',
      'delete',
      'all',
      'unavailable',
      'cache',
      'clean',
      'cleanup',
      'pub',
    };

    if (line.trim().isEmpty) {
      return const SizedBox(height: 4);
    }

    if (line.startsWith('#')) {
      return SelectableText(
        line,
        style: TextStyle(
          fontSize: 11.5,
          fontFamily: 'Menlo',
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.white54 : Colors.black54,
        ),
      );
    }

    final tokens = RegExp(r'"[^"]*"|\S+')
        .allMatches(line)
        .map((m) => m.group(0)!)
        .toList();

    if (tokens.isEmpty || !commandNames.contains(tokens.first)) {
      return Text(
        line,
        style: TextStyle(
          fontSize: 12,
          fontFamily: 'Menlo',
          color: isDark ? Colors.white.withValues(alpha: 0.9) : Colors.black87,
        ),
      );
    }

    final cmdColor =
        isDark ? const Color(0xFF5AC8FA) : const Color(0xFF0066CC);
    final flagColor =
        isDark ? const Color(0xFFFF9F0A) : const Color(0xFFC96900);
    final subCmdColor =
        isDark ? const Color(0xFFBF5AF2) : const Color(0xFF7D3C98);
    final pathColor =
        isDark ? const Color(0xFF30D158) : const Color(0xFF1E824C);
    final promptColor =
        isDark ? Colors.white38 : Colors.black38;

    final spans = <TextSpan>[
      TextSpan(
        text: '\$ ',
        style: TextStyle(color: promptColor, fontWeight: FontWeight.w500),
      ),
    ];

    for (int i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      Color tokenColor;
      FontWeight weight = FontWeight.normal;

      if (i == 0 && commandNames.contains(token)) {
        tokenColor = cmdColor;
        weight = FontWeight.w700;
      } else if (token.startsWith('-')) {
        tokenColor = flagColor;
        weight = FontWeight.w600;
      } else if (subcommands.contains(token)) {
        tokenColor = subCmdColor;
        weight = FontWeight.w600;
      } else {
        tokenColor = pathColor;
      }

      spans.add(
        TextSpan(
          text: i < tokens.length - 1 ? '$token ' : token,
          style: TextStyle(color: tokenColor, fontWeight: weight),
        ),
      );
    }

    return SelectableText.rich(
      TextSpan(
        style: const TextStyle(
          fontSize: 12,
          fontFamily: 'Menlo',
          height: 1.35,
        ),
        children: spans,
      ),
    );
  }

  void _toggleSelectAll(bool selectAll) {
    setState(() {
      _items = _items.map((item) {
        if (!item.canClean) return item.copyWith(isSelected: false);
        return item.copyWith(isSelected: selectAll);
      }).toList();
    });
  }

  /// 「推奨・再生成なし」の安全な項目だけを選択
  void _selectRecommendedItems() {
    setState(() {
      _items = _items.map((item) {
        if (!item.canClean) return item.copyWith(isSelected: false);
        return item.copyWith(isSelected: item.isRecommendedForQuickClean);
      }).toList();
    });
  }

  bool _canOpenInFinder(CacheItem item) {
    if (!item.exists || item.type == CacheCategoryType.iosSimulatorRuntimes) {
      return false;
    }
    if (item.targetPath != null && item.targetPath!.isNotEmpty) {
      return true;
    }
    return item.discoveredPaths.any(p.isAbsolute);
  }

  Future<void> _openInFinder(CacheItem item) async {
    if (!_canOpenInFinder(item)) return;
    final targetPath = item.targetPath;
    if (targetPath != null && targetPath.isNotEmpty) {
      if (await Directory(targetPath).exists()) {
        await Process.run('open', [targetPath]);
        return;
      }
    }

    for (final candidate in item.discoveredPaths) {
      if (await Directory(candidate).exists()) {
        await Process.run('open', [candidate]);
        return;
      }
      if (await File(candidate).exists()) {
        final parent = p.dirname(candidate);
        if (await Directory(parent).exists()) {
          await Process.run('open', [parent]);
          return;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? const Color(0xFF16171B) : const Color(0xFFF3F4F8);
    final cardColor =
        isDark ? const Color(0xFF21232A) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.07);

    final allCleanableSelected = _items.where((e) => e.canClean).isNotEmpty &&
        _items.where((e) => e.canClean).every((e) => e.isSelected);
    final visibleIndices = _visibleItemIndices;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyR, meta: true): () {
          if (!_isAnyScanning && !_isAnyCleaning) {
            _scanAll();
          }
        },
        const SingleActivator(LogicalKeyboardKey.keyA, meta: true): () {
          if (!_searchFocusNode.hasFocus &&
              !_isAnyScanning &&
              !_isAnyCleaning) {
            _toggleSelectAll(true);
          }
        },
        const SingleActivator(LogicalKeyboardKey.backspace, meta: true): () {
          if (!_searchFocusNode.hasFocus &&
              _selectedCount > 0 &&
              !_isAnyScanning &&
              !_isAnyCleaning) {
            _confirmAndCleanSelected();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: bgColor,
          body: Column(
            children: [
              _buildHeader(context, isDark, cardColor, borderColor),
              if (_bannerMessage != null) _buildStatusBanner(isDark),
              _buildListToolbar(
                isDark,
                allCleanableSelected,
                visibleIndices.length,
              ),
              _buildFilterBar(isDark, borderColor),
              Expanded(
                child: visibleIndices.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.search,
                              size: 32,
                              color: isDark ? Colors.white30 : Colors.black26,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '条件に一致する項目がありません',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              onPressed: _resetFilters,
                              child: const Text('フィルタをリセット'),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
                        itemCount: visibleIndices.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, pos) {
                          final index = visibleIndices[pos];
                          return _buildCacheItemCard(
                            context,
                            index,
                            _items[index],
                            isDark,
                            cardColor,
                            borderColor,
                          );
                        },
                      ),
              ),
              _buildFooter(context, isDark, cardColor, borderColor),
            ],
          ),
        ),
      ),
    );
  }

  /// ヘッダー: アプリタイトル + Mac 本体のストレージ使用状況プログレスバー + 再スキャンボタン
  Widget _buildHeader(
    BuildContext context,
    bool isDark,
    Color cardColor,
    Color borderColor,
  ) {
    final disk = _diskSpaceInfo;
    final usedRatio = disk?.usedRatio ?? 0.0;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 18),
      decoration: BoxDecoration(
        color: cardColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0A84FF).withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  CupertinoIcons.sparkles,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'BuildFlush',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A84FF)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'macOS Developer Cleaner',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0A84FF),
                            ),
                          ),
                        ),
                        if (_settings.moveToTrash) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF30D158)
                                  .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'ゴミ箱モード',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF30D158),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Xcode・iOS Simulator・CocoaPods・Gradle・Flutter の開発キャッシュを安全に可視化＆一括削除',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Tooltip(
                message: '設定',
                child: IconButton.outlined(
                  onPressed: (_isAnyScanning || _isAnyCleaning)
                      ? null
                      : _showSettingsDialog,
                  icon: const Icon(
                    CupertinoIcons.slider_horizontal_3,
                    size: 18,
                  ),
                  style: IconButton.styleFrom(
                    padding: const EdgeInsets.all(10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: '再スキャン (⌘R)',
                child: FilledButton.tonalIcon(
                  onPressed:
                      (_isAnyScanning || _isAnyCleaning) ? null : _scanAll,
                  icon: _isAnyScanning
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CupertinoActivityIndicator(radius: 7),
                        )
                      : const Icon(CupertinoIcons.refresh, size: 16),
                  label: Text(_isAnyScanning ? 'スキャン中...' : '再スキャン'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // ストレージバーカード（マルチセグメント内訳表示）
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : const Color(0xFFF7F8FA),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: borderColor),
            ),
            child: Builder(
              builder: (context) {
                final totalBytes = disk?.totalBytes ?? 0;
                final usedBytes = disk?.usedBytes ?? 0;
                final detectedCacheBytes =
                    _totalDetectedBytes.clamp(0, usedBytes);
                final selectedCacheBytes =
                    _selectedBytes.clamp(0, detectedCacheBytes);
                final unselectedCacheBytes =
                    (detectedCacheBytes - selectedCacheBytes)
                        .clamp(0, detectedCacheBytes);
                final otherUsedBytes =
                    (usedBytes - detectedCacheBytes).clamp(0, usedBytes);

                final cacheOfTotalPct = totalBytes > 0
                    ? (_totalDetectedBytes / totalBytes * 100)
                    : 0.0;
                final cacheOfUsedPct = usedBytes > 0
                    ? (_totalDetectedBytes / usedBytes * 100)
                    : 0.0;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          CupertinoIcons.device_laptop,
                          size: 16,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Mac ストレージ状況 (Macintosh HD)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: disk != null
                                ? Text(
                                    '空き容量: ${formatBytes(disk.availableBytes)} / 総容量: ${formatBytes(disk.totalBytes)} （使用率 ${(usedRatio * 100).toStringAsFixed(1)}%）',
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: isDark
                                          ? Colors.white70
                                          : Colors.black87,
                                    ),
                                  )
                                : const Text(
                                    'ストレージ情報を取得中...',
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(fontSize: 12),
                                  ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // マルチセグメントバー
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(
                        height: 11,
                        width: double.infinity,
                        child: disk == null || totalBytes <= 0
                            ? LinearProgressIndicator(
                                backgroundColor: isDark
                                    ? Colors.white.withValues(alpha: 0.1)
                                    : Colors.black.withValues(alpha: 0.08),
                              )
                            : LayoutBuilder(
                                builder: (context, constraints) {
                                  final maxW = constraints.maxWidth;
                                  final otherW =
                                      (otherUsedBytes / totalBytes) * maxW;
                                  final unselectedCacheW =
                                      (unselectedCacheBytes / totalBytes) *
                                          maxW;
                                  final selectedCacheW =
                                      (selectedCacheBytes / totalBytes) * maxW;

                                  return Container(
                                    width: maxW,
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.1)
                                        : Colors.black.withValues(alpha: 0.08),
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Tooltip(
                                            message:
                                                'その他の使用領域: ${formatBytes(otherUsedBytes)}',
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 220,
                                              ),
                                              curve: Curves.easeOutCubic,
                                              width: otherW,
                                              height: 11,
                                              color: const Color(0xFF0A84FF),
                                            ),
                                          ),
                                          Tooltip(
                                            message:
                                                '開発キャッシュ（未選択）: ${formatBytes(unselectedCacheBytes)}',
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 220,
                                              ),
                                              curve: Curves.easeOutCubic,
                                              width: unselectedCacheW,
                                              height: 11,
                                              color: const Color(0xFFFF9F0A),
                                            ),
                                          ),
                                          Tooltip(
                                            message:
                                                '選択中の削除対象キャッシュ: ${formatBytes(selectedCacheBytes)}',
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 220,
                                              ),
                                              curve: Curves.easeOutCubic,
                                              width: selectedCacheW,
                                              height: 11,
                                              color: const Color(0xFF30D158),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 16,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _buildLegendDot(
                                color: const Color(0xFF0A84FF),
                                label: disk != null
                                    ? 'その他の使用済み: ${formatBytes(otherUsedBytes)}'
                                    : 'その他の使用済み: --',
                                isDark: isDark,
                              ),
                              _buildLegendDot(
                                color: const Color(0xFFFF9F0A),
                                label: disk != null
                                    ? '対象キャッシュ合計: ${formatBytes(_totalDetectedBytes)}（総容量の ${cacheOfTotalPct.toStringAsFixed(1)}% / 使用領域の ${cacheOfUsedPct.toStringAsFixed(1)}%）'
                                    : '対象キャッシュ合計: ${formatBytes(_totalDetectedBytes)}',
                                isDark: isDark,
                              ),
                              if (_selectedBytes > 0)
                                _buildLegendDot(
                                  color: const Color(0xFF30D158),
                                  label: '選択中: ${formatBytes(_selectedBytes)}',
                                  isDark: isDark,
                                ),
                            ],
                          ),
                        ),
                        if (disk != null) ...[
                          const SizedBox(width: 12),
                          Text(
                            '空き: ${formatBytes(disk.availableBytes)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot({
    required Color color,
    required String label,
    required bool isDark,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            color: isDark ? Colors.white60 : Colors.black54,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBanner(bool isDark) {
    final Color color;
    final IconData icon;
    switch (_bannerSeverity) {
      case _BannerSeverity.success:
        color = const Color(0xFF30D158);
        icon = CupertinoIcons.checkmark_seal_fill;
      case _BannerSeverity.warning:
        color = const Color(0xFFFF9F0A);
        icon = CupertinoIcons.exclamationmark_triangle_fill;
      case _BannerSeverity.error:
        color = const Color(0xFFFF453A);
        icon = CupertinoIcons.xmark_octagon_fill;
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: color.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _bannerMessage!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(CupertinoIcons.xmark, size: 14),
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _bannerMessage = null),
          ),
        ],
      ),
    );
  }

  Widget _buildListToolbar(
    bool isDark,
    bool allCleanableSelected,
    int visibleCount,
  ) {
    final cleanableItems = _items.where((e) => e.canClean).toList();
    final hasCleanable = cleanableItems.isNotEmpty;
    final hasRecommended =
        cleanableItems.any((e) => e.isRecommendedForQuickClean);
    final isExactlyRecommendedSelected = hasRecommended &&
        cleanableItems.every(
          (e) => e.isSelected == e.isRecommendedForQuickClean,
        );
    final hasAnySelected = _selectedCount > 0;
    final countLabel = _hasActiveFilters
        ? 'クリーンアップ対象項目 ($visibleCount / ${_items.length})'
        : 'クリーンアップ対象項目 (${_items.length})';

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 4),
      child: Row(
        children: [
          Text(
            countLabel,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  onPressed: (_isAnyScanning ||
                          _isAnyCleaning ||
                          !hasRecommended ||
                          isExactlyRecommendedSelected)
                      ? null
                      : _selectRecommendedItems,
                  icon: const Icon(
                    CupertinoIcons.sparkles,
                    size: 15,
                  ),
                  label: const Text(
                    '推奨項目のみ選択',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
                TextButton.icon(
                  onPressed: (_isAnyScanning ||
                          _isAnyCleaning ||
                          !hasCleanable ||
                          allCleanableSelected)
                      ? null
                      : () => _toggleSelectAll(true),
                  icon: const Icon(
                    CupertinoIcons.checkmark_square,
                    size: 16,
                  ),
                  label: const Text(
                    'すべて選択',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
                TextButton.icon(
                  onPressed:
                      (_isAnyScanning || _isAnyCleaning || !hasAnySelected)
                          ? null
                          : () => _toggleSelectAll(false),
                  icon: const Icon(
                    CupertinoIcons.clear,
                    size: 15,
                  ),
                  label: const Text(
                    '選択解除',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(bool isDark, Color borderColor) {
    const impactOptions = <(CleanupImpactLevel?, String)>[
      (null, 'すべて'),
      (CleanupImpactLevel.recommended, '推奨'),
      (CleanupImpactLevel.rebuildNeeded, '再ビルド'),
      (CleanupImpactLevel.redownloadNeeded, '再取得'),
      (CleanupImpactLevel.caution, '要確認'),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 210,
            height: 32,
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: (value) => setState(() => _searchQuery = value),
              style: const TextStyle(fontSize: 12.5),
              decoration: InputDecoration(
                hintText: '項目名・パスで検索...',
                hintStyle: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white38 : Colors.black45,
                ),
                prefixIcon: const Icon(CupertinoIcons.search, size: 14),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(CupertinoIcons.xmark_circle_fill,
                            size: 14),
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                filled: true,
                fillColor: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: borderColor),
                ),
              ),
            ),
          ),
          for (final (level, label) in impactOptions)
            ChoiceChip(
              label: Text(label, style: const TextStyle(fontSize: 11.5)),
              selected: _impactFilter == level,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onSelected: (_) => setState(() => _impactFilter = level),
            ),
          FilterChip(
            label: const Text('0 MB を隠す', style: TextStyle(fontSize: 11.5)),
            selected: _hideZeroSize,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onSelected: (val) => setState(() => _hideZeroSize = val),
          ),
          OutlinedButton.icon(
            onPressed: () {
              setState(() {
                _sortMode = _sortMode == _SortMode.impactOrder
                    ? _SortMode.sizeDesc
                    : _SortMode.impactOrder;
              });
            },
            icon: const Icon(CupertinoIcons.arrow_up_arrow_down, size: 12),
            label: Text(
              _sortMode == _SortMode.impactOrder ? '推奨度順' : 'サイズ順',
              style: const TextStyle(fontSize: 11.5),
            ),
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImpactBadge(CleanupImpactLevel level) {
    return Tooltip(
      message: level.tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: level.color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: level.color.withValues(alpha: 0.35),
            width: 0.8,
          ),
        ),
        child: Text(
          level.label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: level.color,
          ),
        ),
      ),
    );
  }

  Future<void> _openPathInFinder(String candidate) async {
    if (await Directory(candidate).exists()) {
      await Process.run('open', [candidate]);
      return;
    }
    if (await File(candidate).exists()) {
      final parent = p.dirname(candidate);
      if (await Directory(parent).exists()) {
        await Process.run('open', [parent]);
      }
    }
  }

  Widget _buildCacheItemCard(
    BuildContext context,
    int index,
    CacheItem item,
    bool isDark,
    Color cardColor,
    Color borderColor,
  ) {
    final isInteractive = item.canClean && !_isAnyCleaning;
    final runningForItem = _runningToolsForItems([item]);
    final isExpanded =
        _expandedTypes.contains(item.type) && item.discoveredPaths.isNotEmpty;
    final effectiveSize = item.effectiveSizeBytes;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.isSelected
              ? const Color(0xFF0A84FF).withValues(alpha: 0.65)
              : borderColor,
          width: item.isSelected ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: isInteractive
                ? () {
                    setState(() {
                      _items[index] =
                          item.copyWith(isSelected: !item.isSelected);
                    });
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  // チェックボックス
                  Checkbox(
                    value: item.isSelected,
                    activeColor: const Color(0xFF0A84FF),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                    onChanged: isInteractive
                        ? (val) {
                            setState(() {
                              _items[index] =
                                  item.copyWith(isSelected: val ?? false);
                            });
                          }
                        : null,
                  ),
                  const SizedBox(width: 8),
                  // アイコンバッジ
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: item.accentColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      item.icon,
                      color: item.accentColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 14),
                  // タイトル・説明・パス情報
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              item.title,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            _buildImpactBadge(item.impactLevel),
                            for (final tool in runningForItem)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF9F0A)
                                      .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: const Color(0xFFFF9F0A)
                                        .withValues(alpha: 0.4),
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  '${tool.label} 起動中',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFFF9F0A),
                                  ),
                                ),
                              ),
                            if (_isProjectScopedCategory(item.type))
                              OutlinedButton.icon(
                                onPressed: (_isAnyScanning || _isAnyCleaning)
                                    ? null
                                    : () => _pickFlutterProjectsDirectory(
                                          index,
                                        ),
                                icon: const Icon(
                                  CupertinoIcons.folder_open,
                                  size: 13,
                                ),
                                label: const Text(
                                  '対象フォルダ変更',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.subtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              CupertinoIcons.folder,
                              size: 12,
                              color: isDark ? Colors.white38 : Colors.black45,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                item.commandOrPathHint,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontFamily: 'Menlo',
                                  color:
                                      isDark ? Colors.white38 : Colors.black45,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (_canOpenInFinder(item)) ...[
                              const SizedBox(width: 6),
                              Tooltip(
                                message: 'Finder で開く',
                                child: InkWell(
                                  onTap: () => _openInFinder(item),
                                  borderRadius: BorderRadius.circular(4),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    child: Icon(
                                      CupertinoIcons.arrow_up_right_square,
                                      size: 13,
                                      color: isDark
                                          ? Colors.white54
                                          : Colors.black54,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (item.discoveredPaths.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: () {
                                  setState(() {
                                    if (!_expandedTypes.add(item.type)) {
                                      _expandedTypes.remove(item.type);
                                    }
                                  });
                                },
                                borderRadius: BorderRadius.circular(4),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '内訳 (${item.activeDiscoveredPaths.length}/${item.discoveredPaths.length})',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF0A84FF),
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        isExpanded
                                            ? CupertinoIcons.chevron_up
                                            : CupertinoIcons.chevron_down,
                                        size: 11,
                                        color: const Color(0xFF0A84FF),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (item.statusMessage != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            item.statusMessage!,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: item.accentColor,
                            ),
                          ),
                        ],
                        if (item.errorMessage != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            item.errorMessage!,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFFFF453A),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  // 消費サイズ表示
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (item.isScanning || item.isCleaning)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CupertinoActivityIndicator(radius: 8),
                            const SizedBox(width: 8),
                            Text(
                              item.isCleaning ? '削除中...' : '計算中...',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ],
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: effectiveSize > 1024 * 1024 * 1024
                                ? const Color(0xFFFF9F0A)
                                    .withValues(alpha: 0.15)
                                : effectiveSize > 0
                                    ? const Color(0xFF0A84FF)
                                        .withValues(alpha: 0.12)
                                    : (isDark
                                        ? Colors.white.withValues(alpha: 0.05)
                                        : Colors.black.withValues(alpha: 0.05)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            formatBytes(effectiveSize),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: effectiveSize > 1024 * 1024 * 1024
                                  ? const Color(0xFFFF9F0A)
                                  : effectiveSize > 0
                                      ? const Color(0xFF0A84FF)
                                      : (isDark
                                          ? Colors.white38
                                          : Colors.black38),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  // 個別削除ボタン
                  OutlinedButton.icon(
                    onPressed: isInteractive
                        ? () => _confirmAndCleanSingle(index)
                        : null,
                    icon: const Icon(CupertinoIcons.trash, size: 14),
                    label: const Text('削除', style: TextStyle(fontSize: 12.5)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFFF453A),
                      side: BorderSide(
                        color: isInteractive
                            ? const Color(0xFFFF453A).withValues(alpha: 0.5)
                            : borderColor,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            Divider(height: 1, color: borderColor),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 6, 16, 10),
                child: Column(
                  children: [
                    for (final path in item.discoveredPaths)
                      Row(
                        children: [
                          Checkbox(
                            visualDensity: VisualDensity.compact,
                            value: !item.excludedPaths.contains(path),
                            activeColor: const Color(0xFF0A84FF),
                            onChanged: _isAnyCleaning
                                ? null
                                : (checked) {
                                    setState(() {
                                      final nextExcluded = {
                                        ...item.excludedPaths,
                                      };
                                      if (checked == true) {
                                        nextExcluded.remove(path);
                                      } else {
                                        nextExcluded.add(path);
                                      }
                                      final updated = item.copyWith(
                                        excludedPaths: nextExcluded,
                                      );
                                      _items[index] = updated.copyWith(
                                        isSelected: updated.isSelected &&
                                            updated.canClean,
                                      );
                                    });
                                  },
                          ),
                          Expanded(
                            child: Text(
                              item.discoveredPathLabels[path] ??
                                  _shortenPath(path),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontFamily: 'Menlo',
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (item.discoveredPathSizes[path] != null) ...[
                            const SizedBox(width: 10),
                            Text(
                              formatBytes(item.discoveredPathSizes[path]!),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ],
                          if (p.isAbsolute(path)) ...[
                            const SizedBox(width: 6),
                            Tooltip(
                              message: 'Finder で開く',
                              child: InkWell(
                                onTap: () => _openPathInFinder(path),
                                borderRadius: BorderRadius.circular(4),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    CupertinoIcons.arrow_up_right_square,
                                    size: 12,
                                    color: isDark
                                        ? Colors.white54
                                        : Colors.black54,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// フッター: 「選択中: 合計 ○○ GB 削減可能」＆「🚀 選択した項目を一括クリーンアップ」ボタン
  Widget _buildFooter(
    BuildContext context,
    bool isDark,
    Color cardColor,
    Color borderColor,
  ) {
    final canExecuteBatch =
        _selectedCount > 0 && !_isAnyScanning && !_isAnyCleaning;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: cardColor,
        border: Border(top: BorderSide(color: borderColor)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0A84FF).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    CupertinoIcons.chart_pie_fill,
                    size: 16,
                    color: Color(0xFF0A84FF),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '選択中 ($_selectedCount 項目): ',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                        Text(
                          '合計 ${formatBytes(_selectedBytes)} 削減可能',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0A84FF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isBatchWorking) ...[
                OutlinedButton(
                  onPressed: _cancelRequested
                      ? null
                      : () => setState(() => _cancelRequested = true),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFFF9F0A),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    _cancelRequested ? '中断中...' : '中断',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              FilledButton(
                onPressed: canExecuteBatch ? _confirmAndCleanSelected : null,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0A84FF),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isBatchWorking) ...[
                      const CupertinoActivityIndicator(
                        color: Colors.white,
                        radius: 8,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'クリーンアップ中 ($_batchProcessedCount / $_batchTotalCount)...',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ] else ...[
                      const Text(
                        '🚀 選択した項目を一括クリーンアップ',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
