import 'package:material_ui/material_ui.dart';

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
  String get label {
    switch (this) {
      case CleanupImpactLevel.recommended:
        return '推奨・再生成なし';
      case CleanupImpactLevel.rebuildNeeded:
        return '次回ビルド時のみ再生成';
      case CleanupImpactLevel.redownloadNeeded:
        return 'パッケージ再取得が発生';
      case CleanupImpactLevel.caution:
        return '要確認（履歴・データ初期化）';
    }
  }

  String get tooltip {
    switch (this) {
      case CleanupImpactLevel.recommended:
        return '過去の不要ファイルやインストーラキャッシュのため、削除しても現在の開発作業で再生成されず安全に容量を空けられます。';
      case CleanupImpactLevel.rebuildNeeded:
        return '過去プロジェクトの不要分は完全に消えますが、現在開発中のプロジェクトは次回ビルド時に再ビルドが走ります。';
      case CleanupImpactLevel.redownloadNeeded:
        return '古いバージョンのキャッシュは消えますが、現在使用中のパッケージは次回インストール・ビルド時に再ダウンロードされます。';
      case CleanupImpactLevel.caution:
        return 'リリース用アーカイブ履歴の削除やシミュレータの全データ初期化を行うため、必要なデータがないか確認してから実行してください。';
    }
  }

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
    this.discoveredPaths = const [],
    this.discoveredPathLabels = const {},
    this.overlappingBytesByType = const {},
    this.sizeBytes = 0,
    this.exists = false,
    this.isSelected = false,
    this.isScanning = false,
    this.isCleaning = false,
    this.statusMessage,
    this.errorMessage,
  });

  final CacheCategoryType type;
  final String title;
  final String subtitle;
  final String commandOrPathHint;
  final IconData icon;
  final CleanupImpactLevel impactLevel;
  final String? targetPath;
  final List<String> discoveredPaths;
  final Map<String, String> discoveredPathLabels;
  final Map<CacheCategoryType, int> overlappingBytesByType;
  final int sizeBytes;
  final bool exists;
  final bool isSelected;
  final bool isScanning;
  final bool isCleaning;
  final String? statusMessage;
  final String? errorMessage;

  /// アイコンやステータス表示に使うアクセントカラーは影響度バッジの色と統一
  Color get accentColor => impactLevel.color;

  bool get canClean => !isScanning && !isCleaning && sizeBytes > 0;

  /// 「推奨項目のみ選択」の対象かどうか（🟢 推奨・再生成なし のみ）
  bool get isRecommendedForQuickClean =>
      canClean && impactLevel == CleanupImpactLevel.recommended;

  CacheItem copyWith({
    String? title,
    String? subtitle,
    String? commandOrPathHint,
    CleanupImpactLevel? impactLevel,
    String? targetPath,
    List<String>? discoveredPaths,
    Map<String, String>? discoveredPathLabels,
    Map<CacheCategoryType, int>? overlappingBytesByType,
    int? sizeBytes,
    bool? exists,
    bool? isSelected,
    bool? isScanning,
    bool? isCleaning,
    String? statusMessage,
    bool clearStatusMessage = false,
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
      targetPath: targetPath ?? this.targetPath,
      discoveredPaths: discoveredPaths ?? this.discoveredPaths,
      discoveredPathLabels: discoveredPathLabels ?? this.discoveredPathLabels,
      overlappingBytesByType:
          overlappingBytesByType ?? this.overlappingBytesByType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      exists: exists ?? this.exists,
      isSelected: isSelected ?? this.isSelected,
      isScanning: isScanning ?? this.isScanning,
      isCleaning: isCleaning ?? this.isCleaning,
      statusMessage:
          clearStatusMessage ? null : (statusMessage ?? this.statusMessage),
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
    if (item.sizeBytes <= 0) continue;
    total += item.sizeBytes;
    for (final entry in item.overlappingBytesByType.entries) {
      final other = byType[entry.key];
      if (other != null && other.sizeBytes > 0) {
        overlap += entry.value.clamp(0, other.sizeBytes).clamp(0, item.sizeBytes);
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
