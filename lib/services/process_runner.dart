import 'dart:io';

/// 外部プロセス実行を抽象化する関数型（テスト時のモック注入用）
typedef ProcessRunner = Future<ProcessResult> Function(
  String executable,
  List<String> arguments, {
  Map<String, String>? environment,
});

/// 本番用のデフォルトプロセス実行関数
Future<ProcessResult> defaultProcessRunner(
  String executable,
  List<String> arguments, {
  Map<String, String>? environment,
}) {
  return Process.run(
    executable,
    arguments,
    environment: environment,
  );
}
