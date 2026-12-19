import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:numriddle/data/repositories/settings_repository_impl.dart';
import 'package:numriddle/domain/entities/settings_preferences.dart';

class SettingsState {
  const SettingsState({
    this.preferences = const SettingsPreferences(),
    this.isLoaded = false,
  });

  final SettingsPreferences preferences;
  final bool isLoaded;

  SettingsState copyWith({SettingsPreferences? preferences, bool? isLoaded}) =>
      SettingsState(
        preferences: preferences ?? this.preferences,
        isLoaded: isLoaded ?? this.isLoaded,
      );
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(SettingsController.new);

class SettingsController extends Notifier<SettingsState> {
  bool _disposed = false;

  @override
  SettingsState build() {
    ref.onDispose(() => _disposed = true);
    _initialize();
    return const SettingsState();
  }

  Future<void> _initialize() async {
    final prefs = await ref.read(settingsRepositoryProvider).load();
    if (_disposed) return;
    state = SettingsState(preferences: prefs, isLoaded: true);
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    final next = state.preferences.copyWith(themeMode: mode);
    state = state.copyWith(preferences: next);
    await ref.read(settingsRepositoryProvider).save(next);
  }

  Future<void> setSound(bool enabled) async {
    final next = state.preferences.copyWith(sound: enabled);
    state = state.copyWith(preferences: next);
    await ref.read(settingsRepositoryProvider).save(next);
  }

  Future<void> setHaptics(bool enabled) async {
    final next = state.preferences.copyWith(haptics: enabled);
    state = state.copyWith(preferences: next);
    await ref.read(settingsRepositoryProvider).save(next);
  }
}
