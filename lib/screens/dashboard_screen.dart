import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';
import '../l10n/l10n_helper.dart';
import '../models/app_settings.dart';
import '../models/cache_item.dart';
import '../services/cache_category_catalog.dart';
import '../services/cache_cleaner_service.dart';
import '../services/settings_service.dart';
import '../widgets/cache_item_card.dart';
import '../widgets/confirm_clean_dialog.dart';
import '../widgets/dashboard_footer.dart';
import '../widgets/ecosystem_icon.dart';
import '../widgets/settings_dialog.dart';
import '../widgets/storage_summary_header.dart';

enum _BannerSeverity { success, warning, error }

enum _SortMode { impactOrder, sizeDesc, ecosystemOrder }

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    this.autoScanOnInit = true,
    this.service,
    this.settingsService,
    this.onLocaleCodeChanged,
    this.onThemeModeCodeChanged,
    this.selectRecommendedOnInitialScan = false,
    this.relocalizeItemsOnLocaleChange,
  });

  final bool autoScanOnInit;
  final CacheCleanerService? service;
  final SettingsService? settingsService;
  final ValueChanged<String?>? onLocaleCodeChanged;
  final ValueChanged<String?>? onThemeModeCodeChanged;
  final bool selectRecommendedOnInitialScan;
  final bool? relocalizeItemsOnLocaleChange;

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
  bool _didInitialAutoSelect = false;
  String? _bannerMessage;
  _BannerSeverity _bannerSeverity = _BannerSeverity.success;
  String? _lastLocaleName;

  // 絞り込み・並び替え・展開状態
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';
  CacheEcosystem? _ecosystemFilter;
  CleanupImpactLevel? _impactFilter;
  bool _hideZeroSize = false;
  _SortMode _sortMode = _SortMode.impactOrder;
  final Set<CacheCategoryType> _expandedTypes = {};

  static const int _maxScanConcurrency = 5;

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
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = resolveL10n(context);
    if (_lastLocaleName == l10n.localeName) return;
    _lastLocaleName = l10n.localeName;

    // カスタムサービス注入時はテストのダミー文言を維持するため、明示指定がない限り標準サービス時のみ再ローカライズ
    if (widget.relocalizeItemsOnLocaleChange ?? (widget.service == null)) {
      _items = relocalizeCacheItems(
        _items,
        homePath: _service.homePath,
        androidSdkPath: _service.androidSdkPath,
        projectsRoots: _effectiveProjectsRoots,
        l10n: l10n,
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  List<String> get _effectiveProjectsRoots =>
      _settings.projectsRootPaths ?? _service.defaultProjectsRoots;

  Future<void> _loadSettingsAndMaybeScan() async {
    final loaded = await widget.settingsService!.load();
    if (!mounted) return;
    final l10n = resolveL10n(context);
    setState(() {
      _settings = loaded;
      if (loaded.projectsRootPaths != null) {
        _applyProjectsRootsToItems(loaded.projectsRootPaths!, l10n);
      }
    });
    if (loaded.localeCode != null) {
      widget.onLocaleCodeChanged?.call(loaded.localeCode);
    }
    if (loaded.themeModeCode != null) {
      widget.onThemeModeCodeChanged?.call(loaded.themeModeCode);
    }
    if (widget.autoScanOnInit) {
      await _scanAll();
    }
  }

  List<int> _applyProjectsRootsToItems(
    List<String> rootPaths,
    AppLocalizations l10n,
  ) {
    final normalizedRoots = List<String>.unmodifiable(rootPaths);
    final primaryRoot =
        normalizedRoots.isNotEmpty ? normalizedRoots.first : null;
    final affectedIndices = <int>[];
    for (int i = 0; i < _items.length; i++) {
      if (isProjectScopedCategory(_items[i].type)) {
        affectedIndices.add(i);
        _items[i] = _items[i].copyWith(
          targetPath: primaryRoot,
          clearTargetPath: primaryRoot == null,
          targetPaths: normalizedRoots,
          commandOrPathHint: projectScopedHint(
            _items[i].type,
            normalizedRoots,
            homePath: _service.homePath,
            l10n: l10n,
          ),
        );
      }
    }
    return affectedIndices;
  }

  Future<void> _saveSettings(AppSettings updated) async {
    await widget.settingsService?.save(updated);
  }

  bool get _hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _ecosystemFilter != null ||
      _impactFilter != null ||
      _hideZeroSize;

  List<int> _visibleItemIndices(AppLocalizations l10n) {
    final query = _searchQuery.trim().toLowerCase();
    final indices = <int>[];
    for (int i = 0; i < _items.length; i++) {
      final item = _items[i];
      if (_ecosystemFilter != null && item.ecosystem != _ecosystemFilter) {
        continue;
      }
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
        final matchesEcosystem =
            item.ecosystem.shortLabel.toLowerCase().contains(query) ||
                item.ecosystem
                    .localizedLabel(l10n)
                    .toLowerCase()
                    .contains(query);
        if (!matchesTitle &&
            !matchesSubtitle &&
            !matchesHint &&
            !matchesEcosystem) {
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
    } else if (_sortMode == _SortMode.ecosystemOrder) {
      indices.sort((a, b) {
        final cmp =
            _items[a].ecosystem.index.compareTo(_items[b].ecosystem.index);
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
      _ecosystemFilter = null;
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
    if (widget.selectRecommendedOnInitialScan && !_didInitialAutoSelect) {
      _didInitialAutoSelect = true;
      _selectRecommendedItems();
    }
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
    if (!mounted) return;
    final l10n = resolveL10n(context);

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
        l10n: l10n,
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
          statusTone: result.statusTone,
        );
        final shouldKeepSelected = updated.isSelected && updated.canClean;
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

  /// 設定ダイアログを表示し、変更があれば保存・再スキャンする
  Future<void> _showSettingsDialog() async {
    final previousKeep = _settings.keepLatestCount;
    final previousEffectiveRoots = List<String>.of(_effectiveProjectsRoots);
    final previousLocale = _settings.localeCode;
    final previousTheme = _settings.themeModeCode;

    final updated = await showDialog<AppSettings>(
      context: context,
      builder: (_) => SettingsDialog(
        initialSettings: _settings,
        defaultProjectsRoots: _service.defaultProjectsRoots,
        homePath: _service.homePath,
      ),
    );
    if (updated == null || !mounted) return;

    final nextEffectiveRoots =
        updated.projectsRootPaths ?? _service.defaultProjectsRoots;
    final rootChanged = !listEquals(nextEffectiveRoots, previousEffectiveRoots);
    final l10n = resolveL10n(context);

    setState(() {
      _settings = updated;
      if (rootChanged) {
        _applyProjectsRootsToItems(nextEffectiveRoots, l10n);
      }
    });
    await _saveSettings(updated);

    final localeChanged = updated.localeCode != previousLocale;
    final themeChanged = updated.themeModeCode != previousTheme;
    final keepChanged = updated.keepLatestCount != previousKeep;

    if (localeChanged) {
      widget.onLocaleCodeChanged?.call(updated.localeCode);
    }
    if (themeChanged) {
      widget.onThemeModeCodeChanged?.call(updated.themeModeCode);
    }

    if (rootChanged) {
      _service.clearProjectRootsCache();
    }

    if (localeChanged && widget.autoScanOnInit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scanAll();
      });
    } else if (keepChanged) {
      await _scanAll();
    } else if (rootChanged) {
      final affected = [
        for (int i = 0; i < _items.length; i++)
          if (isProjectScopedCategory(_items[i].type)) i,
      ];
      await _scanIndices(affected);
    }
  }

  /// 個別削除
  Future<void> _confirmAndCleanSingle(int index) async {
    final item = _items[index];
    if (!item.canClean || _isAnyCleaning) return;
    final l10n = resolveL10n(context);

    final detailMessage = buildSingleCleanConfirmMessage(
      item,
      keepLatestCount: _settings.keepLatestCount,
      moveToTrash: _settings.moveToTrash,
      l10n: l10n,
    );
    final commands = buildCleanupCommandsForItem(
      item,
      homePath: _service.homePath,
      moveToTrash: _settings.moveToTrash,
      l10n: l10n,
    );

    final hasCliDelete = usesCliDirectDelete(item.type);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => ConfirmCleanDialog(
        title: l10n.confirmSingleTitle(item.title),
        message: detailMessage,
        items: commands,
        runningToolWarnings: _runningToolsForItems([item]),
        showTrashCliNote: _settings.moveToTrash && hasCliDelete,
        confirmLabel: _settings.moveToTrash
            ? (hasCliDelete
                ? l10n.confirmActionRunCleanup
                : l10n.confirmActionTrash)
            : l10n.confirmActionDelete,
      ),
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
    final l10n = resolveL10n(context);

    final selectedItems = [for (final i in selectedIndices) _items[i]];
    final commandLines = <String>[];
    for (int idx = 0; idx < selectedItems.length; idx++) {
      final item = selectedItems[idx];
      if (idx > 0) {
        commandLines.add('');
      }
      commandLines
          .add('# ${item.title} (${formatBytes(item.effectiveSizeBytes)})');
      commandLines.addAll(
        buildCleanupCommandsForItem(
          item,
          homePath: _service.homePath,
          moveToTrash: _settings.moveToTrash,
          l10n: l10n,
        ),
      );
    }

    final hasCliDelete =
        selectedItems.any((e) => usesCliDirectDelete(e.type));

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => ConfirmCleanDialog(
        title: l10n.confirmBatchTitle(selectedIndices.length),
        message: l10n.confirmBatchMessage(
          _settings.moveToTrash
              ? l10n.confirmActionTrashNoun
              : l10n.confirmActionDeleteNoun,
          formatBytes(_selectedBytes),
        ),
        items: commandLines,
        runningToolWarnings: _runningToolsForItems(selectedItems),
        showTrashCliNote: _settings.moveToTrash && hasCliDelete,
        confirmLabel: _settings.moveToTrash && !hasCliDelete
            ? l10n.confirmBatchTrashButton
            : l10n.confirmBatchDeleteButton,
      ),
    );
    if (confirmed != true || !mounted) return;

    await _executeCleanForIndices(selectedIndices);
  }

  Future<void> _executeCleanForIndices(List<int> indices) async {
    final l10n = resolveL10n(context);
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
          statusMessage: l10n.itemCleaningStatus,
          statusTone: CacheStatusTone.neutral,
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
                statusMessage: l10n.itemCanceledStatus,
                statusTone: CacheStatusTone.warning,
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
          l10n: l10n,
        );
        successCount++;
        ScanResult? scanResult;
        try {
          scanResult = await _service.scanItem(
            _items[i],
            keepLatestCount: _settings.keepLatestCount,
            l10n: l10n,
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
            statusTone: CacheStatusTone.success,
          );
        });
      } catch (e) {
        failureCount++;
        ScanResult? scanResult;
        try {
          scanResult = await _service.scanItem(
            _items[i],
            keepLatestCount: _settings.keepLatestCount,
            l10n: l10n,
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
            statusTone: scanResult?.statusTone ?? CacheStatusTone.neutral,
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
      relatedTypes.addAll(relatedCategoriesToRescan(_items[i].type));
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
    final freedLabel = formatBytes(freedBytes);

    final _BannerSeverity severity;
    final String message;
    if (wasCanceled) {
      final remainingCount = indices.length - processedIndices.length;
      severity = _BannerSeverity.warning;
      message = l10n.bannerCanceled(successCount, remainingCount, freedLabel);
    } else if (failureCount == 0) {
      severity = _BannerSeverity.success;
      message = l10n.bannerSuccess(freedLabel);
    } else if (successCount > 0) {
      severity = _BannerSeverity.warning;
      message = l10n.bannerPartialWarning(
        successCount,
        failureCount,
        freedLabel,
      );
    } else {
      severity = _BannerSeverity.error;
      message = freedBytes > 0
          ? l10n.bannerFailureWithFreed(failureCount, freedLabel)
          : l10n.bannerFailure(failureCount);
    }

    setState(() {
      _isBatchWorking = false;
      _cancelRequested = false;
      _diskSpaceInfo = diskInfo;
      _bannerSeverity = severity;
      _bannerMessage = message;
    });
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
    if (isProjectScopedCategory(item.type) && item.targetPaths.length != 1) {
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

  @override
  Widget build(BuildContext context) {
    final l10n = resolveL10n(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF16171B) : const Color(0xFFF3F4F8);
    final cardColor = isDark ? const Color(0xFF21232A) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.07);

    final allCleanableSelected = _items.where((e) => e.canClean).isNotEmpty &&
        _items.where((e) => e.canClean).every((e) => e.isSelected);
    final visibleIndices = _visibleItemIndices(l10n);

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
              StorageSummaryHeader(
                isDark: isDark,
                cardColor: cardColor,
                borderColor: borderColor,
                diskSpaceInfo: _diskSpaceInfo,
                totalDetectedBytes: _totalDetectedBytes,
                selectedBytes: _selectedBytes,
                moveToTrash: _settings.moveToTrash,
                isAnyScanning: _isAnyScanning,
                isAnyCleaning: _isAnyCleaning,
                onOpenSettings: _showSettingsDialog,
                onRescan: _scanAll,
              ),
              if (_bannerMessage != null) _buildStatusBanner(isDark),
              _buildListToolbar(
                isDark,
                allCleanableSelected,
                visibleIndices.length,
                l10n,
              ),
              _buildFilterBar(isDark, borderColor, l10n),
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
                              l10n.emptyFilterResult,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              onPressed: _resetFilters,
                              child: Text(l10n.resetFilters),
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
                          final item = _items[index];
                          return CacheItemCard(
                            item: item,
                            homePath: _service.homePath,
                            isDark: isDark,
                            cardColor: cardColor,
                            borderColor: borderColor,
                            isAnyScanning: _isAnyScanning,
                            isAnyCleaning: _isAnyCleaning,
                            runningTools: _runningToolsForItems([item]),
                            isExpanded: _expandedTypes.contains(item.type),
                            canOpenInFinder: _canOpenInFinder(item),
                            onToggleSelected: (selected) {
                              setState(() {
                                _items[index] =
                                    item.copyWith(isSelected: selected);
                              });
                            },
                            onPickProjectsDirectory: _showSettingsDialog,
                            onOpenInFinder: () => _openInFinder(item),
                            onOpenPathInFinder: _openPathInFinder,
                            onToggleExpanded: () {
                              setState(() {
                                if (!_expandedTypes.add(item.type)) {
                                  _expandedTypes.remove(item.type);
                                }
                              });
                            },
                            onTogglePathExcluded: (path, include) {
                              setState(() {
                                final nextExcluded = {...item.excludedPaths};
                                if (include) {
                                  nextExcluded.remove(path);
                                } else {
                                  nextExcluded.add(path);
                                }
                                final updated = item.copyWith(
                                  excludedPaths: nextExcluded,
                                );
                                _items[index] = updated.copyWith(
                                  isSelected:
                                      updated.isSelected && updated.canClean,
                                );
                              });
                            },
                            onCleanSingle: () => _confirmAndCleanSingle(index),
                          );
                        },
                      ),
              ),
              DashboardFooter(
                isDark: isDark,
                cardColor: cardColor,
                borderColor: borderColor,
                selectedCount: _selectedCount,
                selectedBytes: _selectedBytes,
                isAnyScanning: _isAnyScanning,
                isAnyCleaning: _isAnyCleaning,
                isBatchWorking: _isBatchWorking,
                batchProcessedCount: _batchProcessedCount,
                batchTotalCount: _batchTotalCount,
                cancelRequested: _cancelRequested,
                onCancel: () => setState(() => _cancelRequested = true),
                onExecuteBatch: _confirmAndCleanSelected,
              ),
            ],
          ),
        ),
      ),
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
    AppLocalizations l10n,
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
        ? l10n.toolbarTitleFiltered(visibleCount, _items.length)
        : l10n.toolbarTitleAll(_items.length);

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
                  label: Text(
                    l10n.selectRecommended,
                    style: const TextStyle(fontSize: 12.5),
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
                  label: Text(
                    l10n.selectAll,
                    style: const TextStyle(fontSize: 12.5),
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
                  label: Text(
                    l10n.deselectAll,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(
    bool isDark,
    Color borderColor,
    AppLocalizations l10n,
  ) {
    final impactOptions = <(CleanupImpactLevel?, String)>[
      (null, l10n.filterAll),
      (CleanupImpactLevel.recommended, l10n.filterRecommended),
      (CleanupImpactLevel.rebuildNeeded, l10n.filterRebuild),
      (CleanupImpactLevel.redownloadNeeded, l10n.filterRedownload),
      (CleanupImpactLevel.caution, l10n.filterCaution),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            Wrap(
              spacing: 5,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
          SizedBox(
            width: 170,
            height: 32,
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: (value) => setState(() => _searchQuery = value),
              style: const TextStyle(fontSize: 12.5),
              decoration: InputDecoration(
                hintText: l10n.searchHint,
                hintStyle: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white38 : Colors.black45,
                ),
                prefixIcon: const Icon(CupertinoIcons.search, size: 14),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 30,
                  minHeight: 32,
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(
                          CupertinoIcons.xmark_circle_fill,
                          size: 14,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 28,
                  minHeight: 32,
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 6,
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
          Container(
            height: 32,
            decoration: BoxDecoration(
              color:
                  isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const Key('ecosystem_filter_dropdown'),
                value: _ecosystemFilter?.name ?? 'all',
                isDense: true,
                iconSize: 18,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                borderRadius: BorderRadius.circular(8),
                focusColor: Colors.transparent,
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? Colors.white : Colors.black87,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'all',
                    child: Text(l10n.filterAllEcosystems),
                  ),
                  for (final eco in CacheEcosystem.values)
                    DropdownMenuItem(
                      value: eco.name,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          EcosystemIcon(
                            ecosystem: eco,
                            size: 14,
                            color: isDark ? Colors.white70 : Colors.black54,
                          ),
                          const SizedBox(width: 6),
                          Text(eco.localizedLabel(l10n)),
                        ],
                      ),
                    ),
                ],
                onChanged: (value) {
                  setState(() {
                    if (value == null || value == 'all') {
                      _ecosystemFilter = null;
                    } else {
                      _ecosystemFilter = CacheEcosystem.values.firstWhere(
                        (e) => e.name == value,
                      );
                    }
                  });
                },
              ),
            ),
          ),
          for (final (level, label) in impactOptions)
            ChoiceChip(
              label: Text(label, style: const TextStyle(fontSize: 11.5)),
              selected: _impactFilter == level,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onSelected: (_) => setState(() => _impactFilter = level),
            ),
              ],
            ),
            Wrap(
              spacing: 5,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  label: Text(
                    l10n.hideZeroSize,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  selected: _hideZeroSize,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onSelected: (val) => setState(() => _hideZeroSize = val),
                ),
          Container(
            height: 32,
            decoration: BoxDecoration(
              color:
                  isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<_SortMode>(
                key: const Key('sort_mode_dropdown'),
                value: _sortMode,
                isDense: true,
                iconSize: 18,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                borderRadius: BorderRadius.circular(8),
                focusColor: Colors.transparent,
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? Colors.white : Colors.black87,
                ),
                selectedItemBuilder: (context) => [
                  for (final label in [
                    l10n.sortImpactOrder,
                    l10n.sortSizeDesc,
                    l10n.sortEcosystemOrder,
                  ])
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.arrow_up_arrow_down,
                          size: 12,
                          color: isDark ? Colors.white70 : Colors.black54,
                        ),
                        const SizedBox(width: 4),
                        Text(label),
                      ],
                    ),
                ],
                items: [
                  DropdownMenuItem(
                    value: _SortMode.impactOrder,
                    child: Text(l10n.sortImpactOrder),
                  ),
                  DropdownMenuItem(
                    value: _SortMode.sizeDesc,
                    child: Text(l10n.sortSizeDesc),
                  ),
                  DropdownMenuItem(
                    value: _SortMode.ecosystemOrder,
                    child: Text(l10n.sortEcosystemOrder),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _sortMode = value);
                  }
                },
              ),
            ),
          ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
