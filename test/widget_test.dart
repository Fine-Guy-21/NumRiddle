import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:numriddle/app/launch_splash_screen.dart';
import 'package:numriddle/app/numriddle_app.dart';
import 'package:numriddle/app/theme/numriddle_nav.dart';
import 'package:numriddle/app/theme/numriddle_theme.dart';
import 'package:numriddle/app/theme/numriddle_widgets.dart';
import 'package:numriddle/features/home/presentation/home_screen.dart';
import 'package:numriddle/features/how_to_play/presentation/screens/how_to_play_screen.dart';
import 'package:numriddle/features/profile/presentation/statistics_dashboard.dart';
import 'package:numriddle/features/single_player/presentation/game_screen.dart';
import 'package:numriddle/features/single_player/presentation/result_screen.dart';
import 'package:numriddle/shared/domain/feedback_mode.dart';
import 'package:numriddle/shared/domain/game_record.dart';

void main() {
  testWidgets('shows the launch splash before opening the game hub', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const NumRiddleApp());

    expect(find.byType(LaunchSplashScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.text('CODEBREAKER ARCADE'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2800));

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(NrBottomBar), findsOneWidget);
    expect(find.byType(LaunchSplashScreen), findsNothing);
  });

  testWidgets('handles background and resume lifecycle events', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const NumRiddleApp());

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

    await tester.pumpWidget(
      MaterialApp(
        theme: buildNumRiddleTheme(Brightness.light),
        home: Scaffold(
          body: HomeScreen(
            onStart: (mode) => selections.add('solo:${mode.name}'),
            onRules: () {},
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('mode_logic')), findsOneWidget);
    expect(find.byKey(const ValueKey('mode_color')), findsOneWidget);
    expect(find.text('Code duel'), findsOneWidget);
    expect(find.text('Coming soon'), findsOneWidget);
    final lightWordmark = tester.widget<Text>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text && widget.textSpan?.toPlainText() == 'NumRiddle',
      ),
    );
    final lightSpans = (lightWordmark.textSpan! as TextSpan).children!;
    expect((lightSpans[0] as TextSpan).style!.color, const Color(0xFF171A18));
    expect((lightSpans[1] as TextSpan).style!.color, const Color(0xFFED713E));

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
          body: HomeScreen(onStart: (_) {}, onRules: () {}),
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
        home: Scaffold(body: StatisticsScreen(records: records)),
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

  testWidgets('uses dark surfaces and readable text on the Stats page', (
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
        home: Scaffold(body: StatisticsScreen(records: [record])),
      ),
    );

    final title = tester.widget<Text>(find.text('Your stats'));
    expect(title.style?.color, theme.colorScheme.onSurface);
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
      'numriddle.game_records.v1': jsonEncode(
        savedRecords.map((record) => record.toJson()).toList(),
      ),
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const NumRiddleApp());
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
    await tester.pumpAndSettle();

    expect(find.text('How to play Logic Guess'), findsOneWidget);
    expect(
      find.textContaining('orange count is all digits in the code'),
      findsOneWidget,
    );
    expect(find.text('YOUR TIP'), findsOneWidget);
    expect(
      find.textContaining('Start with four different digits'),
      findsOneWidget,
    );

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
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
    await tester.pumpAndSettle();

    expect(find.text('How to play Color Match'), findsOneWidget);
    expect(
      find.textContaining('A solid orange tile means it is in'),
      findsOneWidget,
    );
    expect(find.text('YOUR TIP'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
  });
}
