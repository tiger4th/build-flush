import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_helper.dart';

/// キャッシュ項目の種別
enum CacheCategoryType {
  xcodeDerivedData,
  xcodePreviews,
  xcodeDocumentationCache,
  xcodeLogs,
  xcodeArchives,
  iosSimulators,
  iosUnavailableSimulators,
  iosSimulatorRuntimes,
  iosDeviceSupport,
  swiftPackageManager,
  cocoapods,
  cocoapodsRepos,
  gradle,
  gradleWrapperDists,
  gradleDaemonLogs,
  androidStudioCache,
  androidBuildCache,
  androidSdkNdk,
  androidSdkSystemImages,
  androidAvdCache,
  pubCache,
  fvmVersions,
  flutterBuildDirs,
  flutterDartToolBuild,
  flutterAndroidGradleDirs,
  flutterPodsDirs,
  homebrewCache,
  nodePackageCache,
}

/// 対象キャッシュが属する開発エコシステム
enum CacheEcosystem {
  xcode,
  android,
  flutter,
  cliTools,
}

extension CacheEcosystemExt on CacheEcosystem {
  String get shortLabel {
    switch (this) {
      case CacheEcosystem.xcode:
        return 'Xcode';
      case CacheEcosystem.android:
        return 'Android';
      case CacheEcosystem.flutter:
        return 'Flutter';
      case CacheEcosystem.cliTools:
        return 'CLI';
    }
  }

  String localizedLabel(AppLocalizations l10n) {
    switch (this) {
      case CacheEcosystem.xcode:
        return l10n.ecosystemXcode;
      case CacheEcosystem.android:
        return l10n.ecosystemAndroid;
      case CacheEcosystem.flutter:
        return l10n.ecosystemFlutter;
      case CacheEcosystem.cliTools:
        return l10n.ecosystemCliTools;
    }
  }

  IconData get icon {
    switch (this) {
      case CacheEcosystem.xcode:
        return Icons.apple;
      case CacheEcosystem.android:
        return Icons.android;
      case CacheEcosystem.flutter:
        return Icons.flutter_dash;
      case CacheEcosystem.cliTools:
        return Icons.terminal;
    }
  }
}

extension CacheCategoryTypeExt on CacheCategoryType {
  CacheEcosystem get ecosystem {
    switch (this) {
      case CacheCategoryType.iosDeviceSupport:
      case CacheCategoryType.iosUnavailableSimulators:
      case CacheCategoryType.xcodeDocumentationCache:
      case CacheCategoryType.xcodeLogs:
      case CacheCategoryType.xcodeDerivedData:
      case CacheCategoryType.xcodePreviews:
      case CacheCategoryType.cocoapods:
      case CacheCategoryType.cocoapodsRepos:
      case CacheCategoryType.swiftPackageManager:
      case CacheCategoryType.xcodeArchives:
      case CacheCategoryType.iosSimulatorRuntimes:
      case CacheCategoryType.iosSimulators:
        return CacheEcosystem.xcode;
      case CacheCategoryType.gradleWrapperDists:
      case CacheCategoryType.gradleDaemonLogs:
      case CacheCategoryType.androidStudioCache:
      case CacheCategoryType.androidBuildCache:
      case CacheCategoryType.gradle:
      case CacheCategoryType.androidSdkNdk:
      case CacheCategoryType.androidSdkSystemImages:
      case CacheCategoryType.androidAvdCache:
        return CacheEcosystem.android;
      case CacheCategoryType.flutterDartToolBuild:
      case CacheCategoryType.flutterAndroidGradleDirs:
      case CacheCategoryType.pubCache:
      case CacheCategoryType.flutterBuildDirs:
      case CacheCategoryType.flutterPodsDirs:
      case CacheCategoryType.fvmVersions:
        return CacheEcosystem.flutter;
      case CacheCategoryType.homebrewCache:
      case CacheCategoryType.nodePackageCache:
        return CacheEcosystem.cliTools;
    }
  }
}

/// 削除時の影響度・推奨度レベル
enum CleanupImpactLevel {
  /// 🟢 推奨: 消しても現在の作業でほぼ再生成されず、デメリットがほぼ無い
  recommended,

  /// 🔵 再ビルド発生: 過去案件のゴミは消えるが、アクティブ案件の次回ビルドに時間がかかる
  rebuildNeeded,

  /// 🟠 再取得発生: 次回 pub get / pod install / ビルド時にパッケージの再ダウンロードが発生
  redownloadNeeded,

  /// 🔴 要確認: アーカイブ履歴やシミュレータ全初期化など、意図を確認して消すべき項目
  caution,
}

extension CleanupImpactLevelExt on CleanupImpactLevel {
  String localizedLabel(AppLocalizations l10n) {
    switch (this) {
      case CleanupImpactLevel.recommended:
        return l10n.impactRecommendedLabel;
      case CleanupImpactLevel.rebuildNeeded:
        return l10n.impactRebuildLabel;
      case CleanupImpactLevel.redownloadNeeded:
        return l10n.impactRedownloadLabel;
      case CleanupImpactLevel.caution:
        return l10n.impactCautionLabel;
    }
  }

  String localizedTooltip(AppLocalizations l10n) {
    switch (this) {
      case CleanupImpactLevel.recommended:
        return l10n.impactRecommendedTooltip;
      case CleanupImpactLevel.rebuildNeeded:
        return l10n.impactRebuildTooltip;
      case CleanupImpactLevel.redownloadNeeded:
        return l10n.impactRedownloadTooltip;
      case CleanupImpactLevel.caution:
        return l10n.impactCautionTooltip;
    }
  }

  String get label => localizedLabel(defaultFallbackL10n());

  String get tooltip => localizedTooltip(defaultFallbackL10n());

  Color get color {
    switch (this) {
      case CleanupImpactLevel.recommended:
        return const Color(0xFF30D158);
      case CleanupImpactLevel.rebuildNeeded:
        return const Color(0xFF0A84FF);
      case CleanupImpactLevel.redownloadNeeded:
        return const Color(0xFFFF9F0A);
      case CleanupImpactLevel.caution:
        return const Color(0xFFFF453A);
    }
  }
}

/// Mac 本体のディスク容量情報
class DiskSpaceInfo {
  const DiskSpaceInfo({
    required this.totalBytes,
    required this.availableBytes,
  });

  final int totalBytes;
  final int availableBytes;

  int get usedBytes => (totalBytes - availableBytes).clamp(0, totalBytes);

  double get usedRatio =>
      totalBytes > 0 ? (usedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;
}

/// 事前チェックで検出する起動中の開発ツール
enum RunningDevTool {
  xcode,
  androidStudio,
  gradleDaemon,
  androidEmulator,
}

extension RunningDevToolExt on RunningDevTool {
  String localizedLabel(AppLocalizations l10n) {
    switch (this) {
      case RunningDevTool.xcode:
        return l10n.toolXcode;
      case RunningDevTool.androidStudio:
        return l10n.toolAndroidStudio;
      case RunningDevTool.gradleDaemon:
        return l10n.toolGradleDaemon;
      case RunningDevTool.androidEmulator:
        return l10n.toolAndroidEmulator;
    }
  }

  String get label => localizedLabel(defaultFallbackL10n());

  Set<CacheCategoryType> get affectedCategories {
    switch (this) {
      case RunningDevTool.xcode:
        return const {
          CacheCategoryType.xcodeDerivedData,
          CacheCategoryType.xcodePreviews,
          CacheCategoryType.xcodeDocumentationCache,
          CacheCategoryType.xcodeLogs,
          CacheCategoryType.xcodeArchives,
          CacheCategoryType.iosDeviceSupport,
          CacheCategoryType.iosSimulators,
          CacheCategoryType.iosUnavailableSimulators,
          CacheCategoryType.iosSimulatorRuntimes,
          CacheCategoryType.swiftPackageManager,
        };
      case RunningDevTool.androidStudio:
        return const {
          CacheCategoryType.androidStudioCache,
          CacheCategoryType.androidBuildCache,
          CacheCategoryType.gradle,
          CacheCategoryType.gradleWrapperDists,
          CacheCategoryType.gradleDaemonLogs,
          CacheCategoryType.androidSdkNdk,
          CacheCategoryType.androidSdkSystemImages,
          CacheCategoryType.androidAvdCache,
        };
      case RunningDevTool.gradleDaemon:
        return const {
          CacheCategoryType.gradle,
          CacheCategoryType.gradleWrapperDists,
          CacheCategoryType.gradleDaemonLogs,
          CacheCategoryType.flutterAndroidGradleDirs,
        };
      case RunningDevTool.androidEmulator:
        return const {
          CacheCategoryType.androidAvdCache,
          CacheCategoryType.androidSdkSystemImages,
        };
    }
  }
}

/// 状態メッセージの表示トーン（影響度バッジとは独立してメッセージの意味を表す）
enum CacheStatusTone {
  /// 通常情報（例: クリーンな状態・保護中・検出件数）
  neutral,

  /// 設定・操作の案内（例: 対象フォルダ未設定）
  info,

  /// 処理成功（例: 削除・ゴミ箱移動完了）
  success,

  /// 警告（例: 情報取得失敗・中断・フォルダ不存在）
  warning,
}

/// 各クリーンアップ項目の状態を表すモデル
class CacheItem {
  const CacheItem({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.commandOrPathHint,
    required this.icon,
    required this.impactLevel,
    this.targetPath,
    this.targetPaths = const [],
    this.discoveredPaths = const [],
    this.discoveredPathLabels = const {},
    this.discoveredPathSizes = const {},
    this.excludedPaths = const {},
    this.overlappingBytesByType = const {},
    this.sizeBytes = 0,
    this.exists = false,
    this.isSelected = false,
    this.isScanning = false,
    this.isCleaning = false,
    this.statusMessage,
    this.statusTone = CacheStatusTone.neutral,
    this.errorMessage,
  });

  final CacheCategoryType type;
  final String title;
  final String subtitle;
  final String commandOrPathHint;
  final IconData icon;
  final CleanupImpactLevel impactLevel;
  final String? targetPath;
  final List<String> targetPaths;
  final List<String> discoveredPaths;
  final Map<String, String> discoveredPathLabels;
  final Map<String, int> discoveredPathSizes;
  final Set<String> excludedPaths;
  final Map<CacheCategoryType, int> overlappingBytesByType;
  final int sizeBytes;
  final bool exists;
  final bool isSelected;
  final bool isScanning;
  final bool isCleaning;
  final String? statusMessage;
  final CacheStatusTone statusTone;
  final String? errorMessage;

  /// この項目が属する開発エコシステム
  CacheEcosystem get ecosystem => type.ecosystem;

  /// アイコンと影響度バッジに使うアクセントカラー（影響度レベルの色と統一）
  Color get accentColor => impactLevel.color;

  /// 除外されていない実行対象の検出パス一覧
  List<String> get activeDiscoveredPaths =>
      discoveredPaths.where((path) => !excludedPaths.contains(path)).toList();

  /// 個別除外を考慮した実効サイズ
  int get effectiveSizeBytes {
    if (excludedPaths.isEmpty) return sizeBytes;
    if (discoveredPaths.isNotEmpty &&
        discoveredPaths.every(excludedPaths.contains)) {
      return 0;
    }
    int excludedBytes = 0;
    for (final path in excludedPaths) {
      if (discoveredPaths.contains(path)) {
        excludedBytes += discoveredPathSizes[path] ?? 0;
      }
    }
    return (sizeBytes - excludedBytes).clamp(0, sizeBytes);
  }

  bool get canClean => !isScanning && !isCleaning && effectiveSizeBytes > 0;

  /// 「推奨項目のみ選択」の対象かどうか（🟢 推奨・再生成なし のみ）
  bool get isRecommendedForQuickClean =>
      canClean && impactLevel == CleanupImpactLevel.recommended;

  CacheItem copyWith({
    String? title,
    String? subtitle,
    String? commandOrPathHint,
    CleanupImpactLevel? impactLevel,
    String? targetPath,
    bool clearTargetPath = false,
    List<String>? targetPaths,
    List<String>? discoveredPaths,
    Map<String, String>? discoveredPathLabels,
    Map<String, int>? discoveredPathSizes,
    Set<String>? excludedPaths,
    Map<CacheCategoryType, int>? overlappingBytesByType,
    int? sizeBytes,
    bool? exists,
    bool? isSelected,
    bool? isScanning,
    bool? isCleaning,
    String? statusMessage,
    bool clearStatusMessage = false,
    CacheStatusTone? statusTone,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return CacheItem(
      type: type,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      commandOrPathHint: commandOrPathHint ?? this.commandOrPathHint,
      icon: icon,
      impactLevel: impactLevel ?? this.impactLevel,
      targetPath: clearTargetPath ? null : (targetPath ?? this.targetPath),
      targetPaths: targetPaths ?? this.targetPaths,
      discoveredPaths: discoveredPaths ?? this.discoveredPaths,
      discoveredPathLabels: discoveredPathLabels ?? this.discoveredPathLabels,
      discoveredPathSizes: discoveredPathSizes ?? this.discoveredPathSizes,
      excludedPaths: excludedPaths ?? this.excludedPaths,
      overlappingBytesByType:
          overlappingBytesByType ?? this.overlappingBytesByType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      exists: exists ?? this.exists,
      isSelected: isSelected ?? this.isSelected,
      isScanning: isScanning ?? this.isScanning,
      isCleaning: isCleaning ?? this.isCleaning,
      statusMessage:
          clearStatusMessage ? null : (statusMessage ?? this.statusMessage),
      statusTone: clearStatusMessage
          ? CacheStatusTone.neutral
          : (statusTone ?? this.statusTone),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// 複数項目の合計バイト数を、カテゴリ間の重複計上分を差し引いて算出する
int calculateDeduplicatedBytes(Iterable<CacheItem> items) {
  final list = items.toList();
  final byType = <CacheCategoryType, CacheItem>{
    for (final item in list) item.type: item,
  };

  int total = 0;
  int overlap = 0;
  for (final item in list) {
    final itemSize = item.effectiveSizeBytes;
    if (itemSize <= 0) continue;
    total += itemSize;
    for (final entry in item.overlappingBytesByType.entries) {
      final other = byType[entry.key];
      final otherSize = other?.effectiveSizeBytes ?? 0;
      if (otherSize > 0) {
        overlap += entry.value.clamp(0, otherSize).clamp(0, itemSize);
      }
    }
  }
  return (total - overlap).clamp(0, total);
}

/// バイト数を読みやすい単位（GB / MB / KB / B）にフォーマットするユーティリティ
String formatBytes(int bytes) {
  if (bytes <= 0) return '0 MB';
  const double kb = 1024;
  const double mb = kb * 1024;
  const double gb = mb * 1024;

  if (bytes >= gb) {
    final value = bytes / gb;
    return '${value.toStringAsFixed(value >= 10 ? 1 : 2)} GB';
  } else if (bytes >= mb) {
    final value = bytes / mb;
    return '${value.toStringAsFixed(value >= 10 ? 1 : 2)} MB';
  } else if (bytes >= kb) {
    final value = bytes / kb;
    return '${value.toStringAsFixed(0)} KB';
  } else {
    return '$bytes B';
  }
}
