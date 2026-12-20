import 'package:material_ui/material_ui.dart';

/// CLI コマンド文字列（`rm -rf ...` / `mv ...` / `xcrun simctl ...`）をシンタックスハイライト表示するウィジェット
class HighlightedCommandLine extends StatelessWidget {
  const HighlightedCommandLine({
    super.key,
    required this.line,
    required this.isDark,
  });

  final String line;
  final bool isDark;

  static const Set<String> _commandNames = {
    'rm',
    'mv',
    'xcrun',
    'pod',
    'brew',
    'dart',
  };

  static const Set<String> _subcommands = {
    'simctl',
    'previews',
    'runtime',
    'shutdown',
    'erase',
    'delete',
    'all',
    'unavailable',
    'cache',
    'clean',
    'cleanup',
    'pub',
  };

  @override
  Widget build(BuildContext context) {
    if (line.trim().isEmpty) {
      return const SizedBox(height: 4);
    }

    if (line.startsWith('#')) {
      return SelectableText(
        line,
        style: TextStyle(
          fontSize: 11.5,
          fontFamily: 'Menlo',
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.white54 : Colors.black54,
        ),
      );
    }

    final tokens = RegExp(r'"[^"]*"|\S+')
        .allMatches(line)
        .map((m) => m.group(0)!)
        .toList();

    if (tokens.isEmpty || !_commandNames.contains(tokens.first)) {
      return Text(
        line,
        style: TextStyle(
          fontSize: 12,
          fontFamily: 'Menlo',
          color: isDark ? Colors.white.withValues(alpha: 0.9) : Colors.black87,
        ),
      );
    }

    final cmdColor =
        isDark ? const Color(0xFF5AC8FA) : const Color(0xFF0066CC);
    final flagColor =
        isDark ? const Color(0xFFFF9F0A) : const Color(0xFFC96900);
    final subCmdColor =
        isDark ? const Color(0xFFBF5AF2) : const Color(0xFF7D3C98);
    final pathColor =
        isDark ? const Color(0xFF30D158) : const Color(0xFF1E824C);
    final promptColor = isDark ? Colors.white38 : Colors.black38;

    final spans = <TextSpan>[
      TextSpan(
        text: '\$ ',
        style: TextStyle(color: promptColor, fontWeight: FontWeight.w500),
      ),
    ];

    for (int i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      Color tokenColor;
      FontWeight weight = FontWeight.normal;

      if (i == 0 && _commandNames.contains(token)) {
        tokenColor = cmdColor;
        weight = FontWeight.w700;
      } else if (token.startsWith('-')) {
        tokenColor = flagColor;
        weight = FontWeight.w600;
      } else if (_subcommands.contains(token)) {
        tokenColor = subCmdColor;
        weight = FontWeight.w600;
      } else {
        tokenColor = pathColor;
      }

      spans.add(
        TextSpan(
          text: i < tokens.length - 1 ? '$token ' : token,
          style: TextStyle(color: tokenColor, fontWeight: weight),
        ),
      );
    }

    return SelectableText.rich(
      TextSpan(
        style: const TextStyle(
          fontSize: 12,
          fontFamily: 'Menlo',
          height: 1.35,
        ),
        children: spans,
      ),
    );
  }
}
