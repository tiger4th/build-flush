import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'screens/dashboard_screen.dart';
import 'services/cache_cleaner_service.dart';
import 'services/settings_service.dart';

void main() {
  runApp(const BuildFlushApp());
}

class BuildFlushApp extends StatefulWidget {
  const BuildFlushApp({
    super.key,
    this.autoScanOnInit = true,
    this.service,
    this.settingsService,
    this.locale,
    this.themeMode,
    this.selectRecommendedOnInitialScan = false,
    this.relocalizeItemsOnLocaleChange,
  });

  final bool autoScanOnInit;
  final CacheCleanerService? service;
  final SettingsService? settingsService;
  final Locale? locale;
  final ThemeMode? themeMode;
  final bool selectRecommendedOnInitialScan;
  final bool? relocalizeItemsOnLocaleChange;

  @override
  State<BuildFlushApp> createState() => _BuildFlushAppState();
}

class _BuildFlushAppState extends State<BuildFlushApp> {
  bool _hasLocaleOverride = false;
  Locale? _localeOverride;
  bool _hasThemeModeOverride = false;
  ThemeMode _themeModeOverride = ThemeMode.system;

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

  void _handleThemeModeCodeChanged(String? themeModeCode) {
    final nextThemeMode = switch (themeModeCode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    if (_hasThemeModeOverride && _themeModeOverride == nextThemeMode) {
      return;
    }
    setState(() {
      _hasThemeModeOverride = true;
      _themeModeOverride = nextThemeMode;
    });
  }

  @override
  Widget build(BuildContext context) {
    final effectiveLocale =
        _hasLocaleOverride ? _localeOverride : widget.locale;
    final effectiveThemeMode = _hasThemeModeOverride
        ? _themeModeOverride
        : (widget.themeMode ?? ThemeMode.system);

    return MaterialApp(
      title: 'BuildFlush',
      debugShowCheckedModeBanner: false,
      locale: effectiveLocale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      themeMode: effectiveThemeMode,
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
        service: widget.service,
        settingsService: widget.settingsService ??
            (widget.autoScanOnInit ? SettingsService() : null),
        onLocaleCodeChanged: _handleLocaleCodeChanged,
        onThemeModeCodeChanged: _handleThemeModeCodeChanged,
        selectRecommendedOnInitialScan: widget.selectRecommendedOnInitialScan,
        relocalizeItemsOnLocaleChange: widget.relocalizeItemsOnLocaleChange,
      ),
    );
  }
}
