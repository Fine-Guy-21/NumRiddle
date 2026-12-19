import 'package:shared_preferences/shared_preferences.dart';

import 'package:numriddle/domain/entities/settings_preferences.dart';

class SettingsLocalDataSource {
  static const _themeModeKey = 'numriddle.settings.theme_mode.v1';
  static const _soundKey = 'numriddle.settings.sound.v1';
  static const _hapticsKey = 'numriddle.settings.haptics.v1';

  Future<SettingsPreferences> load() async {
    final prefs = await SharedPreferences.getInstance();
    final theme = prefs.getString(_themeModeKey);
    return SettingsPreferences(
      themeMode: theme == 'dark' ? AppThemeMode.dark : AppThemeMode.light,
      sound: prefs.getBool(_soundKey) ?? true,
      haptics: prefs.getBool(_hapticsKey) ?? true,
    );
  }

  Future<void> save(SettingsPreferences preferences) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, preferences.themeMode.name);
    await prefs.setBool(_soundKey, preferences.sound);
    await prefs.setBool(_hapticsKey, preferences.haptics);
  }
}
