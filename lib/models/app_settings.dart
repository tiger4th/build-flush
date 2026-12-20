import 'package:path/path.dart' as p;

/// アプリ設定モデル（設定ファイルに永続化される）
class AppSettings {
  const AppSettings({
    this.projectsRootPaths,
    this.keepLatestCount = 1,
    this.moveToTrash = false,
    this.localeCode,
    this.themeModeCode,
  });

  /// Flutter プロジェクト親フォルダ一覧（`null` = 自動検出モード、`[]` = 明示的に未設定）
  final List<String>? projectsRootPaths;
  final int keepLatestCount;
  final bool moveToTrash;

  /// 表示言語コード（`null` = システム言語、`'ja'` = 日本語、`'en'` = English）
  final String? localeCode;

  /// 外観テーマコード（`null` = システム設定、`'light'` = ライト、`'dark'` = ダーク）
  final String? themeModeCode;

  static const Set<String> supportedLocaleCodes = {'ja', 'en'};
  static const Set<String> supportedThemeModeCodes = {'light', 'dark'};

  static int clampKeepLatestCount(int value) => value.clamp(1, 5);

  static String? normalizeLocaleCode(String? value) {
    if (value == null || !supportedLocaleCodes.contains(value)) {
      return null;
    }
    return value;
  }

  static String? normalizeThemeModeCode(String? value) {
    if (value == null || !supportedThemeModeCodes.contains(value)) {
      return null;
    }
    return value;
  }

  /// 親フォルダ一覧を正規化・重複除去する（`null` はそのまま `null` を返す）
  static List<String>? normalizeProjectsRootPaths(Iterable<String>? paths) {
    if (paths == null) return null;
    final seen = <String>{};
    final result = <String>[];
    for (final raw in paths) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final normalized = p.normalize(trimmed);
      if (seen.add(normalized)) {
        result.add(normalized);
      }
    }
    return List.unmodifiable(result);
  }

  AppSettings copyWith({
    List<String>? projectsRootPaths,
    bool clearProjectsRootPaths = false,
    int? keepLatestCount,
    bool? moveToTrash,
    String? localeCode,
    bool clearLocaleCode = false,
    String? themeModeCode,
    bool clearThemeModeCode = false,
  }) {
    return AppSettings(
      projectsRootPaths: clearProjectsRootPaths
          ? null
          : normalizeProjectsRootPaths(
              projectsRootPaths ?? this.projectsRootPaths,
            ),
      keepLatestCount: clampKeepLatestCount(
        keepLatestCount ?? this.keepLatestCount,
      ),
      moveToTrash: moveToTrash ?? this.moveToTrash,
      localeCode: clearLocaleCode
          ? null
          : normalizeLocaleCode(localeCode ?? this.localeCode),
      themeModeCode: clearThemeModeCode
          ? null
          : normalizeThemeModeCode(themeModeCode ?? this.themeModeCode),
    );
  }

  Map<String, dynamic> toJson() {
    final normalizedRoots = normalizeProjectsRootPaths(projectsRootPaths);
    final normalizedLocale = normalizeLocaleCode(localeCode);
    final normalizedThemeMode = normalizeThemeModeCode(themeModeCode);
    return {
      'projectsRootPaths': ?normalizedRoots,
      'keepLatestCount': clampKeepLatestCount(keepLatestCount),
      'moveToTrash': moveToTrash,
      'localeCode': ?normalizedLocale,
      'themeModeCode': ?normalizedThemeMode,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawRoots = json['projectsRootPaths'];
    final rawLegacyRoot = json['projectsRootPath'];
    final List<String>? parsedRoots;
    if (rawRoots is List) {
      parsedRoots = normalizeProjectsRootPaths(rawRoots.whereType<String>());
    } else if (rawLegacyRoot is String && rawLegacyRoot.trim().isNotEmpty) {
      parsedRoots = normalizeProjectsRootPaths([rawLegacyRoot]);
    } else {
      parsedRoots = null;
    }

    final rawKeep = json['keepLatestCount'];
    final rawTrash = json['moveToTrash'];
    final rawLocale = json['localeCode'];
    final rawThemeMode = json['themeModeCode'];
    return AppSettings(
      projectsRootPaths: parsedRoots,
      keepLatestCount: rawKeep is int ? clampKeepLatestCount(rawKeep) : 1,
      moveToTrash: rawTrash is bool ? rawTrash : false,
      localeCode:
          rawLocale is String ? normalizeLocaleCode(rawLocale) : null,
      themeModeCode: rawThemeMode is String
          ? normalizeThemeModeCode(rawThemeMode)
          : null,
    );
  }
}
