/// NumRiddle's own theme enum — never import Flutter's `ThemeMode` here.
enum AppThemeMode { light, dark }

class SettingsPreferences {
  const SettingsPreferences({
    this.themeMode = AppThemeMode.light,
    this.sound = true,
    this.haptics = true,
  });

  final AppThemeMode themeMode;
  final bool sound;
  final bool haptics;

  SettingsPreferences copyWith({
    AppThemeMode? themeMode,
    bool? sound,
    bool? haptics,
  }) => SettingsPreferences(
    themeMode: themeMode ?? this.themeMode,
    sound: sound ?? this.sound,
    haptics: haptics ?? this.haptics,
  );
}
