import 'package:flutter/material.dart';

/// キャッシュ項目の種別
enum CacheCategoryType {
  xcodeDerivedData,
  xcodeArchives,
  iosSimulators,
  iosUnavailableSimulators,
  iosDeviceSupport,
  swiftPackageManager,
  cocoapods,
  gradle,
  gradleWrapperDists,
  pubCache,
  flutterBuildDirs,
  homebrewCache,
  nodePackageCache,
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
    required this.accentColor,
    this.targetPath,
    this.discoveredPaths = const [],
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
  final Color accentColor;
  final String? targetPath;
  final List<String> discoveredPaths;
  final int sizeBytes;
  final bool exists;
  final bool isSelected;
  final bool isScanning;
  final bool isCleaning;
  final String? statusMessage;
  final String? errorMessage;

  bool get isCommandAlwaysExecutable =>
      type == CacheCategoryType.iosSimulators ||
      type == CacheCategoryType.iosUnavailableSimulators;

  bool get canClean =>
      !isScanning &&
      !isCleaning &&
      (sizeBytes > 0 || (isCommandAlwaysExecutable && exists));

  CacheItem copyWith({
    String? title,
    String? subtitle,
    String? commandOrPathHint,
    String? targetPath,
    List<String>? discoveredPaths,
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
      accentColor: accentColor,
      targetPath: targetPath ?? this.targetPath,
      discoveredPaths: discoveredPaths ?? this.discoveredPaths,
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
