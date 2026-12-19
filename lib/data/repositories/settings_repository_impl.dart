import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:numriddle/data/datasources/settings_local_datasource.dart';
import 'package:numriddle/domain/entities/settings_preferences.dart';
import 'package:numriddle/domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl(this._local);
  final SettingsLocalDataSource _local;

  @override
  Future<SettingsPreferences> load() => _local.load();

  @override
  Future<void> save(SettingsPreferences preferences) =>
      _local.save(preferences);
}

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepositoryImpl(SettingsLocalDataSource());
});
