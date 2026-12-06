import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:numriddle/app/launch_splash_screen.dart';
import 'package:numriddle/app/numriddle_app.dart';
import 'package:numriddle/app/theme/numriddle_nav.dart';
import 'package:numriddle/app/theme/numriddle_theme.dart';
import 'package:numriddle/app/theme/numriddle_widgets.dart';
import 'package:numriddle/features/home/presentation/home_screen.dart';
import 'package:numriddle/features/how_to_play/presentation/screens/how_to_play_screen.dart';
import 'package:numriddle/features/auth/presentation/login_screen.dart';
import 'package:numriddle/features/profile/presentation/profile_page.dart';
import 'package:numriddle/features/settings/presentation/settings_screen.dart';
import 'package:numriddle/features/single_player/presentation/game_screen.dart';
import 'package:numriddle/features/single_player/presentation/result_screen.dart';
import 'package:numriddle/shared/domain/feedback_mode.dart';
import 'package:numriddle/shared/domain/game_record.dart';

void main() {
  test('game record IDs remain stable and are added to legacy records', () {
    final record = GameRecord(
      mode: FeedbackMode.logicGuess,
      won: true,
      attempts: 2,
      duration: const Duration(seconds: 25),
      finishedAt: DateTime(2025),
    );
    final restored = GameRecord.fromJson(record.toJson());
    final legacyJson = record.toJson()..remove('clientId');
    final migrated = GameRecord.fromJson(Map<String, dynamic>.from(legacyJson));

    expect(restored.clientId, record.clientId);
    expect(record.toJson()['finishedAt'], endsWith('Z'));
    expect(migrated.clientId, matches(RegExp(r'^[0-9a-f-]{36}$')));
    expect(GameRecord.fromJson(migrated.toJson()).clientId, migrated.clientId);
  });

  test(
    'merges account history by ID and keeps the local copy on duplicates',
    () {
      final local = GameRecord(
        clientId: '00000000-0000-4000-8000-000000000001',
        mode: FeedbackMode.logicGuess,
        won: true,
        attempts: 2,
        duration: const Duration(seconds: 20),
        finishedAt: DateTime.utc(2025),
      );
      final duplicate = GameRecord(
        clientId: local.clientId,
        mode: FeedbackMode.logicGuess,
        won: false,
        attempts: 8,
        duration: const Duration(seconds: 90),
        finishedAt: DateTime.utc(2025, 1, 2),
      );
      final accountOnly = GameRecord(
        clientId: '00000000-0000-4000-8000-000000000002',
        mode: FeedbackMode.colorMatch,
        won: false,
        attempts: 8,
        duration: const Duration(seconds: 90),
        finishedAt: DateTime.utc(2025, 1, 3),
      );

      final merged = mergeGameRecords([local], [duplicate, accountOnly]);

      expect(merged, hasLength(2));
      expect(
        merged.firstWhere((record) => record.clientId == local.clientId).won,
        isTrue,
      );
    },
  );

  testWidgets('shows entry choices, then remembers guest mode', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: NumRiddleApp()));

    expect(find.byType(LaunchSplashScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.text('CODEBREAKER ARCADE'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2800));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.byType(LaunchSplashScreen), findsNothing);

    await tester.tap(find.text('Continue as guest'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(NrBottomBar), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const ProviderScope(child: NumRiddleApp()));
    expect(find.byType(LaunchSplashScreen), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2800));
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('loads and saves theme, sound, and haptics locally', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'numriddle.auth.entry_choice.v1': 'guest',
      'numriddle.settings.theme_mode.v1': 'dark',
      'numriddle.settings.sound.v1': false,
      'numriddle.settings.haptics.v1': false,
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: NumRiddleApp()));
    await tester.pump(const Duration(milliseconds: 2800));
    await tester.tap(find.text('Settings').last);
    await tester.pump();

    var app = tester.widget<MaterialApp>(find.byType(MaterialApp).first);
    expect(app.themeMode, ThemeMode.dark);
    var switches = find.byType(Switch);
    expect(tester.widgetList<Switch>(switches).map((item) => item.value), [
      false,
      false,
    ]);

    await tester.tap(find.text('Light'));
    await tester.tap(switches.first);
    await tester.tap(switches.last);
    await tester.pump();
    await tester.pump();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('numriddle.settings.theme_mode.v1'), 'light');
    expect(preferences.getBool('numriddle.settings.sound.v1'), isTrue);
    expect(preferences.getBool('numriddle.settings.haptics.v1'), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const ProviderScope(child: NumRiddleApp()));
    await tester.pump(const Duration(milliseconds: 2800));
    await tester.tap(find.text('Settings').last);
    await tester.pump();

    app = tester.widget<MaterialApp>(find.byType(MaterialApp).first);
    expect(app.themeMode, ThemeMode.light);
    switches = find.byType(Switch);
    expect(tester.widgetList<Switch>(switches).map((item) => item.value), [
      true,
      true,
    ]);
  });

  testWidgets('Facebook entry only reports that it is coming soon', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: NumRiddleApp()));
    await tester.pump(const Duration(milliseconds: 2800));

    await tester.tap(find.text('Continue with Facebook'));
    await tester.pump();

    expect(find.text('Facebook sign-in is coming soon.'), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
  });

  testWidgets('guest statistics page edits its name and shows game stats', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final records = [
      GameRecord(
        mode: FeedbackMode.logicGuess,
        won: true,
        attempts: 2,
        duration: const Duration(seconds: 25),
        finishedAt: DateTime.utc(2025),
      ),
      GameRecord(
        mode: FeedbackMode.colorMatch,
        won: false,
        attempts: 8,
        duration: const Duration(seconds: 80),
        finishedAt: DateTime.utc(2025, 1, 2),
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildNumRiddleTheme(Brightness.light),
        home: Scaffold(body: ProfileScreen(records: records)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('NumRiddle player'), findsOneWidget);
    expect(find.text('GAMES'), findsOneWidget);
    expect(find.text('WINS'), findsOneWidget);
    expect(find.text('WIN RATE'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsNWidgets(2));
    expect(find.text('50%'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit name'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'PuzzleFox');
    await tester.tap(find.byTooltip('Save name'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('PuzzleFox'), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getString(
        'numriddle.profile.display_name.v1',
      ),
      'PuzzleFox',
    );
  });

  testWidgets('Profile confirms before calling clear-and-logout', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    var logoutCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildNumRiddleTheme(Brightness.light),
        home: Scaffold(
          body: ProfileScreen(
            records: const [],
            onLogout: () async => logoutCalls++,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.scrollUntilVisible(
      find.text('Log out'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Log out'), findsOneWidget);
    await tester.tap(find.text('Log out'));
    await tester.pump();
    expect(find.text('Log out?'), findsOneWidget);
    expect(logoutCalls, 0);

    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text('Log out')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(logoutCalls, 1);
  });

  testWidgets('handles background and resume lifecycle events', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: NumRiddleApp()));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('opens either mode directly from the Home menu', (tester) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final selections = <String>[];
    var multiplayerOpened = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildNumRiddleTheme(Brightness.light),
        home: Scaffold(
          body: HomeScreen(
            onStart: (mode) => selections.add('solo:${mode.name}'),
            onRules: () {},
            onMultiplayer: () => multiplayerOpened = true,
            onProfile: () {},
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('mode_logic')), findsOneWidget);
    expect(find.byKey(const ValueKey('mode_color')), findsOneWidget);
    expect(find.text('Code duel'), findsOneWidget);
    expect(find.text('Race to crack their secret'), findsOneWidget);
    final lightWordmark = tester.widget<Text>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text && widget.textSpan?.toPlainText() == 'NumRiddle',
      ),
    );
    final lightSpans = (lightWordmark.textSpan! as TextSpan).children!;
    expect((lightSpans[0] as TextSpan).style!.color, const Color(0xFF171A18));
    expect((lightSpans[1] as TextSpan).style!.color, const Color(0xFFED713E));

    await tester.tap(find.text('Code duel'));
    expect(multiplayerOpened, isTrue);
    await tester.tap(find.text('Logic Guess'));
    await tester.pump();
    await tester.tap(find.text('Color Match'));
    expect(selections, ['solo:logicGuess', 'solo:colorMatch']);
  });

  testWidgets('uses a visible Num wordmark in dark theme', (tester) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildNumRiddleTheme(Brightness.light),
        darkTheme: buildNumRiddleTheme(Brightness.dark),
        themeMode: ThemeMode.dark,
        home: Scaffold(
          body: HomeScreen(
            onStart: (_) {},
            onRules: () {},
            onMultiplayer: () {},
            onProfile: () {},
          ),
        ),
      ),
    );

    final wordmark = tester.widget<Text>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text && widget.textSpan?.toPlainText() == 'NumRiddle',
      ),
    );
    final spans = (wordmark.textSpan! as TextSpan).children!;
    expect((spans[0] as TextSpan).style!.color, Colors.white);
    expect((spans[1] as TextSpan).style!.color, const Color(0xFFED713E));
  });

  testWidgets(
    'shows provider connection status and connect actions in Settings',
    (tester) async {
      var googleConnects = 0;
      var facebookConnects = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildNumRiddleTheme(Brightness.light),
          home: Scaffold(
            body: SettingsScreen(
              themeMode: ThemeMode.light,
              sound: true,
              haptics: true,
              onTheme: (_) {},
              onSound: (_) {},
              onHaptics: (_) {},
              onConnectGoogle: () => googleConnects++,
              onConnectFacebook: () => facebookConnects++,
            ),
          ),
        ),
      );

      expect(find.text('Google'), findsOneWidget);
      expect(find.text('Facebook'), findsOneWidget);
      expect(find.text('Not connected'), findsNWidgets(2));
      await tester.tap(find.text('Connect Google'));
      await tester.tap(find.text('Connect Facebook'));
      expect(googleConnects, 1);
      expect(facebookConnects, 1);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildNumRiddleTheme(Brightness.light),
          home: Scaffold(
            body: SettingsScreen(
              themeMode: ThemeMode.light,
              sound: true,
              haptics: true,
              onTheme: (_) {},
              onSound: (_) {},
              onHaptics: (_) {},
              googleConnected: true,
              facebookConnected: true,
            ),
          ),
        ),
      );
      expect(find.text('Connected'), findsNWidgets(2));
      expect(find.text('Connect Google'), findsNothing);
      expect(find.text('Connect Facebook'), findsNothing);
    },
  );

  testWidgets(
    'button press-down feedback fires on every enabled or disabled tap',
    (tester) async {
      var pressDowns = 0;
      var actions = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildNumRiddleTheme(Brightness.light),
          home: Scaffold(
            body: Column(
              children: [
                NrButton(
                  key: const ValueKey('active'),
                  label: 'Active',
                  onTapDown: () => pressDowns++,
                  onPressed: () => actions++,
                ),
                NrButton(
                  key: const ValueKey('inactive'),
                  label: 'Inactive',
                  onTapDown: () => pressDowns++,
                  onPressed: null,
                ),
              ],
            ),
          ),
        ),
      );

      for (var index = 0; index < 10; index++) {
        await tester.tap(find.byKey(const ValueKey('active')));
      }
      await tester.tap(find.byKey(const ValueKey('inactive')));

      expect(pressDowns, 11);
      expect(actions, 10);
    },
  );

  test('bundles all game audio assets', () async {
    for (final name in [
      'music_bach_prelude_loop.mp3',
      'sfx_button.wav',
      'sfx_key.wav',
      'sfx_attempt.wav',
      'sfx_help_open.wav',
      'sfx_help_close.wav',
      'sfx_win.wav',
      'sfx_loss.wav',
    ]) {
      await rootBundle.load('assets/audios/$name');
    }
  });

  testWidgets('shows all-time metrics and separate mode breakdowns', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final start = DateTime(2026, 1, 1);
    final records = [
      GameRecord(
        mode: FeedbackMode.logicGuess,
        won: false,
        attempts: 10,
        duration: const Duration(seconds: 220),
        finishedAt: start.add(const Duration(minutes: 3)),
      ),
      GameRecord(
        mode: FeedbackMode.colorMatch,
        won: true,
        attempts: 4,
        duration: const Duration(seconds: 62),
        finishedAt: start.add(const Duration(minutes: 2)),
      ),
      GameRecord(
        mode: FeedbackMode.logicGuess,
        won: true,
        attempts: 5,
        duration: const Duration(seconds: 85),
        finishedAt: start.add(const Duration(minutes: 1)),
      ),
      GameRecord(
        mode: FeedbackMode.colorMatch,
        won: true,
        attempts: 3,
        duration: const Duration(seconds: 50),
        finishedAt: start,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: buildNumRiddleTheme(Brightness.light),
        home: Scaffold(body: ProfileScreen(records: records)),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('FASTEST WIN'), findsOneWidget);
    expect(find.text('00:50'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pump();
    expect(find.text('MODE BREAKDOWN'), findsOneWidget);
    expect(find.text('Logic Guess'), findsWidgets);
    expect(find.text('Color Match'), findsWidgets);
    expect(find.textContaining('Best 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('uses dark surfaces and readable text on the Profile page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final theme = buildNumRiddleTheme(Brightness.dark);
    final record = GameRecord(
      mode: FeedbackMode.logicGuess,
      won: false,
      attempts: 8,
      duration: const Duration(seconds: 182),
      finishedAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(body: ProfileScreen(records: [record])),
      ),
    );

    final title = tester.widget<Text>(find.text('YOUR STATS'));
    expect(title.style?.color, const Color(0xFF4F6FE8));
    final raisedSurfaces = tester
        .widgetList<Container>(find.byType(Container))
        .where(
          (container) =>
              container.decoration is BoxDecoration &&
              (container.decoration! as BoxDecoration).color ==
                  theme.colorScheme.surfaceContainerHighest,
        );
    expect(raisedSurfaces.length, greaterThanOrEqualTo(5));

    await tester.drag(find.byType(ListView), const Offset(0, -1200));
    await tester.pump();
    expect(find.text('LOSS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('restores all-time rounds from local preferences', (
    tester,
  ) async {
    final start = DateTime(2026, 1, 1);
    final savedRecords = [
      GameRecord(
        mode: FeedbackMode.logicGuess,
        won: true,
        attempts: 5,
        duration: const Duration(seconds: 85),
        finishedAt: start,
      ),
      GameRecord(
        mode: FeedbackMode.colorMatch,
        won: false,
        attempts: 8,
        duration: const Duration(seconds: 180),
        finishedAt: start.add(const Duration(minutes: 1)),
      ),
    ];
    SharedPreferences.setMockInitialValues({
      'numriddle.auth.entry_choice.v1': 'guest',
      'numriddle.game_records.v1': jsonEncode(
        savedRecords.map((record) => record.toJson()).toList(),
      ),
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: NumRiddleApp()));
    await tester.pump(const Duration(milliseconds: 2800));
    await tester.pump();
    await tester.tap(find.text('Stats'));
    await tester.pump();

    expect(find.text('2'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the win result and routes its bottom actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var menuTaps = 0;
    var replayTaps = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildNumRiddleTheme(Brightness.light),
        home: Scaffold(
          body: ResultScreen(
            won: true,
            secret: '4529',
            attempts: 5,
            maxAttempts: 10,
            duration: const Duration(seconds: 85),
            tip: 'Keep using the clues.',
            onMenu: () => menuTaps++,
            onReplay: () => replayTaps++,
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Code cracked!'), findsOneWidget);
    expect(find.text('5/10'), findsOneWidget);
    expect(find.text('01:25'), findsOneWidget);
    expect(find.text('MODE'), findsNothing);
    expect(find.bySemanticsLabel('Return to play'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Return to main menu'));
    await tester.pump();
    expect(menuTaps, 1);
    await tester.tap(find.text('Play again'));
    await tester.pump();
    expect(replayTaps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('themes both win and loss result screens for dark mode', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final theme = buildNumRiddleTheme(Brightness.dark);

    for (final won in [true, false]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: ResultScreen(
            won: won,
            secret: '4529',
            attempts: won ? 5 : 8,
            maxAttempts: won ? 10 : 8,
            duration: const Duration(seconds: 85),
            tip: 'Try a fresh set of digits.',
            onMenu: () {},
            onReplay: () {},
          ),
        ),
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, theme.colorScheme.surface);
      final heading = tester.widget<Text>(
        find.text(won ? 'Code cracked!' : 'So close!'),
      );
      expect(heading.style?.color, theme.colorScheme.onSurface);
      final raisedCards = tester
          .widgetList<Container>(find.byType(Container))
          .where(
            (container) =>
                container.decoration is BoxDecoration &&
                (container.decoration! as BoxDecoration).color ==
                    theme.colorScheme.surfaceContainerHighest,
          );
      expect(raisedCards.length, greaterThanOrEqualTo(won ? 2 : 3));
      if (!won) {
        final tip = tester.widget<Text>(
          find.text('Tip: Try a fresh set of digits.'),
        );
        expect(tip.style?.color, theme.colorScheme.onSurface);
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('shows attempts, time, and replay on the loss result', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildNumRiddleTheme(Brightness.light),
        home: Scaffold(
          body: ResultScreen(
            won: false,
            secret: '4529',
            attempts: 8,
            maxAttempts: 8,
            duration: const Duration(seconds: 182),
            tip: 'Try a fresh set of digits.',
            onMenu: () {},
            onReplay: () {},
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('So close!'), findsOneWidget);
    expect(find.text('8/8'), findsOneWidget);
    expect(find.text('03:02'), findsOneWidget);
    expect(
      find.textContaining('Tip: Try a fresh set of digits.'),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);
    expect(find.bySemanticsLabel('Return to play'), findsNothing);
  });

  testWidgets('shows the How to Play guide and thinking mascot', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildNumRiddleTheme(Brightness.light),
        home: const Scaffold(body: HowToPlayScreen()),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('How to play'), findsOneWidget);
    final mascot = tester.widget<NrMascot>(find.byType(NrMascot));
    expect(mascot.pose, NrPose.think);
    expect(find.text('Pick a style'), findsOneWidget);
    expect(find.text('Read the feedback'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pump();
    expect(find.textContaining('SECRET 4235'), findsOneWidget);
    expect(
      find.textContaining(
        'Color Match shows O − − X. Logic Guess shows green 1',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows Logic Guess rules in the game help dialog', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(461, 566);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildNumRiddleTheme(Brightness.light),
        home: GameScreen(
          mode: FeedbackMode.logicGuess,
          onFinished: (_) {},
          sound: false,
          haptics: false,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Make a 4-digit guess'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('How to play Logic Guess'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('How to play Logic Guess'), findsOneWidget);
    expect(
      tester
          .getSize(find.byKey(const Key('nr-confirmation-dialog-fixed-height')))
          .height,
      closeTo(566 * .8, 1),
    );
    expect(
      find.byKey(const Key('nr-confirmation-dialog-scroll')),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        'Green tells you how many digits are in the right spot.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        'Orange tells you how many digits from your guess are in the code, including the green ones.',
      ),
      findsOneWidget,
    );
    expect(find.text('YOUR TIP'), findsOneWidget);
    expect(
      find.textContaining('Start with four different digits'),
      findsOneWidget,
    );

    await tester.tap(find.text('Got it'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('shows Color Match rules in the game help dialog', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildNumRiddleTheme(Brightness.light),
        home: GameScreen(
          mode: FeedbackMode.colorMatch,
          onFinished: (_) {},
          sound: false,
          haptics: false,
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('How to play Color Match'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('How to play Color Match'), findsOneWidget);
    expect(
      tester
          .getSize(find.byKey(const Key('nr-confirmation-dialog-fixed-height')))
          .height,
      closeTo(844 * .8, 1),
    );
    expect(
      find.byKey(const Key('nr-confirmation-dialog-scroll')),
      findsOneWidget,
    );
    expect(
      find.textContaining('orange is in the code but in another spot'),
      findsOneWidget,
    );
    expect(find.text('YOUR TIP'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('confirms both system and in-game back before leaving a round', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildNumRiddleTheme(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => GameScreen(
                    mode: FeedbackMode.logicGuess,
                    onFinished: (_) {},
                    sound: false,
                    haptics: false,
                  ),
                ),
              ),
              child: const Text('Open game'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open game'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Leave game?'), findsOneWidget);
    await tester.tap(find.text('Stay here'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Make a 4-digit guess'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Return to play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Leave game?'), findsOneWidget);
    await tester.tap(find.text('Leave game'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Open game'), findsOneWidget);
  });
}
