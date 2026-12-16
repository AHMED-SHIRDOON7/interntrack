import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Light / Dark / System theme, saved in shared_preferences.
class ThemeProvider extends ChangeNotifier {
  static const _key = 'theme_mode';

  ThemeMode _mode;
  ThemeProvider([this._mode = ThemeMode.system]);

  ThemeMode get mode => _mode;

  /// Reads the saved mode (call before runApp).
  static Future<ThemeMode> loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    return switch (prefs.getString(_key)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  /// True when the app is currently showing the dark theme.
  bool isDark(BuildContext context) =>
      _mode == ThemeMode.dark ||
      (_mode == ThemeMode.system && MediaQuery.platformBrightnessOf(context) == Brightness.dark);

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }
}
