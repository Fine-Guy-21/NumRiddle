import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/audio/game_audio.dart';
import 'package:numriddle/core/router/route_names.dart';
import 'package:numriddle/core/theme/numriddle_widgets.dart';
import 'package:numriddle/core/widgets/dialogs/nr_confirmation_dialog.dart';
import 'package:numriddle/domain/entities/feedback_mode.dart';
import 'package:numriddle/domain/entities/game_record.dart';
import 'package:numriddle/domain/services/color_match_engine.dart';
import 'package:numriddle/domain/services/guess_engine.dart';
import 'package:numriddle/domain/services/logic_guess_engine.dart';
import 'package:numriddle/features/auth/application/session_controller.dart';
import 'package:numriddle/features/profile/application/records_controller.dart';
import 'package:numriddle/features/profile/application/sync_controller.dart';
import 'package:numriddle/features/settings/application/settings_controller.dart';
import 'package:numriddle/features/single_player/presentation/result_screen.dart';

class GameScreen extends ConsumerStatefulWidget {
  static const routeName = RouteNames.game;
  const GameScreen({required this.mode, super.key});
  final FeedbackMode mode;

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  // static final _digits = [
  //   FilteringTextInputFormatter.allow(RegExp(r'[1-9]')),
  //   LengthLimitingTextInputFormatter(4),
  // ];

  late String _secret;
  late Stopwatch _watch;
  Timer? _timer;
  final List<_Attempt> _attempts = [];
  String _input = '';
  bool _finished = false;
  bool _exitConfirmationOpen = false;
  bool _allowPop = false;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  void _newRound() {
    _timer?.cancel();
    _secret = GuessEngine.generateSecret();
    _watch = Stopwatch()..start();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_finished) {
        setState(() => _seconds = _watch.elapsed.inSeconds);
      }
    });
    _attempts.clear();
    _input = '';
    _finished = false;
    _seconds = 0;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _watch.stop();
    super.dispose();
  }

  void _tapFeedback({
    GameSound sound = GameSound.key,
    bool strongHaptics = false,
  }) {
    final prefs = ref.read(settingsControllerProvider).preferences;
    if (prefs.sound) {
      unawaited(ref.read(gameAudioProvider).play(sound));
    }
    if (prefs.haptics) {
      unawaited(
        strongHaptics
            ? HapticFeedback.mediumImpact()
            : HapticFeedback.selectionClick(),
      );
    }
  }

  void _digit(int digit) {
    final value = '$digit';
    if (_finished || _input.length == 4 || _input.contains(value)) return;
    setState(() => _input += value);
  }

  void _backspace() {
    if (_input.isEmpty || _finished) return;
    setState(() => _input = _input.substring(0, _input.length - 1));
  }

  _Attempt? _evaluate(String guess) {
    try {
      return switch (widget.mode) {
        FeedbackMode.logicGuess => _LogicAttempt(
          guess,
          LogicGuessEngine.evaluate(secret: _secret, guess: guess),
        ),
        FeedbackMode.colorMatch => _ColorAttempt(
          guess,
          ColorMatchEngine.evaluate(secret: _secret, guess: guess),
        ),
      };
    } on FormatException {
      return null;
    }
  }

  void _checkTapDown() {
    if (_input.length != 4 || _finished) {
      _tapFeedback(sound: GameSound.button);
      return;
    }
    final attempt = _evaluate(_input);
    if (attempt == null) {
      _tapFeedback(sound: GameSound.button);
      return;
    }
    final won = attempt.won;
    final lastAttempt = _attempts.length + 1 >= widget.mode.maxAttempts;
    _tapFeedback(
      sound: won
          ? GameSound.win
          : lastAttempt
          ? GameSound.loss
          : GameSound.attempt,
      strongHaptics: won || lastAttempt,
    );
  }

  void _submit() {
    if (_input.length != 4 || _finished) return;
    final attempt = _evaluate(_input);
    if (attempt == null) return;
    final won = attempt.won;
    final lastAttempt = _attempts.length + 1 >= widget.mode.maxAttempts;
    final roundOver = won || lastAttempt;
    final count = _attempts.length + 1;
    setState(() {
      _attempts.add(attempt);
      _input = '';
      _finished = roundOver;
      if (roundOver) _seconds = _watch.elapsed.inSeconds;
    });
    if (!roundOver) return;

    _timer?.cancel();
    _watch.stop();

    final record = GameRecord(
      mode: widget.mode,
      won: won,
      attempts: count,
      duration: Duration(seconds: _seconds),
      finishedAt: DateTime.now(),
    );
    unawaited(_persistRecord(record));
  }

  Future<void> _persistRecord(GameRecord record) async {
    await ref.read(recordsControllerProvider.notifier).add(record);
    final session = ref.read(sessionControllerProvider);
    if (session.isAccountMode && session.isAccountVerified) {
      try {
        await ref.read(syncControllerProvider).push([record]);
      } on Object {
        // Sync failure — local record stays, next sync will retry.
      }
    }
  }

  Future<void> _showInstructions() async {
    await showDialog<void>(
      context: context,
      builder: (_) => NrConfirmationDialog(
        title: 'How to play ${widget.mode.label}',
        heightFactor: .8,
        cancelLabel: null,
        confirmLabel: 'Got it',
        mascotLabel: 'NumRiddle mascot cheering you on',
        onConfirmTapDown: () => _tapFeedback(sound: GameSound.helpClose),
        onCloseTapDown: () => _tapFeedback(sound: GameSound.helpClose),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _InstructionSection(
              title: 'Your mission',
              description: 'The computer is hiding a secret code made of four different digits from 1 to 9.',
            ),
            _InstructionSection(
              title: 'Make a guess',
              description:
                  'Tap four different digits, then tap Check code. You get up to ${widget.mode.maxAttempts} guesses.',
            ),
            _InstructionSection(
              title: 'Read the clues',
              description: widget.mode == FeedbackMode.logicGuess
                  ? 'Green tells you how many digits are in the right spot. Orange tells you how many digits from your guess are in the code, including the green ones.'
                  : 'Each tile gives a clue: green is the right digit in the right spot, orange is in the code but in another spot, and grey is not in the code.',
            ),
            _InstructionSection(
              title: 'Your tip',
              description: _coachMessage,
              highlighted: true,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmExit() async {
    if (_finished || _exitConfirmationOpen || _allowPop) return;
    _exitConfirmationOpen = true;
    try {
      final shouldLeave = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        barrierColor: const Color(0x99171A18),
        builder: (_) => NrConfirmationDialog(
          title: 'Leave game?',
          content: Text(
            'Your round is still going. If you leave now, this game will be lost.',
            textAlign: TextAlign.center,
            style: GoogleFonts.nunito(
              fontSize: 13.5,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          confirmLabel: 'Leave game',
          cancelLabel: 'Stay here',
          confirmIcon: Icons.logout_outlined,
          mascotLabel: 'NumRiddle mascot waving goodbye',
        ),
      );
      if (shouldLeave != true || !mounted) return;
      setState(() => _allowPop = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(RouteNames.playPath);
          }
        }
      });
    } finally {
      _exitConfirmationOpen = false;
    }
  }

  String get _coachMessage {
    if (_attempts.isEmpty) {
      return 'Start with four different digits from 1 to 9. Use the feedback to guide your next guess.';
    }
    if (_attempts.length < 2) {
      return 'Use the clues from your last guess to narrow down the code.';
    }
    final latest = _attempts.last;
    for (final digit in latest.guess.split('')) {
      if (_attempts
          .take(_attempts.length - 1)
          .any((attempt) => attempt.guess.contains(digit))) {
        return '$digit appears in more than one guess. Try testing a new digit.';
      }
    }
    final exact = latest.exactCount;
    final misplaced = latest.misplacedCount;
    if (exact > 0) {
      return '$exact digit${exact == 1 ? '' : 's'} in the right place. Keep those positions.';
    }
    if (misplaced > 0) {
      return 'Some digits are in the code. Try moving them to different positions.';
    }
    return 'None of those digits are in the code. Try a fresh set.';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).height < 700;
    if (_finished) {
      final last = _attempts.last;
      return ResultScreen(
        won: last.won,
        secret: _secret,
        attempts: _attempts.length,
        maxAttempts: widget.mode.maxAttempts,
        duration: Duration(seconds: _seconds),
        tip: _coachMessage,
        onMenu: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(RouteNames.playPath);
          }
        },
        onReplay: () => setState(_newRound),
        onMenuTapDown: () => _tapFeedback(sound: GameSound.button),
        onReplayTapDown: () => _tapFeedback(sound: GameSound.button),
      );
    }
    final modeColor = widget.mode == FeedbackMode.logicGuess
        ? const Color(0xFFED713E)
        : const Color(0xFF2E9F78);
    return PopScope<void>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmExit());
      },
      child: Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _GameDotsPainter()),
            ),
            SafeArea(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 20),
                child: Column(
                  children: [
                    SizedBox(
                      height: compact ? 46 : 52,
                      child: Row(
                        children: [
                          NrButton(
                            label: '',
                            semanticLabel: 'Return to play',
                            icon: Icons.arrow_back_rounded,
                            variant: NrButtonVariant.secondary,
                            expand: false,
                            height: compact ? 40 : 46,
                            onTapDown: () =>
                                _tapFeedback(sound: GameSound.button),
                            onPressed: _confirmExit,
                          ),
                          SizedBox(width: compact ? 6 : 12),
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: modeColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    widget.mode.label.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.nunito(
                                      color: modeColor,
                                      fontSize: compact ? 10 : 12,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: compact ? 1 : 1.8,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _Pill(
                            icon: Icons.timer_outlined,
                            text: _time(_seconds),
                          ),
                          SizedBox(width: compact ? 4 : 8),
                          NrButton(
                            label: '',
                            semanticLabel: 'How to play ${widget.mode.label}',
                            icon: Icons.help_outline_rounded,
                            variant: NrButtonVariant.secondary,
                            expand: false,
                            height: compact ? 40 : 46,
                            onTapDown: () =>
                                _tapFeedback(sound: GameSound.helpOpen),
                            onPressed: _showInstructions,
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(
                        top: compact ? 6 : 14,
                        bottom: compact ? 5 : 10,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Crack the code',
                            style: GoogleFonts.fredoka(
                              color: colors.onSurface,
                              fontSize: compact ? 32 : 39,
                              fontWeight: FontWeight.w700,
                              height: 1,
                            ),
                          ),
                          SizedBox(height: compact ? 3 : 7),
                          Row(
                            children: [
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '${_attempts.length}',
                                        style: TextStyle(color: modeColor),
                                      ),
                                      TextSpan(
                                        text:
                                            ' / ${widget.mode.maxAttempts} attempts used',
                                        style: TextStyle(
                                          color: colors.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.nunito(
                                    fontSize: compact ? 12 : 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: compact ? 5 : 9),
                          Row(
                            children: List.generate(widget.mode.maxAttempts, (
                              index,
                            ) {
                              return Expanded(
                                child: Container(
                                  height: 7,
                                  margin: EdgeInsets.only(
                                    right: index == widget.mode.maxAttempts - 1
                                        ? 0
                                        : 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: index < _attempts.length
                                        ? modeColor
                                        : colors.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(5),
                                    boxShadow: index < _attempts.length
                                        ? [
                                            BoxShadow(
                                              color: modeColor.withAlpha(60),
                                              offset: const Offset(0, 2),
                                            ),
                                          ]
                                        : null,
                                  ),
                                ),
                              );
                            }),
                          ),
                          SizedBox(height: compact ? 7 : 12),
                          Row(
                            children: List.generate(4, (index) {
                              final filled = index < _input.length;
                              final isCursor =
                                  index == _input.length && !_finished;
                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: index == 3 ? 0 : 10,
                                  ),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 150),
                                    height: compact ? 60 : 76,
                                    decoration: BoxDecoration(
                                      color: filled
                                          ? const Color(0xFFFFE7DA)
                                          : colors.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(22),
                                      border: Border.all(
                                        color: filled || isCursor
                                            ? const Color(0xFFEF7045)
                                            : colors.outline,
                                        width: 2,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: filled || isCursor
                                              ? const Color(0xFFC6532B)
                                              : colors.outline,
                                          offset: const Offset(0, 5),
                                        ),
                                      ],
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      filled
                                          ? _input[index]
                                          : isCursor
                                          ? '|'
                                          : '•',
                                      style: GoogleFonts.fredoka(
                                        fontSize: compact ? 26 : 32,
                                        fontWeight: FontWeight.w700,
                                        color: filled || isCursor
                                            ? const Color(0xFF3B2117)
                                            : colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                    if (widget.mode == FeedbackMode.colorMatch)
                      const _FeedbackLegend(colorMatch: true),
                    Expanded(
                      child: Column(
                        children: [
                          if (_attempts.isNotEmpty &&
                              widget.mode == FeedbackMode.logicGuess)
                            const _FeedbackLegend(colorMatch: false),
                          Expanded(
                            child: _attempts.isEmpty
                                ? Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Make a 4-digit guess',
                                          style: GoogleFonts.fredoka(
                                            color: colors.onSurface,
                                            fontSize: 20,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Choose four different digits from 1 to 9.',
                                          textAlign: TextAlign.center,
                                          style: GoogleFonts.nunito(
                                            color: colors.onSurfaceVariant,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : ListView.builder(
                                    padding: const EdgeInsets.only(
                                      top: 5,
                                      bottom: 8,
                                    ),
                                    reverse: true,
                                    itemCount: _attempts.length,
                                    itemBuilder: (context, index) =>
                                        _AttemptRow(
                                          attempt:
                                              _attempts[_attempts.length -
                                                  index -
                                                  1],
                                          mode: widget.mode,
                                          number: _attempts.length - index,
                                        ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: 9,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 7,
                          crossAxisSpacing: 8,
                          mainAxisExtent: compact ? 52 : 64,
                        ),
                        itemBuilder: (context, index) {
                          final digit = index + 1;
                          final disabled =
                              _finished ||
                              _input.length == 4 ||
                              _input.contains('$digit');
                          return _DigitKey(
                            digit: digit,
                            disabled: disabled,
                            height: compact ? 48 : 60,
                            onTapDown: _tapFeedback,
                            onTap: () => _digit(digit),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(0, compact ? 4 : 8, 0, 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 88,
                            child: NrButton(
                              label: '',
                              semanticLabel: 'Backspace',
                              icon: Icons.backspace_outlined,
                              variant: NrButtonVariant.secondary,
                              height: compact ? 46 : 56,
                              onTapDown: () =>
                                  _tapFeedback(sound: GameSound.button),
                              onPressed: _input.isEmpty || _finished
                                  ? null
                                  : _backspace,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: NrButton(
                              onTapDown: _checkTapDown,
                              onPressed: _input.length == 4 && !_finished
                                  ? _submit
                                  : null,
                              icon: _input.length == 4
                                  ? Icons.lock_open_rounded
                                  : Icons.lock_outline_rounded,
                              label: 'Check code',
                              height: compact ? 46 : 56,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ feedback types

sealed class _Attempt {
  const _Attempt(this.guess);
  final String guess;
  bool get won;
  int get exactCount;
  int get misplacedCount;
}

class _LogicAttempt extends _Attempt {
  const _LogicAttempt(super.guess, this.feedback);
  final LogicGuessFeedback feedback;
  @override
  bool get won => feedback.exact == 4;
  @override
  int get exactCount => feedback.exact;
  @override
  int get misplacedCount => feedback.existing - feedback.exact;
}

class _ColorAttempt extends _Attempt {
  const _ColorAttempt(super.guess, this.feedback);
  final ColorMatchFeedback feedback;
  @override
  bool get won => feedback.exactCount == 4;
  @override
  int get exactCount => feedback.exactCount;
  @override
  int get misplacedCount => feedback.presentCount;
}

// ------------------------------------------------------------------ widgets

class _InstructionSection extends StatelessWidget {
  const _InstructionSection({
    required this.title,
    required this.description,
    this.highlighted = false,
  });

  final String title;
  final String description;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final body = Text(
      description,
      style: GoogleFonts.nunito(
        color: colors.onSurface,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: GoogleFonts.nunito(
              color: colors.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 7),
          if (highlighted)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(14),
              ),
              child: body,
            )
          else
            body,
        ],
      ),
    );
  }
}

class _FeedbackLegend extends StatelessWidget {
  const _FeedbackLegend({required this.colorMatch});
  final bool colorMatch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labels = colorMatch
        ? const [
            (Color(0xFF2E9F78), 'exact'),
            (Color(0xFFEF7045), 'present'),
            (Color(0xFFC9C6BC), 'absent'),
          ]
        : const [
            (Color(0xFF2E9F78), 'right place'),
            (Color(0xFFEF7045), 'existing numbers'),
          ];
    final labelColor = theme.brightness == Brightness.dark
        ? theme.colorScheme.onSurfaceVariant
        : const Color(0xFF636A65);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (final (color, label) in labels) ...[
            Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.nunito(
                color: labelColor,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 16),
          ],
        ],
      ),
    );
  }
}

class _GameDotsPainter extends CustomPainter {
  const _GameDotsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x1B514C42);
    for (double x = 2; x < size.width; x += 22) {
      for (double y = 2; y < size.height; y += 22) {
        canvas.drawCircle(Offset(x, y), 1.2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_GameDotsPainter oldDelegate) => false;
}

class _DigitKey extends StatelessWidget {
  const _DigitKey({
    required this.digit,
    required this.disabled,
    required this.height,
    required this.onTapDown,
    required this.onTap,
  });
  final int digit;
  final bool disabled;
  final double height;
  final VoidCallback onTapDown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return NrButton(
      label: '$digit',
      mono: true,
      variant: NrButtonVariant.secondary,
      height: height,
      onTapDown: onTapDown,
      onPressed: disabled ? null : onTap,
    );
  }
}

class _AttemptRow extends StatelessWidget {
  const _AttemptRow({
    required this.attempt,
    required this.mode,
    required this.number,
  });
  final _Attempt attempt;
  final FeedbackMode mode;
  final int number;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final historySurface = dark ? colors.surfaceContainerHighest : Colors.white;
    final historyOutline = dark ? colors.outline : const Color(0xFF20231F);
    final historyShadow = dark
        ? const Color(0xFF171A18)
        : const Color(0xFF20231F);
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: mode == FeedbackMode.logicGuess
          ? Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: historySurface,
                border: Border.all(color: historyOutline, width: 2),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(color: historyShadow, offset: const Offset(0, 4)),
                ],
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '$number',
                      style: GoogleFonts.nunito(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      attempt.guess.split('').join('  '),
                      style: GoogleFonts.fredoka(
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  _Count(
                    color: const Color(0xFF2E9F78),
                    value: attempt.exactCount,
                  ),
                  const SizedBox(width: 8),
                  _Count(
                    color: const Color(0xFFEF7045),
                    value: attempt.exactCount + attempt.misplacedCount,
                  ),
                ],
              ),
            )
          : Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: historySurface,
                border: Border.all(color: historyOutline, width: 2),
                borderRadius: BorderRadius.circular(23),
                boxShadow: [
                  BoxShadow(color: historyShadow, offset: const Offset(0, 4)),
                ],
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '$number',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.nunito(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(4, (index) {
                        final mark = _markFor(index);
                        return NrFeedbackTile(
                          mark: mark,
                          digit: attempt.guess[index],
                          size: 34,
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  NrMark _markFor(int index) {
    final attempt = this.attempt;
    if (attempt is! _ColorAttempt) return NrMark.absent;
    return switch (attempt.feedback.marks[index]) {
      ColorMatchMark.exact => NrMark.exact,
      ColorMatchMark.present => NrMark.present,
      ColorMatchMark.absent => NrMark.absent,
    };
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.color, required this.value});
  final Color color;
  final int value;

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 30,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(7),
    ),
    child: Text(
      '$value',
      style: GoogleFonts.fredoka(
        color: Colors.white,
        fontSize: 17,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(
      children: [
        Icon(icon, size: 14),
        const SizedBox(width: 5),
        Text(
          text,
          style: GoogleFonts.fredoka(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

String _time(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
