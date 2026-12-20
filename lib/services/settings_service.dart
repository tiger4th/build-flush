import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/app_settings.dart';

/// アプリ設定のローカル JSON 永続化サービス
class SettingsService {
  SettingsService({
    String? filePath,
    String? homePath,
  }) : _filePath = filePath ??
            p.join(
              homePath ?? Platform.environment['HOME'] ?? '',
              'Library/Application Support/build_flush/settings.json',
            );

  final String _filePath;

  String get filePath => _filePath;

  Future<AppSettings> load() async {
    try {
      final file = File(_filePath);
      if (!await file.exists()) {
        return const AppSettings();
      }
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const AppSettings();
      }
      return AppSettings.fromJson(decoded);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> save(AppSettings settings) async {
    final file = File(_filePath);
    await file.parent.create(recursive: true);
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString('${encoder.convert(settings.toJson())}\n');
  }
}
