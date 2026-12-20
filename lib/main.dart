import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'screens/dashboard_screen.dart';
import 'services/settings_service.dart';

void main() {
  runApp(const BuildFlushApp());
}

class BuildFlushApp extends StatefulWidget {
  const BuildFlushApp({
    super.key,
    this.autoScanOnInit = true,
    this.settingsService,
    this.locale,
  });

  final bool autoScanOnInit;
  final SettingsService? settingsService;
  final Locale? locale;

  @override
  State<BuildFlushApp> createState() => _BuildFlushAppState();
}

class _BuildFlushAppState extends State<BuildFlushApp> {
  bool _hasLocaleOverride = false;
  Locale? _localeOverride;

  void _handleLocaleCodeChanged(String? localeCode) {
    final nextLocale =
        (localeCode == null || localeCode.isEmpty) ? null : Locale(localeCode);
    if (_hasLocaleOverride && _localeOverride == nextLocale) {
      return;
    }
    setState(() {
      _hasLocaleOverride = true;
      _localeOverride = nextLocale;
    });
  }

  @override
  Widget build(BuildContext context) {
    final effectiveLocale =
        _hasLocaleOverride ? _localeOverride : widget.locale;

    return MaterialApp(
      title: 'BuildFlush',
      debugShowCheckedModeBanner: false,
      locale: effectiveLocale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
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
        autoScanOnInit: widget.autoScanOnInit,
        settingsService: widget.settingsService ??
            (widget.autoScanOnInit ? SettingsService() : null),
        onLocaleCodeChanged: _handleLocaleCodeChanged,
      ),
    );
  }
}
