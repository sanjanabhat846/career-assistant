import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

/// Manages the active [Locale] across the application.
class LocaleProvider extends ChangeNotifier {
  Locale _locale;

  LocaleProvider({Locale initialLocale = const Locale('en')})
      : _locale = initialLocale;

  Locale get locale => _locale;

  void setLocale(Locale nextLocale) {
    if (!AppLocalizations.supportedLocales
        .any((l) => l.languageCode == nextLocale.languageCode)) {
      return;
    }
    if (_locale.languageCode == nextLocale.languageCode) return;
    _locale = Locale(nextLocale.languageCode);
    notifyListeners();
  }
}
