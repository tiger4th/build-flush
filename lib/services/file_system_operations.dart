import 'dart:io';

import 'package:path/path.dart' as p;

/// Isolate 用: ディレクトリサイズを再帰計算
int calculateSizeInIsolate(String dirPath) {
  final dir = Directory(dirPath);
  if (!dir.existsSync()) return 0;
  int total = 0;
  try {
    for (final entity in dir.listSync(recursive: true, followLinks: false)) {
      if (entity is File) {
        try {
          total += entity.lengthSync();
        } catch (_) {}
      }
    }
  } catch (_) {}
  return total;
}

/// ファイル・ディレクトリ・シンボリックリンクを別先へ再帰コピーする
void _copyEntitySync(String srcPath, String destPath) {
  final entityType = FileSystemEntity.typeSync(srcPath, followLinks: false);
  switch (entityType) {
    case FileSystemEntityType.file:
      File(srcPath).copySync(destPath);
    case FileSystemEntityType.link:
      Link(destPath).createSync(Link(srcPath).targetSync());
    case FileSystemEntityType.directory:
      Directory(destPath).createSync(recursive: true);
      for (final child in Directory(srcPath).listSync(followLinks: false)) {
        _copyEntitySync(child.path, p.join(destPath, p.basename(child.path)));
      }
    default:
      break;
  }
}

/// 別ボリューム間の移動用: コピー完了後に元エントリを削除する
void copyAndDeleteEntitySync(FileSystemEntity entity, String destPath) {
  final srcPath = entity.path;
  final entityType = FileSystemEntity.typeSync(srcPath, followLinks: false);
  if (entityType == FileSystemEntityType.notFound) {
    return;
  }

  try {
    _copyEntitySync(srcPath, destPath);
  } catch (_) {
    try {
      final destType = FileSystemEntity.typeSync(destPath, followLinks: false);
      if (destType == FileSystemEntityType.directory) {
        Directory(destPath).deleteSync(recursive: true);
      } else if (destType == FileSystemEntityType.file) {
        File(destPath).deleteSync();
      } else if (destType == FileSystemEntityType.link) {
        Link(destPath).deleteSync();
      }
    } catch (_) {}
    rethrow;
  }

  if (entityType == FileSystemEntityType.directory) {
    Directory(srcPath).deleteSync(recursive: true);
  } else if (entityType == FileSystemEntityType.file) {
    File(srcPath).deleteSync();
  } else if (entityType == FileSystemEntityType.link) {
    Link(srcPath).deleteSync();
  }
}

/// ファイル・ディレクトリをゴミ箱フォルダへ移動する（同名衝突時はタイムスタンプ・連番を付与）
void moveEntityToTrashSync(FileSystemEntity entity, String trashDirPath) {
  final trashDir = Directory(trashDirPath);
  if (!trashDir.existsSync()) {
    trashDir.createSync(recursive: true);
  }

  final baseName = p.basename(entity.path);
  var destPath = p.join(trashDirPath, baseName);
  if (FileSystemEntity.typeSync(destPath, followLinks: false) !=
      FileSystemEntityType.notFound) {
    final now = DateTime.now();
    final stamp = '${now.year}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}'
        '${now.second.toString().padLeft(2, '0')}';
    final ext = p.extension(baseName);
    final stem = ext.isNotEmpty
        ? baseName.substring(0, baseName.length - ext.length)
        : baseName;
    int counter = 1;
    do {
      destPath = p.join(trashDirPath, '${stem}_${stamp}_$counter$ext');
      counter++;
    } while (FileSystemEntity.typeSync(destPath, followLinks: false) !=
        FileSystemEntityType.notFound);
  }

  try {
    entity.renameSync(destPath);
  } on FileSystemException catch (e) {
    // EXDEV (18): 別ボリューム間では rename が失敗するためコピー＋削除へフォールバック
    if (e.osError?.errorCode == 18) {
      copyAndDeleteEntitySync(entity, destPath);
    } else {
      rethrow;
    }
  }
}

/// Isolate 用: 複数パスを安全に削除またはゴミ箱移動（1 件失敗しても後続を続行）
({int deletedCount, List<String> failedItems}) deletePathsInIsolate(
  List<String> paths, {
  bool moveToTrash = false,
  String? trashPath,
}) {
  int deletedCount = 0;
  final failedItems = <String>[];

  for (final targetPath in paths) {
    final entityType = FileSystemEntity.typeSync(
      targetPath,
      followLinks: false,
    );
    if (entityType == FileSystemEntityType.notFound) {
      continue;
    }
    try {
      if (moveToTrash && trashPath != null) {
        final FileSystemEntity entity;
        if (entityType == FileSystemEntityType.directory) {
          entity = Directory(targetPath);
        } else if (entityType == FileSystemEntityType.file) {
          entity = File(targetPath);
        } else if (entityType == FileSystemEntityType.link) {
          entity = Link(targetPath);
        } else {
          continue;
        }
        moveEntityToTrashSync(entity, trashPath);
      } else {
        if (entityType == FileSystemEntityType.directory) {
          Directory(targetPath).deleteSync(recursive: true);
        } else if (entityType == FileSystemEntityType.file) {
          File(targetPath).deleteSync();
        } else if (entityType == FileSystemEntityType.link) {
          Link(targetPath).deleteSync();
        } else {
          continue;
        }
      }
      deletedCount++;
    } on FileSystemException catch (e) {
      final reason = e.osError?.message ?? e.message;
      failedItems.add('${p.basename(targetPath)} ($reason)');
    } catch (e) {
      failedItems.add('${p.basename(targetPath)} ($e)');
    }
  }

  return (deletedCount: deletedCount, failedItems: failedItems);
}

/// Isolate 用: ディレクトリ自体は残し、中身を削除またはゴミ箱移動
({int deletedCount, int skippedCount}) deleteDirectoryContentsInIsolate(
  String dirPath, {
  bool moveToTrash = false,
  String? trashPath,
}) {
  final dir = Directory(dirPath);
  if (!dir.existsSync()) {
    return (deletedCount: 0, skippedCount: 0);
  }
  int deletedCount = 0;
  int skippedCount = 0;
  for (final entity in dir.listSync(followLinks: false)) {
    try {
      if (moveToTrash && trashPath != null) {
        moveEntityToTrashSync(entity, trashPath);
      } else {
        entity.deleteSync(recursive: true);
      }
      deletedCount++;
    } catch (_) {
      skippedCount++;
    }
  }
  return (deletedCount: deletedCount, skippedCount: skippedCount);
}

/// Isolate 用: 指定ルート配下の Flutter プロジェクト（`pubspec.yaml` + `.dart_tool`/`.metadata`/`pubspec.lock`）ルート一覧を検索
List<String> findFlutterProjectRootsInIsolate(String rootPath) {
  final rootDir = Directory(rootPath);
  if (!rootDir.existsSync()) return const [];

  // 現在実行中のこのアプリ自身のバイナリが含まれるプロジェクトは誤削除防止のため除外
  final runningExecutable = Platform.resolvedExecutable;

  final foundRoots = <String>[];
  const ignoredDirNames = {
    '.git',
    '.dart_tool',
    '.gradle',
    '.idea',
    '.vscode',
    'build',
    'node_modules',
    'Pods',
    'Library',
    'Applications',
    '.Trash',
    'fvm',
  };

  void walk(Directory current, int depth) {
    if (depth > 6) return;

    List<FileSystemEntity> children;
    try {
      children = current.listSync(followLinks: false);
    } catch (_) {
      return;
    }

    bool hasPubspec = false;
    bool hasFlutterOrDartMarker = false;
    bool hasBinDir = false;
    final subDirs = <Directory>[];

    for (final child in children) {
      final base = p.basename(child.path);
      if (child is File) {
        if (base == 'pubspec.yaml') {
          hasPubspec = true;
        } else if (base == '.metadata' || base == 'pubspec.lock') {
          hasFlutterOrDartMarker = true;
        }
      } else if (child is Directory) {
        if (base == '.dart_tool') {
          hasFlutterOrDartMarker = true;
        } else {
          if (base == 'bin') {
            hasBinDir = true;
          }
          if (!base.startsWith('.') && !ignoredDirNames.contains(base)) {
            subDirs.add(child);
          }
        }
      }
    }

    // Flutter SDK 本体（bin/flutter を持つディレクトリ）配下の examples/packages 誤検出を防止
    if (hasBinDir && File(p.join(current.path, 'bin', 'flutter')).existsSync()) {
      return;
    }

    if (hasPubspec && hasFlutterOrDartMarker) {
      final isRunningProject = runningExecutable.startsWith(
        '${current.path}${Platform.pathSeparator}',
      );
      if (!isRunningProject) {
        foundRoots.add(current.path);
      }
    }

    for (final sub in subDirs) {
      walk(sub, depth + 1);
    }
  }

  walk(rootDir, 0);
  return foundRoots;
}
