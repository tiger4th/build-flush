import 'package:material_ui/material_ui.dart';

import 'screens/dashboard_screen.dart';
import 'services/settings_service.dart';

void main() {
  runApp(const BuildFlushApp());
}

class BuildFlushApp extends StatelessWidget {
  const BuildFlushApp({
    super.key,
    this.autoScanOnInit = true,
    this.settingsService,
  });

  final bool autoScanOnInit;
  final SettingsService? settingsService;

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
      home: DashboardScreen(
        autoScanOnInit: autoScanOnInit,
        settingsService:
            settingsService ?? (autoScanOnInit ? SettingsService() : null),
      ),
    );
  }
}
