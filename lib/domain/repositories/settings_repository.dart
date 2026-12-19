import 'package:numriddle/domain/entities/settings_preferences.dart';

abstract class SettingsRepository {
  Future<SettingsPreferences> load();
  Future<void> save(SettingsPreferences preferences);
}
