import 'package:material_ui/material_ui.dart';

import 'app_localizations.dart';
import 'app_localizations_ja.dart';

/// デフォルトのフォールバック用ローカライズインスタンス（日本語）
AppLocalizations defaultFallbackL10n() => AppLocalizationsJa();

/// `BuildContext` から [AppLocalizations] を取得（未設定時は日本語にフォールバック）
AppLocalizations resolveL10n(BuildContext context) {
  return AppLocalizations.of(context) ?? AppLocalizationsJa();
}
