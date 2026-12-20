import 'package:material_ui/material_ui.dart';

import 'screens/dashboard_screen.dart';

void main() {
  runApp(const BuildFlushApp());
}

class BuildFlushApp extends StatelessWidget {
  const BuildFlushApp({
    super.key,
    this.autoScanOnInit = true,
  });

  final bool autoScanOnInit;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BuildFlush',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0A84FF),
          brightness: Brightness.light,
        ),
        fontFamily: '.AppleSystemUIFont',
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0A84FF),
          brightness: Brightness.dark,
        ),
        fontFamily: '.AppleSystemUIFont',
      ),
      home: DashboardScreen(autoScanOnInit: autoScanOnInit),
    );
  }
}
