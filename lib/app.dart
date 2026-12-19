import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/audio/game_audio.dart';
import 'package:numriddle/core/router/app_router.dart';
import 'package:numriddle/core/theme/app_theme.dart';
import 'package:numriddle/domain/entities/settings_preferences.dart';
import 'package:numriddle/features/auth/application/session_controller.dart';
import 'package:numriddle/features/settings/application/settings_controller.dart';

class NumRiddleApp extends ConsumerStatefulWidget {
  const NumRiddleApp({super.key});

  @override
  ConsumerState<NumRiddleApp> createState() => _NumRiddleAppState();
}

class _NumRiddleAppState extends ConsumerState<NumRiddleApp>
    with WidgetsBindingObserver {
  StreamSubscription<List<ConnectivityResult>>? _connectivity;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Riverpod 2.x has no `fireImmediately` — apply initial sound manually.
    // SettingsController default is `sound: true`, so this matches what the
    // user sees on first frame. `ref.listen` below handles the real value once
    // prefs load.
    unawaited(
      ref
          .read(gameAudioProvider)
          .setEnabled(ref.read(settingsControllerProvider).preferences.sound),
    );

    _connectivity = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (!online) return;
      final session = ref.read(sessionControllerProvider);
      if (!session.isAccountMode) return;
      unawaited(ref.read(sessionControllerProvider.notifier).refreshProfile());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_connectivity?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final audio = ref.read(gameAudioProvider);
    unawaited(audio.setAppActive(state == AppLifecycleState.resumed));
    if (state == AppLifecycleState.resumed) {
      final session = ref.read(sessionControllerProvider);
      if (session.isAccountMode && session.splashComplete) {
        unawaited(
          ref.read(sessionControllerProvider.notifier).refreshProfile(),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(settingsControllerProvider);

    ref.listen<SettingsState>(
      settingsControllerProvider,
      (_, next) => unawaited(
        ref.read(gameAudioProvider).setEnabled(next.preferences.sound),
      ),
    );

    final themeMode = switch (settings.preferences.themeMode) {
      AppThemeMode.light => ThemeMode.light,
      AppThemeMode.dark => ThemeMode.dark,
    };

    return MaterialApp.router(
      title: 'NumRiddle',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      routerConfig: router,
    );
  }
}
