/// アプリ設定モデル（設定ファイルに永続化される）
class AppSettings {
  const AppSettings({
    this.projectsRootPath,
    this.keepLatestCount = 1,
    this.moveToTrash = false,
  });

  final String? projectsRootPath;
  final int keepLatestCount;
  final bool moveToTrash;

  static int clampKeepLatestCount(int value) => value.clamp(1, 5);

  AppSettings copyWith({
    String? projectsRootPath,
    bool clearProjectsRootPath = false,
    int? keepLatestCount,
    bool? moveToTrash,
  }) {
    return AppSettings(
      projectsRootPath: clearProjectsRootPath
          ? null
          : (projectsRootPath ?? this.projectsRootPath),
      keepLatestCount: clampKeepLatestCount(
        keepLatestCount ?? this.keepLatestCount,
      ),
      moveToTrash: moveToTrash ?? this.moveToTrash,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (projectsRootPath != null && projectsRootPath!.isNotEmpty)
        'projectsRootPath': projectsRootPath,
      'keepLatestCount': clampKeepLatestCount(keepLatestCount),
      'moveToTrash': moveToTrash,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawRoot = json['projectsRootPath'];
    final rawKeep = json['keepLatestCount'];
    final rawTrash = json['moveToTrash'];
    return AppSettings(
      projectsRootPath:
          rawRoot is String && rawRoot.isNotEmpty ? rawRoot : null,
      keepLatestCount: rawKeep is int ? clampKeepLatestCount(rawKeep) : 1,
      moveToTrash: rawTrash is bool ? rawTrash : false,
    );
  }
}
