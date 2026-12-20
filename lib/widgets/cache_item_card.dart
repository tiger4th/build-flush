import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';
import '../l10n/l10n_helper.dart';
import '../models/cache_item.dart';
import '../services/cache_category_catalog.dart';
import 'ecosystem_icon.dart';

/// キャッシュ項目 1 件分のカード（展開時の内訳一覧と個別選択にも対応）
class CacheItemCard extends StatelessWidget {
  const CacheItemCard({
    super.key,
    required this.item,
    required this.homePath,
    required this.isDark,
    required this.cardColor,
    required this.borderColor,
    required this.isAnyScanning,
    required this.isAnyCleaning,
    required this.runningTools,
    required this.isExpanded,
    required this.canOpenInFinder,
    required this.onToggleSelected,
    required this.onPickProjectsDirectory,
    required this.onOpenInFinder,
    required this.onOpenPathInFinder,
    required this.onToggleExpanded,
    required this.onTogglePathExcluded,
    required this.onCleanSingle,
  });

  final CacheItem item;
  final String homePath;
  final bool isDark;
  final Color cardColor;
  final Color borderColor;
  final bool isAnyScanning;
  final bool isAnyCleaning;
  final List<RunningDevTool> runningTools;
  final bool isExpanded;
  final bool canOpenInFinder;
  final ValueChanged<bool> onToggleSelected;
  final VoidCallback onPickProjectsDirectory;
  final VoidCallback onOpenInFinder;
  final ValueChanged<String> onOpenPathInFinder;
  final VoidCallback onToggleExpanded;
  final void Function(String path, bool include) onTogglePathExcluded;
  final VoidCallback onCleanSingle;

  @override
  Widget build(BuildContext context) {
    final l10n = resolveL10n(context);
    final isInteractive = item.canClean && !isAnyCleaning;
    final showExpanded = isExpanded && item.discoveredPaths.isNotEmpty;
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
                ? () => onToggleSelected(!item.isSelected)
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Checkbox(
                    value: item.isSelected,
                    activeColor: const Color(0xFF0A84FF),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                    onChanged: isInteractive
                        ? (val) => onToggleSelected(val ?? false)
                        : null,
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 48,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: item.accentColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: EcosystemIcon(
                            ecosystem: item.ecosystem,
                            color: item.accentColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.ecosystem.shortLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1,
                            color: isDark ? Colors.white54 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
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
                            _buildImpactBadge(item.impactLevel, l10n),
                            for (final tool in runningTools)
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
                                  l10n.runningToolBadge(
                                    tool.localizedLabel(l10n),
                                  ),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFFF9F0A),
                                  ),
                                ),
                              ),
                            if (isProjectScopedCategory(item.type))
                              OutlinedButton.icon(
                                onPressed: (isAnyScanning || isAnyCleaning)
                                    ? null
                                    : onPickProjectsDirectory,
                                icon: const Icon(
                                  CupertinoIcons.folder_open,
                                  size: 13,
                                ),
                                label: Text(
                                  l10n.manageFoldersButton,
                                  style: const TextStyle(fontSize: 11.5),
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
                              child: isProjectScopedCategory(item.type) &&
                                      item.targetPaths.length > 1
                                  ? Tooltip(
                                      message: item.targetPaths
                                          .map(
                                            (path) => shortenHomePath(
                                              path,
                                              homePath: homePath,
                                            ),
                                          )
                                          .join('\n'),
                                      child: Text(
                                        item.commandOrPathHint,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontFamily: 'Menlo',
                                          color: isDark
                                              ? Colors.white38
                                              : Colors.black45,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    )
                                  : Text(
                                      item.commandOrPathHint,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontFamily: 'Menlo',
                                        color: isDark
                                            ? Colors.white38
                                            : Colors.black45,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                            ),
                            if (canOpenInFinder) ...[
                              const SizedBox(width: 6),
                              Tooltip(
                                message: l10n.openInFinderTooltip,
                                child: InkWell(
                                  onTap: onOpenInFinder,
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
                                onTap: onToggleExpanded,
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
                                        l10n.breakdownLabel(
                                          item.activeDiscoveredPaths.length,
                                          item.discoveredPaths.length,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF0A84FF),
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        showExpanded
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
                          _buildStatusMessageRow(
                            item.statusMessage!,
                            item.statusTone,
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
                              item.isCleaning
                                  ? l10n.deletingLabel
                                  : l10n.calculatingLabel,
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
                  OutlinedButton.icon(
                    onPressed: isInteractive ? onCleanSingle : null,
                    icon: const Icon(CupertinoIcons.trash, size: 14),
                    label: Text(
                      l10n.deleteButton,
                      style: const TextStyle(fontSize: 12.5),
                    ),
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
          if (showExpanded) ...[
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
                            onChanged: isAnyCleaning
                                ? null
                                : (checked) => onTogglePathExcluded(
                                      path,
                                      checked == true,
                                    ),
                          ),
                          Expanded(
                            child: Text(
                              item.discoveredPathLabels[path] ??
                                  shortenHomePath(path, homePath: homePath),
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
                              message: l10n.openInFinderTooltip,
                              child: InkWell(
                                onTap: () => onOpenPathInFinder(path),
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

  Widget _buildStatusMessageRow(String message, CacheStatusTone tone) {
    final Color color;
    final IconData? icon;
    switch (tone) {
      case CacheStatusTone.neutral:
        color = isDark ? Colors.white60 : Colors.black54;
        icon = null;
      case CacheStatusTone.info:
        color = const Color(0xFF0A84FF);
        icon = CupertinoIcons.info_circle_fill;
      case CacheStatusTone.success:
        color = const Color(0xFF30D158);
        icon = CupertinoIcons.checkmark_circle_fill;
      case CacheStatusTone.warning:
        color = const Color(0xFFFF9F0A);
        icon = CupertinoIcons.exclamationmark_triangle_fill;
    }

    if (icon == null) {
      return Text(
        message,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      );
    }

    return Row(
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImpactBadge(CleanupImpactLevel level, AppLocalizations l10n) {
    return Tooltip(
      message: level.localizedTooltip(l10n),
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
          level.localizedLabel(l10n),
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: level.color,
          ),
        ),
      ),
    );
  }
}
