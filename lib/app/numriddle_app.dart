import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:numriddle/core/audio/game_audio.dart';
import 'package:numriddle/app/launch_splash_screen.dart';
import 'package:numriddle/app/theme/numriddle_nav.dart';
import 'package:numriddle/app/theme/numriddle_theme.dart';
import 'package:numriddle/features/home/presentation/home_screen.dart';
import 'package:numriddle/features/how_to_play/presentation/screens/how_to_play_screen.dart';
import 'package:numriddle/features/profile/presentation/statistics_dashboard.dart';
import 'package:numriddle/features/settings/presentation/settings_screen.dart';
import 'package:numriddle/features/single_player/presentation/game_screen.dart';
import 'package:numriddle/shared/domain/feedback_mode.dart';
import 'package:numriddle/shared/domain/game_record.dart';

class NumRiddleApp extends StatefulWidget {
  const NumRiddleApp({super.key});

  @override
  State<NumRiddleApp> createState() => _NumRiddleAppState();
}

class _NumRiddleAppState extends State<NumRiddleApp> {
  ThemeMode _themeMode = ThemeMode.light;
  bool _sound = true;
  bool _haptics = true;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'NumRiddle',
    debugShowCheckedModeBanner: false,
    themeMode: _themeMode,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    home: AppShell(
      themeMode: _themeMode,
      sound: _sound,
      haptics: _haptics,
      onTheme: (value) => setState(() => _themeMode = value),
      onSound: (value) => setState(() => _sound = value),
      onHaptics: (value) => setState(() => _haptics = value),
    ),
  );
}

ThemeData _theme(Brightness brightness) => buildNumRiddleTheme(brightness);

class AppShell extends StatefulWidget {
  const AppShell({
    required this.themeMode,
    required this.sound,
    required this.haptics,
    required this.onTheme,
    required this.onSound,
    required this.onHaptics,
    super.key,
  });

  final ThemeMode themeMode;
  final bool sound;
  final bool haptics;
  final ValueChanged<ThemeMode> onTheme;
  final ValueChanged<bool> onSound;
  final ValueChanged<bool> onHaptics;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  static const _recordsKey = 'numriddle.game_records.v1';

  int _tab = 0;
  bool _showSplash = true;
  final List<GameRecord> _records = [];
  final GameAudio _audio = GameAudio();
  late final Future<void> _recordsLoaded;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _recordsLoaded = _loadRecords();
    unawaited(_audio.setEnabled(widget.sound));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(_audio.setAppActive(state == AppLifecycleState.resumed));
  }

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sound != widget.sound) {
      unawaited(_audio.setEnabled(widget.sound));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_audio.dispose());
    super.dispose();
  }

  void _menuFeedback() {
    if (widget.sound) unawaited(_audio.play(GameSound.button));
    if (widget.haptics) unawaited(HapticFeedback.selectionClick());
  }

  Future<void> _loadRecords() async {
    final preferences = await SharedPreferences.getInstance();
    final savedRecords = preferences.getString(_recordsKey);
    if (savedRecords == null) {
      return;
    }
    try {
      final decoded = jsonDecode(savedRecords);
      if (decoded is! List) {
        return;
      }
      final records = decoded
          .whereType<Map<String, dynamic>>()
          .map(GameRecord.fromJson)
          .toList();
      if (mounted) {
        setState(() => _records.addAll(records));
      }
    } on FormatException {
      return;
    }
  }

  Future<void> _recordFinished(GameRecord record) async {
    await _recordsLoaded;
    if (!mounted) {
      return;
    }
    setState(() => _records.insert(0, record));
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _recordsKey,
      jsonEncode(_records.map((record) => record.toJson()).toList()),
    );
  }

  void _dismissSplash() {
    if (!mounted) {
      return;
    }
    setState(() => _showSplash = false);
  }

  void _start(FeedbackMode mode) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          mode: mode,
          sound: widget.sound,
          haptics: widget.haptics,
          audio: _audio,
          onFinished: (record) => unawaited(_recordFinished(record)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showSplash) {
      return LaunchSplashScreen(onComplete: _dismissSplash);
    }

    final pages = [
      HomeScreen(
        onStart: _start,
        onButtonTapDown: _menuFeedback,
        onRules: () {
          setState(() => _tab = 1);
        },
      ),
      const HowToPlayScreen(),
      StatisticsScreen(records: _records),
      SettingsScreen(
        themeMode: widget.themeMode,
        sound: widget.sound,
        haptics: widget.haptics,
        onTheme: widget.onTheme,
        onSound: widget.onSound,
        onHaptics: widget.onHaptics,
        onTapDown: _menuFeedback,
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: IndexedStack(index: _tab, children: pages),
          ),
        ),
      ),
      bottomNavigationBar: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: NrBottomBar(
            selectedIndex: _tab,
            onTapDown: _menuFeedback,
            onSelected: (index) {
              setState(() => _tab = index);
            },
          ),
        ),
      ),
    );
  }
}
