import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:numriddle/core/theme/numriddle_mode_icons.dart';
import 'package:numriddle/core/theme/numriddle_widgets.dart';
import 'package:numriddle/domain/entities/feedback_mode.dart';

const _logic = Color(0xFF4F6FE8);
const _color = Color(0xFFD8478F);
const _multiplayer = Color(0xFF8052E5);
const _green = Color(0xFF2E9F78);
const _orange = Color(0xFFEF7045);
const _gray = Color(0xFFC9C6BC);
const _gold = Color(0xFFF5B521);
const _edge = Color(0xFFE5DDC9);

enum _GuideMode { logicGuess, colorMatch, multiplayer }

class HowToPlayScreen extends StatefulWidget {
  const HowToPlayScreen({this.onStart, this.onTapDown, super.key});

  /// Optional: shows a "Play" button at the bottom of each guide.
  final ValueChanged<FeedbackMode>? onStart;

  /// Optional: tap sound/haptics for the mode switch and the play button.
  final VoidCallback? onTapDown;

  @override
  State<HowToPlayScreen> createState() => _HowToPlayScreenState();
}

class _HowToPlayScreenState extends State<HowToPlayScreen> {
  _GuideMode _mode = _GuideMode.logicGuess;
  Color get _accent => switch (_mode) {
    _GuideMode.logicGuess => _logic,
    _GuideMode.colorMatch => _color,
    _GuideMode.multiplayer => _multiplayer,
  };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _RulesDotsPainter())),
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
          children: [
            SizedBox(
              height: 186,
              child: Stack(
                children: [
                  Positioned(
                    right: -4,
                    top: 8,
                    child: NrMascot(
                      pose: NrPose.think,
                      size: width < 400 ? 128 : 148,
                      semanticLabel: 'NumRiddle mascot thinking',
                    ),
                  ),
                  SizedBox(
                    width: width * .64,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('THE RULES', style: _eyebrow(_accent)),
                        const SizedBox(height: 8),
                        Text(
                          'How to play',
                          maxLines: 1,
                          style: GoogleFonts.fredoka(
                            fontSize: width < 400 ? 35 : 40,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Choose a solo mode or learn how to challenge a friend.',
                          style: GoogleFonts.nunito(
                            color: colors.onSurfaceVariant,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Pill('4 digits'),
                _Pill('1 to 9'),
                _Pill('No repeats'),
              ],
            ),
            const SizedBox(height: 18),
            _ModeSwitch(
              mode: _mode,
              onTapDown: widget.onTapDown,
              onChanged: (mode) => setState(() => _mode = mode),
            ),
            const SizedBox(height: 20),
            AnimatedSwitcher(
              duration: Duration(milliseconds: reduce ? 0 : 260),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, .03),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey(_mode),
                child: switch (_mode) {
                  _GuideMode.logicGuess => _logicGuide(context),
                  _GuideMode.colorMatch => _colorGuide(context),
                  _GuideMode.multiplayer => _multiplayerGuide(context),
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ===================================================== LOGIC GUESS guide
  Widget _logicGuide(BuildContext context) {
    final tries = FeedbackMode.logicGuess.maxAttempts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _mission(
          context,
          'A secret code is hiding: four different digits from 1 to 9. You have $tries tries. After every guess, two numbers tell you how close you are.',
          tries: tries,
          triesLabel: '$tries tries to crack it',
          icon: NrModeIcon.logic,
          accent: _logic,
        ),
        _section(context, 'The two clue numbers'),
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _ClueBig(
                color: _green,
                value: '1',
                title: 'Green number',
                body: 'How many digits are in the exact right spot.',
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: _ClueBig(
                color: _orange,
                value: '2',
                title: 'Orange number',
                body: 'How many guessed digits are in the code but in the wrong spot. Green ones do not count.',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const _Callout(
          color: _logic,
          icon: Icons.calculate_rounded,
          text: 'Orange counts only correct digits in the wrong spot. Green matches are not counted again.',
        ),
        _section(context, 'Watch it work'),
        const _SecretCard(secret: '1234'),
        const SizedBox(height: 12),
        const _ExampleCard(
          round: 1,
          accent: _logic,
          guess: _GuessRow('1378'),
          result: _CountPair(green: 1, orange: 1),
          notes: [
            (_green, '1 is in the right spot, so green shows 1.'),
            (
              _orange,
              '3 is in the code but in the wrong spot, so orange shows 1.',
            ),
          ],
        ),
        const _ExampleCard(
          round: 2,
          accent: _logic,
          guess: _GuessRow('3412'),
          result: _CountPair(green: 0, orange: 4),
          notes: [
            (_green, 'No digit sits in its right spot, so green shows 0.'),
            (
              _orange,
              'All four digits are in the code, just in the wrong places. Orange shows 4. Time to shuffle!',
            ),
          ],
        ),
        const _ExampleCard(
          round: 3,
          accent: _logic,
          guess: _GuessRow('5678'),
          result: _CountPair(green: 0, orange: 0),
          notes: [
            (
              _gray,
              'Both numbers are 0, so none of these digits are in the code. Cross out 5, 6, 7 and 8 for good.',
            ),
          ],
        ),
        const _ExampleCard(
          round: 4,
          accent: _logic,
          guess: _GuessRow('1234'),
          result: _CountPair(green: 4, orange: 0),
          notes: [
            (
              _gold,
              'Green is 4 and orange is 0. Every digit is in its right spot. Code cracked!',
            ),
          ],
        ),
        _section(context, 'Pro tips'),
        const _TipsCard(
          accent: _logic,
          tips: [
            'Orange counts only misplaced digits; green matches are separate.',
            'Green 0 and orange 0? You just eliminated four digits in one guess.',
            'Orange 4 means all four digits are in the code but in the wrong spots.',
            'Change one digit at a time to learn which digit does what.',
          ],
        ),
        _cta(),
      ],
    );
  }

  // ===================================================== COLOR MATCH guide
  Widget _colorGuide(BuildContext context) {
    final tries = FeedbackMode.colorMatch.maxAttempts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _mission(
          context,
          'A secret code is hiding: four different digits from 1 to 9. You have $tries tries. Every digit you guess gets its own colored tile, so you get a clue for each position.',
          tries: tries,
          triesLabel: '$tries tries to crack it',
          icon: NrModeIcon.color,
          accent: _color,
        ),
        _section(context, 'The three tiles'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
          decoration: _cardDecoration(context),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _TileKey(
                  mark: NrMark.exact,
                  digit: '4',
                  title: 'Exact',
                  detail: 'Solid green.\nRight digit,\nright spot.',
                ),
              ),
              Expanded(
                child: _TileKey(
                  mark: NrMark.present,
                  digit: '2',
                  title: 'Present',
                  detail: 'Orange ring.\nIn the code,\nwrong spot.',
                ),
              ),
              Expanded(
                child: _TileKey(
                  mark: NrMark.absent,
                  digit: '9',
                  title: 'Absent',
                  detail: 'Flat grey.\nNot in the\ncode at all.',
                ),
              ),
            ],
          ),
        ),
        _section(context, 'Watch it work'),
        const _SecretCard(secret: '4235'),
        const SizedBox(height: 12),
        const _ExampleCard(
          round: 1,
          accent: _color,
          guess: _MarkRow(
            digits: '2185',
            marks: [NrMark.present, NrMark.absent, NrMark.absent, NrMark.exact],
          ),
          notes: [
            (_orange, '2 is in the code, but not in the first spot.'),
            (_gray, '1 and 8 are not in the code at all.'),
            (_green, '5 is in exactly the right spot.'),
          ],
        ),
        const _ExampleCard(
          round: 2,
          accent: _color,
          guess: _MarkRow(
            digits: '4253',
            marks: [NrMark.exact, NrMark.exact, NrMark.present, NrMark.present],
          ),
          notes: [
            (_green, '4 and 2 are locked in their right spots.'),
            (_orange, '5 and 3 are in the code but swapped. Swap them to win!'),
          ],
        ),
        const _ExampleCard(
          round: 3,
          accent: _color,
          guess: _MarkRow(
            digits: '1678',
            marks: [NrMark.absent, NrMark.absent, NrMark.absent, NrMark.absent],
          ),
          notes: [
            (
              _gray,
              'Every tile is grey, so none of these digits are in the code. Skip them from now on.',
            ),
          ],
        ),
        const _ExampleCard(
          round: 4,
          accent: _color,
          guess: _MarkRow(
            digits: '4235',
            marks: [NrMark.exact, NrMark.exact, NrMark.exact, NrMark.exact],
          ),
          notes: [(_gold, 'Four solid green tiles. Code cracked!')],
        ),
        _section(context, 'Pro tips'),
        const _TipsCard(
          accent: _color,
          tips: [
            'Keep green tiles where they are and only move the orange ones.',
            'Grey digits are safe to forget. Never use them again.',
            'Orange digits belong in the code. Try them in different spots.',
            'You only get 8 tries, so use early guesses to test lots of new digits.',
          ],
        ),
        _cta(),
      ],
    );
  }

  // ======================================================= MULTIPLAYER guide
  Widget _multiplayerGuide(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _mission(
        context,
        'Create a room and share its code, or join a friend. Each player secretly chooses four different digits from 1 to 9.',
        tries: 10,
        triesLabel: '10 guesses per player',
        icon: NrModeIcon.friends,
        accent: _multiplayer,
      ),
      _section(context, 'Read the clues'),
      const _Callout(
        color: _multiplayer,
        icon: Icons.compare_arrows_rounded,
        text: 'Green counts digits in the correct spot. Orange counts digits in the code but in the wrong spot.',
      ),
      const SizedBox(height: 12),
      const _SecretCard(secret: '1234'),
      const SizedBox(height: 12),
      const _ExampleCard(
        round: 1,
        accent: _multiplayer,
        guess: _GuessRow('1263'),
        result: _CountPair(green: 2, orange: 1),
        notes: [
          (_green, '1 and 2 are in the correct spots, so green shows 2.'),
          (
            _orange,
            '3 is in the secret but in the wrong spot, so orange shows 1.',
          ),
        ],
      ),
      _section(context, 'Take turns and win'),
      const _TipsCard(
        accent: _multiplayer,
        tips: [
          'Take turns guessing your opponent’s secret. You can guess only on your turn.',
          'Each turn lasts 30 seconds. If time runs out, the turn passes automatically.',
          'The first player to crack the other secret wins. If both players use all 10 guesses without solving it, the duel is a draw.',
        ],
      ),
      _cta(),
    ],
  );

  // ----------------------------------------------------------- shared bits
  Widget _mission(
    BuildContext context,
    String body, {
    required int tries,
    required String triesLabel,
    required NrModeIcon icon,
    required Color accent,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              NrModeSticker(icon: icon, color: accent, size: 42, tilt: 0),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Your mission',
                  style: GoogleFonts.fredoka(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: GoogleFonts.nunito(
              color: colors.onSurfaceVariant,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: List.generate(
              tries,
              (i) => Expanded(
                child: Container(
                  height: 8,
                  margin: EdgeInsets.only(right: i == tries - 1 ? 0 : 5),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            triesLabel,
            style: GoogleFonts.nunito(
              color: accent,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10, left: 4),
    child: Text(
      title.toUpperCase(),
      style: _eyebrow(Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );

  Widget _cta() {
    final onStart = widget.onStart;
    final mode = switch (_mode) {
      _GuideMode.logicGuess => FeedbackMode.logicGuess,
      _GuideMode.colorMatch => FeedbackMode.colorMatch,
      _GuideMode.multiplayer => null,
    };
    if (onStart == null || mode == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: NrButton(
        label: 'Play ${mode.label}',
        icon: Icons.play_arrow_rounded,
        onTapDown: widget.onTapDown,
        onPressed: () => onStart(mode),
      ),
    );
  }
}

// ============================================================ mode switch
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({
    required this.mode,
    required this.onChanged,
    this.onTapDown,
  });
  final _GuideMode mode;
  final ValueChanged<_GuideMode> onChanged;
  final VoidCallback? onTapDown;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _ModeTab(
          label: 'Logic Guess',
          sub: 'Counts',
          icon: NrModeIcon.logic,
          color: _logic,
          selected: mode == _GuideMode.logicGuess,
          onTapDown: onTapDown,
          onTap: () => onChanged(_GuideMode.logicGuess),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _ModeTab(
          label: 'Color Match',
          sub: 'Tiles',
          icon: NrModeIcon.color,
          color: _color,
          selected: mode == _GuideMode.colorMatch,
          onTapDown: onTapDown,
          onTap: () => onChanged(_GuideMode.colorMatch),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _ModeTab(
          label: 'Multiplayer',
          sub: 'Duel',
          icon: NrModeIcon.friends,
          color: _multiplayer,
          selected: mode == _GuideMode.multiplayer,
          onTapDown: onTapDown,
          onTap: () => onChanged(_GuideMode.multiplayer),
        ),
      ),
    ],
  );
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.sub,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
    this.onTapDown,
  });
  final String label;
  final String sub;
  final NrModeIcon icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onTapDown;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final edge = dark ? colors.outline : _edge;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label guide',
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (_) => onTapDown?.call(),
        child: GestureDetector(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              decoration: BoxDecoration(
                gradient: selected
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [color, Color.lerp(color, Colors.black, .14)!],
                      )
                    : null,
                color: selected ? null : colors.surface,
                borderRadius: BorderRadius.circular(20),
                border: selected ? null : Border.all(color: edge, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: selected
                        ? Color.lerp(color, Colors.black, .42)!
                        : edge,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  NrModeSticker(icon: icon, color: color, size: 40, tilt: 0),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.fredoka(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      height: 1.05,
                      color: selected ? Colors.white : colors.onSurface,
                    ),
                  ),
                  Text(
                    sub,
                    maxLines: 1,
                    style: GoogleFonts.nunito(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? const Color(0xCCFFFFFF)
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================ guide pieces
class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: GoogleFonts.nunito(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 12,
        fontWeight: FontWeight.w900,
      ),
    ),
  );
}

class _ClueBig extends StatelessWidget {
  const _ClueBig({
    required this.color,
    required this.value,
    required this.title,
    required this.body,
  });
  final Color color;
  final String value;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 62,
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Color.lerp(color, Colors.black, .3)!,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Text(
              value,
              style: GoogleFonts.fredoka(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: GoogleFonts.fredoka(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            style: GoogleFonts.nunito(
              color: colors.onSurfaceVariant,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _Callout extends StatelessWidget {
  const _Callout({required this.color, required this.icon, required this.text});
  final Color color;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withAlpha(24),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: color.withAlpha(90), width: 2),
    ),
    child: Row(
      children: [
        Icon(icon, color: color, size: 26),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.nunito(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
        ),
      ],
    ),
  );
}

class _SecretCard extends StatelessWidget {
  const _SecretCard({required this.secret});
  final String secret;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: _cardDecoration(context),
    child: Column(
      children: [
        Text(
          'THE SECRET CODE IN THESE EXAMPLES',
          style: _eyebrow(Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final digit in secret.split(''))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: NrFeedbackTile(
                  mark: NrMark.empty,
                  digit: digit,
                  size: 48,
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _ExampleCard extends StatelessWidget {
  const _ExampleCard({
    required this.round,
    required this.accent,
    required this.guess,
    required this.notes,
    this.result,
  });
  final int round;
  final Color accent;
  final Widget guess;
  final Widget? result;
  final List<(Color, String)> notes;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: accent.withAlpha(28),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'GUESS $round',
              style: GoogleFonts.nunito(
                color: accent,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                letterSpacing: .6,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: guess),
              if (result != null) ...[const SizedBox(width: 8), result!],
            ],
          ),
          const SizedBox(height: 12),
          for (final (color, text) in notes) _Note(color: color, text: text),
        ],
      ),
    ),
  );
}

class _GuessRow extends StatelessWidget {
  const _GuessRow(this.digits);
  final String digits;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final digit in digits.split(''))
        Padding(
          padding: const EdgeInsets.only(right: 7),
          child: NrFeedbackTile(mark: NrMark.empty, digit: digit, size: 40),
        ),
    ],
  );
}

class _MarkRow extends StatelessWidget {
  const _MarkRow({required this.digits, required this.marks});
  final String digits;
  final List<NrMark> marks;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < digits.length; i++)
        Padding(
          padding: const EdgeInsets.only(right: 9),
          child: NrFeedbackTile(mark: marks[i], digit: digits[i], size: 46),
        ),
    ],
  );
}

class _CountPair extends StatelessWidget {
  const _CountPair({required this.green, required this.orange});
  final int green;
  final int orange;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      _CountBox(color: _green, value: green),
      const SizedBox(width: 6),
      _CountBox(color: _orange, value: orange),
    ],
  );
}

class _CountBox extends StatelessWidget {
  const _CountBox({required this.color, required this.value});
  final Color color;
  final int value;
  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 34,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(10),
      boxShadow: [
        BoxShadow(
          color: Color.lerp(color, Colors.black, .3)!,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Text(
      '$value',
      style: GoogleFonts.fredoka(
        color: Colors.white,
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note({required this.color, required this.text});
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 12,
          height: 12,
          margin: const EdgeInsets.only(top: 3),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.nunito(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
        ),
      ],
    ),
  );
}

class _TileKey extends StatelessWidget {
  const _TileKey({
    required this.mark,
    required this.digit,
    required this.title,
    required this.detail,
  });
  final NrMark mark;
  final String digit;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        NrFeedbackTile(mark: mark, digit: digit, size: 56),
        const SizedBox(height: 10),
        Text(
          title,
          style: GoogleFonts.fredoka(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: GoogleFonts.nunito(
            color: colors.onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
        ),
      ],
    );
  }
}

class _TipsCard extends StatelessWidget {
  const _TipsCard({required this.accent, required this.tips});
  final Color accent;
  final List<String> tips;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _gold,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.bolt_rounded,
                  color: Color(0xFF171A18),
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Level up',
                style: GoogleFonts.fredoka(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final tip in tips)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tip,
                      style: GoogleFonts.nunito(
                        color: colors.onSurface,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ================================================================ helpers
BoxDecoration _cardDecoration(BuildContext context, {double radius = 24}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final colors = Theme.of(context).colorScheme;
  final edge = dark ? colors.outline : _edge;
  return BoxDecoration(
    color: dark ? colors.surfaceContainerHighest : const Color(0xFFFFFEFA),
    border: Border.all(color: edge, width: 2),
    borderRadius: BorderRadius.circular(radius),
    boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 4))],
  );
}

class _RulesDotsPainter extends CustomPainter {
  const _RulesDotsPainter();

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
  bool shouldRepaint(_RulesDotsPainter oldDelegate) => false;
}

TextStyle _eyebrow(Color color) => GoogleFonts.nunito(
  fontSize: 10,
  fontWeight: FontWeight.w900,
  letterSpacing: 0.8,
  color: color,
);
// import 'package:material_ui/material_ui.dart';
// import 'package:google_fonts/google_fonts.dart';
// import 'package:numriddle/core/theme/numriddle_widgets.dart';

// class HowToPlayScreen extends StatelessWidget {
//   const HowToPlayScreen({super.key});

//   @override
//   Widget build(BuildContext context) {
//     final colors = Theme.of(context).colorScheme;
//     final width = MediaQuery.sizeOf(context).width;
//     return Stack(
//       children: [
//         const Positioned.fill(child: CustomPaint(painter: _RulesDotsPainter())),
//         ListView(
//           padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
//           children: [
//             SizedBox(
//               height: 230,
//               child: Stack(
//                 children: [
//                   Positioned(
//                     right: -4,
//                     top: 30,
//                     child: NrMascot(
//                       pose: NrPose.think,
//                       size: width < 400 ? 132 : 150,
//                       semanticLabel: 'NumRiddle mascot thinking',
//                     ),
//                   ),
//                   SizedBox(
//                     width: width * .73,
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: [
//                         Text('THE RULES', style: _eyebrow(colors.primary)),
//                         const SizedBox(height: 10),
//                         Text(
//                           'How to play',
//                           maxLines: 1,
//                           style: GoogleFonts.fredoka(
//                             fontSize: width < 400 ? 35 : 40,
//                             fontWeight: FontWeight.w700,
//                             color: colors.onSurface,
//                             height: 1.05,
//                           ),
//                         ),
//                         const SizedBox(height: 10),
//                         Text(
//                           'Four digits. No repeats. Use the clues to find the hidden code.',
//                           style: GoogleFonts.nunito(
//                             color: colors.onSurfaceVariant,
//                             fontSize: 16,
//                             fontWeight: FontWeight.w700,
//                             height: 1.45,
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//             const _RuleStep(
//               '01',
//               'Pick a style',
//               'Logic Guess gives you counts. Color Match marks each digit.',
//               color: Color(0xFFF36E3F),
//             ),
//             const _RuleStep(
//               '02',
//               'Make a guess',
//               'Choose four different digits from 1 to 9, then check your code.',
//               color: Color(0xFF2E9F78),
//             ),
//             const _RuleStep(
//               '03',
//               'Read the feedback',
//               'In Color Match, X is the right digit in the right place, O is in the code but in a different place, and a dash is not in the code. In Logic Guess, green counts digits in the right place and orange counts all guessed digits in the code, including the green ones.',
//               color: Color(0xFF6D88C4),
//             ),
//             const _RuleStep(
//               '04',
//               'Crack it in time',
//               'You get 10 attempts in Logic Guess and 8 in Color Match. Solve the code to win.',
//               color: Color(0xFFF5B521),
//             ),
//             const SizedBox(height: 12),
//             const _ClueKey(),
//             const SizedBox(height: 12),
//             const _ExampleCard(),
//           ],
//         ),
//       ],
//     );
//   }
// }

// class _RuleStep extends StatelessWidget {
//   const _RuleStep(this.number, this.title, this.body, {required this.color});
//   final String number;
//   final String title;
//   final String body;
//   final Color color;
//   @override
//   Widget build(BuildContext context) {
//     final colors = Theme.of(context).colorScheme;
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 17),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Container(
//             width: 66,
//             height: 66,
//             alignment: Alignment.center,
//             decoration: BoxDecoration(
//               color: color,
//               borderRadius: BorderRadius.circular(20),
//               boxShadow: [
//                 BoxShadow(
//                   color: Color.lerp(color, Colors.black, .3)!,
//                   offset: const Offset(0, 4),
//                 ),
//               ],
//             ),
//             child: Text(
//               number,
//               style: GoogleFonts.fredoka(
//                 color: Colors.white,
//                 fontSize: 22,
//                 fontWeight: FontWeight.w700,
//               ),
//             ),
//           ),
//           const SizedBox(width: 14),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   title,
//                   style: GoogleFonts.fredoka(
//                     fontSize: 21,
//                     fontWeight: FontWeight.w700,
//                     color: colors.onSurface,
//                   ),
//                 ),
//                 const SizedBox(height: 3),
//                 Text(
//                   body,
//                   style: GoogleFonts.nunito(
//                     color: colors.onSurfaceVariant,
//                     fontSize: 15,
//                     fontWeight: FontWeight.w700,
//                     height: 1.4,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _ClueKey extends StatelessWidget {
//   const _ClueKey();

//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);
//     final dark = theme.brightness == Brightness.dark;
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
//       decoration: BoxDecoration(
//         color: dark ? theme.colorScheme.surfaceContainerHighest : Colors.white,
//         border: Border.all(
//           color: dark ? theme.colorScheme.outline : const Color(0xFFE5DDC9),
//           width: 2,
//         ),
//         borderRadius: BorderRadius.circular(24),
//       ),
//       child: Row(
//         children: const [
//           Expanded(
//             child: _ClueItem('X', Color(0xFF2E9F78), 'Exact', 'Right spot'),
//           ),
//           Expanded(
//             child: _ClueItem('O', Color(0xFFEF7045), 'Present', 'Wrong spot'),
//           ),
//           Expanded(
//             child: _ClueItem('−', Color(0xFFC9C6BC), 'Absent', 'Not in code'),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _ClueItem extends StatelessWidget {
//   const _ClueItem(this.mark, this.color, this.title, this.detail);
//   final String mark;
//   final Color color;
//   final String title;
//   final String detail;

//   @override
//   Widget build(BuildContext context) => Column(
//     children: [
//       Container(
//         width: 48,
//         height: 42,
//         alignment: Alignment.center,
//         decoration: BoxDecoration(
//           color: color,
//           borderRadius: BorderRadius.circular(15),
//           boxShadow: [
//             BoxShadow(
//               color: Color.lerp(color, Colors.black, .3)!,
//               offset: const Offset(0, 4),
//             ),
//           ],
//         ),
//         child: Text(
//           mark,
//           style: GoogleFonts.fredoka(
//             color: Colors.white,
//             fontSize: 24,
//             fontWeight: FontWeight.w700,
//           ),
//         ),
//       ),
//       const SizedBox(height: 8),
//       Text(
//         title,
//         style: GoogleFonts.fredoka(fontSize: 16, fontWeight: FontWeight.w700),
//       ),
//       Text(
//         detail,
//         textAlign: TextAlign.center,
//         style: GoogleFonts.nunito(
//           color: Theme.of(context).brightness == Brightness.dark
//               ? Theme.of(context).colorScheme.onSurfaceVariant
//               : const Color(0xFF636A65),
//           fontSize: 12,
//           fontWeight: FontWeight.w700,
//         ),
//       ),
//     ],
//   );
// }

// class _ExampleCard extends StatelessWidget {
//   const _ExampleCard();

//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);
//     final dark = theme.brightness == Brightness.dark;
//     return Container(
//       padding: const EdgeInsets.all(14),
//       decoration: BoxDecoration(
//         color: dark
//             ? theme.colorScheme.surfaceContainerHighest
//             : const Color(0xFFFFFEFA),
//         border: Border.all(
//           color: dark ? theme.colorScheme.outline : const Color(0xFFE5DDC9),
//           width: 2,
//         ),
//         borderRadius: BorderRadius.circular(24),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Text(
//             'EXAMPLE · SECRET 4235',
//             style: _eyebrow(
//               dark
//                   ? theme.colorScheme.onSurfaceVariant
//                   : const Color(0xFF636A65),
//             ),
//           ),
//           const SizedBox(height: 12),
//           Row(
//             children: [
//               for (final (digit, mark) in const [
//                 ('2', NrMark.present),
//                 ('1', NrMark.absent),
//                 ('8', NrMark.absent),
//                 ('5', NrMark.exact),
//               ]) ...[
//                 Expanded(
//                   child: Center(
//                     child: NrFeedbackTile(mark: mark, digit: digit, size: 44),
//                   ),
//                 ),
//               ],
//               Icon(
//                 Icons.arrow_forward_rounded,
//                 color: dark
//                     ? theme.colorScheme.onSurfaceVariant
//                     : const Color(0xFF636A65),
//               ),
//               const SizedBox(width: 6),
//               Text(
//                 'O − − X',
//                 style: GoogleFonts.fredoka(
//                   fontSize: 18,
//                   fontWeight: FontWeight.w700,
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 10),
//           Text(
//             'With secret 4235 and guess 2185, Color Match shows O − − X. Logic Guess shows green 1 (the 5 is in the right spot) and orange 2 (the 2 and 5 are in the code).',
//             style: GoogleFonts.nunito(
//               color: theme.colorScheme.onSurfaceVariant,
//               fontSize: 12,
//               fontWeight: FontWeight.w700,
//               height: 1.35,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _RulesDotsPainter extends CustomPainter {
//   const _RulesDotsPainter();

//   @override
//   void paint(Canvas canvas, Size size) {
//     final paint = Paint()..color = const Color(0x1B514C42);
//     for (double x = 2; x < size.width; x += 22) {
//       for (double y = 2; y < size.height; y += 22) {
//         canvas.drawCircle(Offset(x, y), 1.2, paint);
//       }
//     }
//   }

//   @override
//   bool shouldRepaint(_RulesDotsPainter oldDelegate) => false;
// }

// TextStyle _eyebrow(Color color) => GoogleFonts.nunito(
//   fontSize: 10,
//   fontWeight: FontWeight.w700,
//   letterSpacing: 0.8,
//   color: color,
// );
