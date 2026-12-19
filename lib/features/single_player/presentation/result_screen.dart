import 'dart:math' as math;

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:numriddle/core/theme/numriddle_widgets.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({
    required this.won,
    required this.secret,
    required this.attempts,
    required this.maxAttempts,
    required this.duration,
    required this.tip,
    required this.onMenu,
    required this.onReplay,
    this.onMenuTapDown,
    this.onReplayTapDown,
    super.key,
  });

  final bool won;
  final String secret;
  final int attempts;
  final int maxAttempts;
  final Duration duration;
  final String tip;
  final VoidCallback onMenu;
  final VoidCallback onReplay;
  final VoidCallback? onMenuTapDown;
  final VoidCallback? onReplayTapDown;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _confetti = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _confetti.stop();
      _confetti.value = .45;
    } else if (!_confetti.isAnimating) {
      _confetti.repeat();
    }
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 760;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = widget.won
        ? const Color(0xFF2E9F78)
        : const Color(0xFF7899DC);
    return Scaffold(
      backgroundColor: dark ? colors.surface : const Color(0xFFFBF8F1),
      body: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _ResultDotsPainter()),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.sizeOf(context).height * .53,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: widget.won
                      ? dark
                            ? const [Color(0xFF174636), Color(0x00174636)]
                            : const [Color(0xFFD8F1E0), Color(0x00D8F1E0)]
                      : dark
                      ? const [Color(0xFF28385A), Color(0x0028385A)]
                      : const [Color(0xFFE0E7F7), Color(0x00E0E7F7)],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _confetti,
                builder: (context, _) => CustomPaint(
                  painter: _ConfettiPainter(
                    progress: _confetti.value,
                    won: widget.won,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        22,
                        compact ? 4 : 12,
                        22,
                        16,
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            height: compact ? 190 : 250,
                            child: Center(
                              child: NrMascot(
                                pose: widget.won ? NrPose.win : NrPose.oops,
                                size: compact ? 174 : 232,
                                semanticLabel: widget.won
                                    ? 'NumRiddle mascot celebrating your win'
                                    : 'NumRiddle mascot encouraging another try',
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.won ? 'ROUND COMPLETE' : 'OUT OF ATTEMPTS',
                            style: GoogleFonts.nunito(
                              color: accent,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.4,
                            ),
                          ),
                          const SizedBox(height: 2),
                          SizedBox(
                            width: double.infinity,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.won ? 'Code cracked!' : 'So close!',
                                maxLines: 1,
                                style: GoogleFonts.fredoka(
                                  color: colors.onSurface,
                                  fontSize: 58,
                                  height: 1.08,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.won
                                ? 'Four for four. Nicely deduced.'
                                : 'The hidden code was...',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.nunito(
                              color: colors.onSurfaceVariant,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              for (
                                var index = 0;
                                index < widget.secret.length;
                                index++
                              ) ...[
                                if (index > 0) const SizedBox(width: 10),
                                Expanded(
                                  child: _CodeTile(
                                    digit: widget.secret[index],
                                    won: widget.won,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: _ResultMetric(
                                  label: 'ATTEMPTS',
                                  value:
                                      '${widget.attempts}/${widget.maxAttempts}',
                                  color: const Color(0xFFEF7045),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _ResultMetric(
                                  label: 'TIME',
                                  value: _formatTime(widget.duration.inSeconds),
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                          if (!widget.won) ...[
                            const SizedBox(height: 18),
                            _TipCard(message: widget.tip, color: accent),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 9),
                    child: Row(
                      children: [
                        SizedBox(
                          // width: 88,
                          height: 72,
                          child: NrButton(
                            label: 'Main menu',
                            semanticLabel: 'Return to main menu',
                            icon: Icons.arrow_back_rounded,
                            variant: NrButtonVariant.secondary,
                            height: 72,
                            onTapDown: widget.onMenuTapDown,
                            onPressed: widget.onMenu,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: NrButton(
                            label: widget.won ? 'Play again' : 'Try again',
                            icon: Icons.refresh_rounded,
                            height: 72,
                            onTapDown: widget.onReplayTapDown,
                            onPressed: widget.onReplay,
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
    );
  }
}

class _CodeTile extends StatelessWidget {
  const _CodeTile({required this.digit, required this.won});
  final String digit;
  final bool won;

  @override
  Widget build(BuildContext context) {
    final fill = won ? const Color(0xFF43B985) : const Color(0xFF91ABE0);
    final edge = won ? const Color(0xFF247454) : const Color(0xFF536FAE);
    return Container(
      height: 72,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 6))],
      ),
      child: Text(
        digit,
        style: GoogleFonts.fredoka(
          color: won ? Colors.white : const Color(0xFF15244A),
          fontSize: 37,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ResultMetric extends StatelessWidget {
  const _ResultMetric({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Container(
      height: 82,
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
      decoration: BoxDecoration(
        color: dark ? colors.surfaceContainerHighest : Colors.white,
        border: Border.all(
          color: dark ? colors.outline : const Color(0xFFE5DDC9),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.nunito(
              color: colors.onSurfaceVariant,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.fredoka(
              color: color,
              fontSize: 29,
              height: 1,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard({required this.message, required this.color});
  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? colors.surfaceContainerHighest : Colors.white,
        border: Border.all(
          color: dark ? colors.outline : const Color(0xFFE5DDC9),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: dark
                  ? colors.surfaceContainerLow
                  : const Color(0xFFF3EFE5),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.auto_awesome_rounded, color: color, size: 29),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Tip: $message',
              style: GoogleFonts.nunito(
                color: colors.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultDotsPainter extends CustomPainter {
  const _ResultDotsPainter();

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
  bool shouldRepaint(_ResultDotsPainter oldDelegate) => false;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.progress, required this.won});

  final double progress;
  final bool won;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(won ? 39 : 27);
    final count = won ? 90 : 42;
    final colors = won
        ? const [
            Color(0xFF48BD8A),
            Color(0xFFFF9C55),
            Color(0xFFFFC43A),
            Color(0xFF7899DC),
            Color(0xFFD8478F),
            Color(0xFFFFFEFA),
          ]
        : const [Color(0x667899DC), Color(0x887899DC), Color(0x447899DC)];
    for (var index = 0; index < count; index++) {
      final xStart = random.nextDouble() * size.width;
      final yStart = random.nextDouble();
      final speed = .18 + random.nextDouble() * .52;
      final y = ((yStart + progress * speed) % 1) * size.height;
      final wobble = math.sin(progress * math.pi * 2 + index) * 13;
      final x = (xStart + wobble).clamp(0.0, size.width);
      final width = won
          ? 5 + random.nextDouble() * 8
          : 5 + random.nextDouble() * 5;
      final height = won
          ? 8 + random.nextDouble() * 11
          : 9 + random.nextDouble() * 9;
      final paint = Paint()..color = colors[index % colors.length];
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate((progress * 5 + index) % (math.pi * 2));
      if (won) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: width, height: height),
            Radius.circular(index % 3 == 0 ? 2 : 0),
          ),
          paint,
        );
      } else {
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: width, height: height),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.won != won;
}

String _formatTime(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
