import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n_helper.dart';
import '../models/cache_item.dart';

/// ダッシュボード下部フッター（選択中サマリー・一括実行・進捗表示・中断ボタン）
class DashboardFooter extends StatelessWidget {
  const DashboardFooter({
    super.key,
    required this.isDark,
    required this.cardColor,
    required this.borderColor,
    required this.selectedCount,
    required this.selectedBytes,
    required this.isAnyScanning,
    required this.isAnyCleaning,
    required this.isBatchWorking,
    required this.batchProcessedCount,
    required this.batchTotalCount,
    required this.cancelRequested,
    required this.onCancel,
    required this.onExecuteBatch,
  });

  final bool isDark;
  final Color cardColor;
  final Color borderColor;
  final int selectedCount;
  final int selectedBytes;
  final bool isAnyScanning;
  final bool isAnyCleaning;
  final bool isBatchWorking;
  final int batchProcessedCount;
  final int batchTotalCount;
  final bool cancelRequested;
  final VoidCallback onCancel;
  final VoidCallback onExecuteBatch;

  @override
  Widget build(BuildContext context) {
    final l10n = resolveL10n(context);
    final canExecuteBatch =
        selectedCount > 0 && !isAnyScanning && !isAnyCleaning;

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
                          l10n.footerSelectedPrefix(selectedCount),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                        Text(
                          l10n.footerReclaimable(formatBytes(selectedBytes)),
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
              if (isBatchWorking) ...[
                OutlinedButton(
                  onPressed: cancelRequested ? null : onCancel,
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
                    cancelRequested ? l10n.stoppingButton : l10n.stopButton,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              FilledButton(
                onPressed: canExecuteBatch ? onExecuteBatch : null,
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
                    if (isBatchWorking) ...[
                      const CupertinoActivityIndicator(
                        color: Colors.white,
                        radius: 8,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        l10n.batchProgress(
                          batchProcessedCount,
                          batchTotalCount,
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ] else ...[
                      Text(
                        l10n.batchCleanButton,
                        style: const TextStyle(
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
