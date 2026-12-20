/// アプリ設定モデル（設定ファイルに永続化される）
class AppSettings {
  const AppSettings({
    this.projectsRootPath,
    this.keepLatestCount = 1,
    this.moveToTrash = false,
    this.localeCode,
  });

  final String? projectsRootPath;
  final int keepLatestCount;
  final bool moveToTrash;

  /// 表示言語コード（`null` = システム言語、`'ja'` = 日本語、`'en'` = English）
  final String? localeCode;

  static const Set<String> supportedLocaleCodes = {'ja', 'en'};

  static int clampKeepLatestCount(int value) => value.clamp(1, 5);

  static String? normalizeLocaleCode(String? value) {
    if (value == null || !supportedLocaleCodes.contains(value)) {
      return null;
    }
    return value;
  }

  AppSettings copyWith({
    String? projectsRootPath,
    bool clearProjectsRootPath = false,
    int? keepLatestCount,
    bool? moveToTrash,
    String? localeCode,
    bool clearLocaleCode = false,
  }) {
    return AppSettings(
      projectsRootPath: clearProjectsRootPath
          ? null
          : (projectsRootPath ?? this.projectsRootPath),
      keepLatestCount: clampKeepLatestCount(
        keepLatestCount ?? this.keepLatestCount,
      ),
      moveToTrash: moveToTrash ?? this.moveToTrash,
      localeCode: clearLocaleCode
          ? null
          : normalizeLocaleCode(localeCode ?? this.localeCode),
    );
  }

  Map<String, dynamic> toJson() {
    final normalizedLocale = normalizeLocaleCode(localeCode);
    return {
      if (projectsRootPath != null && projectsRootPath!.isNotEmpty)
        'projectsRootPath': projectsRootPath,
      'keepLatestCount': clampKeepLatestCount(keepLatestCount),
      'moveToTrash': moveToTrash,
      'localeCode': ?normalizedLocale,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawRoot = json['projectsRootPath'];
    final rawKeep = json['keepLatestCount'];
    final rawTrash = json['moveToTrash'];
    final rawLocale = json['localeCode'];
    return AppSettings(
      projectsRootPath:
          rawRoot is String && rawRoot.isNotEmpty ? rawRoot : null,
      keepLatestCount: rawKeep is int ? clampKeepLatestCount(rawKeep) : 1,
      moveToTrash: rawTrash is bool ? rawTrash : false,
      localeCode:
          rawLocale is String ? normalizeLocaleCode(rawLocale) : null,
    );
  }
}
