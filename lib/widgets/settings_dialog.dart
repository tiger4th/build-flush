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
    required this.defaultProjectsRoots,
    required this.homePath,
    this.onPickDirectory,
  });

  final AppSettings initialSettings;
  final List<String> defaultProjectsRoots;
  final String homePath;
  final Future<String?> Function()? onPickDirectory;

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late bool _moveToTrash = widget.initialSettings.moveToTrash;
  late int _keepLatestCount = widget.initialSettings.keepLatestCount;
  late bool _isAutoDetected = widget.initialSettings.projectsRootPaths == null;
  late List<String> _projectsRootPaths = List<String>.of(
    widget.initialSettings.projectsRootPaths ?? widget.defaultProjectsRoots,
  );
  late String? _localeCode = widget.initialSettings.localeCode;
  late String? _themeModeCode = widget.initialSettings.themeModeCode;

  Future<void> _addProjectsRoot(String title) async {
    String? pickedPath;
    if (widget.onPickDirectory != null) {
      pickedPath = await widget.onPickDirectory!();
    } else {
      final uri = await FilePicker.pickDirectory(
        dialogTitle: title,
        initialDirectory: _projectsRootPaths.isNotEmpty
            ? _projectsRootPaths.first
            : widget.homePath,
      );
      pickedPath = uri?.toFilePath();
    }
    if (pickedPath == null || pickedPath.trim().isEmpty || !mounted) return;
    final normalized = p.normalize(pickedPath.trim());
    setState(() {
      _isAutoDetected = false;
      if (!_projectsRootPaths.contains(normalized)) {
        _projectsRootPaths.add(normalized);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = resolveL10n(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dialogBg = isDark ? const Color(0xFF25272F) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.1);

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
                            l10n.settingsThemeTitle,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.settingsThemeSubtitle,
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
                      key: const Key('settings_theme_dropdown'),
                      value: _themeModeCode ?? 'system',
                      items: [
                        DropdownMenuItem(
                          value: 'system',
                          child: Text(l10n.settingsThemeSystem),
                        ),
                        DropdownMenuItem(
                          value: 'light',
                          child: Text(l10n.settingsThemeLight),
                        ),
                        DropdownMenuItem(
                          value: 'dark',
                          child: Text(l10n.settingsThemeDark),
                        ),
                      ],
                      onChanged: (val) {
                        if (val == null) return;
                        setState(() {
                          _themeModeCode = val == 'system' ? null : val;
                        });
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
                      key: const Key('settings_language_dropdown'),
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
                const SizedBox(height: 2),
                Text(
                  l10n.settingsProjectsRootSubtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () =>
                          _addProjectsRoot(l10n.pickProjectsFolderTitle),
                      icon: const Icon(
                        CupertinoIcons.folder_badge_plus,
                        size: 14,
                      ),
                      label: Text(
                        l10n.settingsAddFolderButton,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _isAutoDetected = true;
                          _projectsRootPaths = List<String>.of(
                            widget.defaultProjectsRoots,
                          );
                        });
                      },
                      icon: const Icon(
                        CupertinoIcons.sparkles,
                        size: 14,
                      ),
                      label: Text(
                        l10n.settingsAutoDetectFoldersButton,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_projectsRootPaths.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : Colors.black.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor),
                    ),
                    child: Text(
                      l10n.settingsProjectsRootEmpty,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  )
                else
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : Colors.black.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int i = 0; i < _projectsRootPaths.length; i++) ...[
                          if (i > 0) Divider(height: 1, color: borderColor),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                            child: Row(
                              children: [
                                Icon(
                                  CupertinoIcons.folder,
                                  size: 13,
                                  color:
                                      isDark ? Colors.white54 : Colors.black54,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    shortenHomePath(
                                      _projectsRootPaths[i],
                                      homePath: widget.homePath,
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontFamily: 'Menlo',
                                      color: isDark
                                          ? Colors.white70
                                          : Colors.black87,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                IconButton(
                                  tooltip: l10n.settingsRemoveFolderTooltip,
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    CupertinoIcons.xmark_circle_fill,
                                    size: 16,
                                    color: isDark
                                        ? Colors.white38
                                        : Colors.black38,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _isAutoDetected = false;
                                      _projectsRootPaths.removeAt(i);
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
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
                            projectsRootPaths:
                                _isAutoDetected ? null : _projectsRootPaths,
                            clearProjectsRootPaths: _isAutoDetected,
                            localeCode: _localeCode,
                            clearLocaleCode: _localeCode == null,
                            themeModeCode: _themeModeCode,
                            clearThemeModeCode: _themeModeCode == null,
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
