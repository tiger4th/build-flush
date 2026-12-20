import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n_helper.dart';
import '../models/cache_item.dart';

/// ダッシュボード上部ヘッダー（アプリタイトル・設定/再スキャンボタン・ストレージ使用状況バー）
class StorageSummaryHeader extends StatelessWidget {
  const StorageSummaryHeader({
    super.key,
    required this.isDark,
    required this.cardColor,
    required this.borderColor,
    required this.diskSpaceInfo,
    required this.totalDetectedBytes,
    required this.selectedBytes,
    required this.moveToTrash,
    required this.isAnyScanning,
    required this.isAnyCleaning,
    required this.onOpenSettings,
    required this.onRescan,
  });

  final bool isDark;
  final Color cardColor;
  final Color borderColor;
  final DiskSpaceInfo? diskSpaceInfo;
  final int totalDetectedBytes;
  final int selectedBytes;
  final bool moveToTrash;
  final bool isAnyScanning;
  final bool isAnyCleaning;
  final VoidCallback onOpenSettings;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    final l10n = resolveL10n(context);
    final disk = diskSpaceInfo;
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
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        const Text(
                          'BuildFlush',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                        ),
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
                          child: Text(
                            l10n.appBadge,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0A84FF),
                            ),
                          ),
                        ),
                        if (moveToTrash)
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
                            child: Text(
                              l10n.trashModeBadge,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF30D158),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.appTagline,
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
                message: l10n.settingsTooltip,
                child: IconButton.outlined(
                  onPressed:
                      (isAnyScanning || isAnyCleaning) ? null : onOpenSettings,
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
                message: l10n.rescanTooltip,
                child: FilledButton.tonalIcon(
                  onPressed: (isAnyScanning || isAnyCleaning) ? null : onRescan,
                  icon: isAnyScanning
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CupertinoActivityIndicator(radius: 7),
                        )
                      : const Icon(CupertinoIcons.refresh, size: 16),
                  label: Text(
                    isAnyScanning ? l10n.scanningLabel : l10n.rescanLabel,
                  ),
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
                    totalDetectedBytes.clamp(0, usedBytes);
                final selectedCacheBytes =
                    selectedBytes.clamp(0, detectedCacheBytes);
                final unselectedCacheBytes =
                    (detectedCacheBytes - selectedCacheBytes)
                        .clamp(0, detectedCacheBytes);
                final otherUsedBytes =
                    (usedBytes - detectedCacheBytes).clamp(0, usedBytes);

                final cacheOfTotalPct = totalBytes > 0
                    ? (totalDetectedBytes / totalBytes * 100)
                    : 0.0;
                final cacheOfUsedPct = usedBytes > 0
                    ? (totalDetectedBytes / usedBytes * 100)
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
                        Text(
                          l10n.storageTitle,
                          style: const TextStyle(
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
                                    l10n.storageSummary(
                                      formatBytes(disk.availableBytes),
                                      formatBytes(disk.totalBytes),
                                      (usedRatio * 100).toStringAsFixed(1),
                                    ),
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
                                : Text(
                                    l10n.storageLoading,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: const TextStyle(fontSize: 12),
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
                                                l10n.storageTooltipOtherUsed(
                                              formatBytes(otherUsedBytes),
                                            ),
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
                                            message: l10n
                                                .storageTooltipUnselectedCache(
                                              formatBytes(unselectedCacheBytes),
                                            ),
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
                                            message: l10n
                                                .storageTooltipSelectedCache(
                                              formatBytes(selectedCacheBytes),
                                            ),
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
                                    ? l10n.legendOtherUsed(
                                        formatBytes(otherUsedBytes),
                                      )
                                    : l10n.legendOtherUsedUnknown,
                                isDark: isDark,
                              ),
                              _buildLegendDot(
                                color: const Color(0xFFFF9F0A),
                                label: disk != null
                                    ? l10n.legendDetectedCacheWithPct(
                                        formatBytes(totalDetectedBytes),
                                        cacheOfTotalPct.toStringAsFixed(1),
                                        cacheOfUsedPct.toStringAsFixed(1),
                                      )
                                    : l10n.legendDetectedCache(
                                        formatBytes(totalDetectedBytes),
                                      ),
                                isDark: isDark,
                              ),
                              if (selectedBytes > 0)
                                _buildLegendDot(
                                  color: const Color(0xFF30D158),
                                  label: l10n.legendSelected(
                                    formatBytes(selectedBytes),
                                  ),
                                  isDark: isDark,
                                ),
                            ],
                          ),
                        ),
                        if (disk != null) ...[
                          const SizedBox(width: 12),
                          Text(
                            l10n.legendAvailable(
                              formatBytes(disk.availableBytes),
                            ),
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
}
