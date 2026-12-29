import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App settings, stored as key–value pairs with shared_preferences.
/// Only harmless configuration belongs here; tokens live in TokenStore (Keystore / Keychain).
class SettingsRepository extends ChangeNotifier {
  SettingsRepository(this._preferences);

  static const _themeKey = 'settings.themeMode';

  final SharedPreferences _preferences;

  ThemeMode get themeMode => ThemeMode.values.asNameMap()[_preferences.getString(_themeKey)] ?? ThemeMode.system;

  Future<void> setThemeMode(ThemeMode mode) async {
    final saving = _preferences.setString(_themeKey, mode.name); // the in-memory copy changes at once
    notifyListeners();
    await saving;
  }
}
