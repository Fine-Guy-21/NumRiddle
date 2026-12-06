import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:numriddle/app/theme/numriddle_widgets.dart';

class HowToPlayScreen extends StatelessWidget {
  const HowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    return Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _RulesDotsPainter())),
        ListView(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
          children: [
            SizedBox(
              height: 230,
              child: Stack(
                children: [
                  Positioned(
                    right: -4,
                    top: 30,
                    child: NrMascot(
                      pose: NrPose.think,
                      size: width < 400 ? 132 : 150,
                      semanticLabel: 'NumRiddle mascot thinking',
                    ),
                  ),
                  SizedBox(
                    width: width * .73,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('THE RULES', style: _eyebrow(colors.primary)),
                        const SizedBox(height: 10),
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
                        const SizedBox(height: 10),
                        Text(
                          'Four digits. No repeats. Use the clues to find the hidden code.',
                          style: GoogleFonts.nunito(
                            color: colors.onSurfaceVariant,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const _RuleStep(
              '01',
              'Pick a style',
              'Logic Guess gives you counts. Color Match marks each digit.',
              color: Color(0xFFF36E3F),
            ),
            const _RuleStep(
              '02',
              'Make a guess',
              'Choose four different digits from 1 to 9, then check your code.',
              color: Color(0xFF2E9F78),
            ),
            const _RuleStep(
              '03',
              'Read the feedback',
              'In Color Match, X is the right digit in the right place, O is in the code but in a different place, and a dash is not in the code. In Logic Guess, green counts digits in the right place and orange counts all guessed digits in the code, including the green ones.',
              color: Color(0xFF6D88C4),
            ),
            const _RuleStep(
              '04',
              'Crack it in time',
              'You get 10 attempts in Logic Guess and 8 in Color Match. Solve the code to win.',
              color: Color(0xFFF5B521),
            ),
            const SizedBox(height: 12),
            const _ClueKey(),
            const SizedBox(height: 12),
            const _ExampleCard(),
          ],
        ),
      ],
    );
  }
}

class _RuleStep extends StatelessWidget {
  const _RuleStep(this.number, this.title, this.body, {required this.color});
  final String number;
  final String title;
  final String body;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 66,
            height: 66,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Color.lerp(color, Colors.black, .3)!,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Text(
              number,
              style: GoogleFonts.fredoka(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.fredoka(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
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
    );
  }
}

class _ClueKey extends StatelessWidget {
  const _ClueKey();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
      decoration: BoxDecoration(
        color: dark ? theme.colorScheme.surfaceContainerHighest : Colors.white,
        border: Border.all(
          color: dark ? theme.colorScheme.outline : const Color(0xFFE5DDC9),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: const [
          Expanded(
            child: _ClueItem('X', Color(0xFF2E9F78), 'Exact', 'Right spot'),
          ),
          Expanded(
            child: _ClueItem('O', Color(0xFFEF7045), 'Present', 'Wrong spot'),
          ),
          Expanded(
            child: _ClueItem('−', Color(0xFFC9C6BC), 'Absent', 'Not in code'),
          ),
        ],
      ),
    );
  }
}

class _ClueItem extends StatelessWidget {
  const _ClueItem(this.mark, this.color, this.title, this.detail);
  final String mark;
  final Color color;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 48,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: Color.lerp(color, Colors.black, .3)!,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Text(
          mark,
          style: GoogleFonts.fredoka(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        title,
        style: GoogleFonts.fredoka(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      Text(
        detail,
        textAlign: TextAlign.center,
        style: GoogleFonts.nunito(
          color: Theme.of(context).brightness == Brightness.dark
              ? Theme.of(context).colorScheme.onSurfaceVariant
              : const Color(0xFF636A65),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _ExampleCard extends StatelessWidget {
  const _ExampleCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark
            ? theme.colorScheme.surfaceContainerHighest
            : const Color(0xFFFFFEFA),
        border: Border.all(
          color: dark ? theme.colorScheme.outline : const Color(0xFFE5DDC9),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'EXAMPLE · SECRET 4235',
            style: _eyebrow(
              dark
                  ? theme.colorScheme.onSurfaceVariant
                  : const Color(0xFF636A65),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (digit, mark) in const [
                ('2', NrMark.present),
                ('1', NrMark.absent),
                ('8', NrMark.absent),
                ('5', NrMark.exact),
              ]) ...[
                Expanded(
                  child: Center(
                    child: NrFeedbackTile(mark: mark, digit: digit, size: 44),
                  ),
                ),
              ],
              Icon(
                Icons.arrow_forward_rounded,
                color: dark
                    ? theme.colorScheme.onSurfaceVariant
                    : const Color(0xFF636A65),
              ),
              const SizedBox(width: 6),
              Text(
                'O − − X',
                style: GoogleFonts.fredoka(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'With secret 4235 and guess 2185, Color Match shows O − − X. Logic Guess shows green 1 (the 5 is in the right spot) and orange 2 (the 2 and 5 are in the code).',
            style: GoogleFonts.nunito(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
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
  fontWeight: FontWeight.w700,
  letterSpacing: 0.8,
  color: color,
);
