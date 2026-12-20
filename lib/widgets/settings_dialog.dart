import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../l10n/l10n_helper.dart';
import '../models/app_settings.dart';
import '../services/cache_category_catalog.dart';

/// アプリ設定ダイアログ（ゴミ箱移動モード・最新バージョン保護件数・プロジェクト親フォルダ・表示言語）
class SettingsDialog extends StatefulWidget {
  const SettingsDialog({
    super.key,
    required this.initialSettings,
    required this.defaultProjectsRoot,
    required this.homePath,
  });

  final AppSettings initialSettings;
  final String defaultProjectsRoot;
  final String homePath;

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late bool _moveToTrash = widget.initialSettings.moveToTrash;
  late int _keepLatestCount = widget.initialSettings.keepLatestCount;
  late String? _projectsRootPath = widget.initialSettings.projectsRootPath;
  late String? _localeCode = widget.initialSettings.localeCode;

  @override
  Widget build(BuildContext context) {
    final l10n = resolveL10n(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dialogBg = isDark ? const Color(0xFF25272F) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.1);
    final currentRootDisplay = shortenHomePath(
      _projectsRootPath ?? widget.defaultProjectsRoot,
      homePath: widget.homePath,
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
          child: SingleChildScrollView(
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
                        color: const Color(0xFF0A84FF).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        CupertinoIcons.slider_horizontal_3,
                        color: Color(0xFF0A84FF),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      l10n.settingsTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    l10n.settingsMoveToTrashTitle,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    l10n.settingsMoveToTrashSubtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                  value: _moveToTrash,
                  onChanged: (val) => setState(() => _moveToTrash = val),
                ),
                const Divider(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.settingsKeepLatestTitle,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.settingsKeepLatestSubtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    DropdownButton<int>(
                      value: _keepLatestCount,
                      items: [
                        for (int n = 1; n <= 5; n++)
                          DropdownMenuItem(
                            value: n,
                            child: Text(l10n.settingsKeepLatestItem(n)),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _keepLatestCount = val);
                        }
                      },
                    ),
                  ],
                ),
                const Divider(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.settingsLanguageTitle,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.settingsLanguageSubtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    DropdownButton<String>(
                      value: _localeCode ?? 'system',
                      items: [
                        DropdownMenuItem(
                          value: 'system',
                          child: Text(l10n.settingsLanguageSystem),
                        ),
                        DropdownMenuItem(
                          value: 'en',
                          child: Text(l10n.settingsLanguageEnglish),
                        ),
                        DropdownMenuItem(
                          value: 'ja',
                          child: Text(l10n.settingsLanguageJapanese),
                        ),
                      ],
                      onChanged: (val) {
                        if (val == null) return;
                        setState(() {
                          _localeCode = val == 'system' ? null : val;
                        });
                      },
                    ),
                  ],
                ),
                const Divider(height: 24),
                Text(
                  l10n.settingsProjectsRootTitle,
                  style: const TextStyle(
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
                          dialogTitle: l10n.pickProjectsFolderTitle,
                          initialDirectory:
                              _projectsRootPath ?? widget.defaultProjectsRoot,
                        );
                        if (uri == null || !mounted) return;
                        setState(() {
                          _projectsRootPath = p.normalize(uri.toFilePath());
                        });
                      },
                      icon: const Icon(
                        CupertinoIcons.folder_open,
                        size: 14,
                      ),
                      label: Text(
                        l10n.changeButton,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.cancelButton),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: () {
                        Navigator.of(context).pop(
                          widget.initialSettings.copyWith(
                            moveToTrash: _moveToTrash,
                            keepLatestCount: _keepLatestCount,
                            projectsRootPath: _projectsRootPath,
                            clearProjectsRootPath: _projectsRootPath == null,
                            localeCode: _localeCode,
                            clearLocaleCode: _localeCode == null,
                          ),
                        );
                      },
                      child: Text(l10n.saveButton),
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
}
