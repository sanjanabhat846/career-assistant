import 'package:flutter/material.dart';

/// Manages the application's [ThemeMode], accessible text scaling, and
/// reduced-motion preference.
class ThemeProvider extends ChangeNotifier {
  ThemeMode _themeMode;
  double _textScaleFactor;
  bool _reduceMotion;

  ThemeProvider({
    ThemeMode initialMode = ThemeMode.light,
    double initialTextScale = 1.0,
    bool reduceMotion = false,
  })  : _themeMode = initialMode,
        _textScaleFactor = initialTextScale.clamp(0.85, 1.5),
        _reduceMotion = reduceMotion;

  /// Current active theme mode.
  ThemeMode get themeMode => _themeMode;

  /// Whether dark mode is explicitly enabled.
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  /// User-selected accessibility text scale multiplier (0.85 .. 1.5).
  double get textScaleFactor => _textScaleFactor;

  /// Whether transitions and animations should be minimized.
  bool get reduceMotion => _reduceMotion;

  /// Standard fast transition duration honoring [reduceMotion].
  Duration get transitionDuration =>
      _reduceMotion ? Duration.zero : const Duration(milliseconds: 180);

  /// Updates the active [ThemeMode] and notifies listeners if changed.
  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
  }

  /// Toggles between light and dark themes.
  void toggleTheme([bool? isDark]) {
    final nextMode = (isDark ?? !isDarkMode) ? ThemeMode.dark : ThemeMode.light;
    setThemeMode(nextMode);
  }

  /// Updates text scaling multiplier for accessibility.
  void setTextScaleFactor(double scale) {
    final clamped = scale.clamp(0.85, 1.5);
    if ((_textScaleFactor - clamped).abs() < 0.001) return;
    _textScaleFactor = clamped;
    notifyListeners();
  }

  /// Toggles reduced-motion preference.
  void setReduceMotion(bool value) {
    if (_reduceMotion == value) return;
    _reduceMotion = value;
    notifyListeners();
  }
}
