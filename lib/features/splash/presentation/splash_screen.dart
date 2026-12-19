import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/theme/numriddle_widgets.dart';
import 'package:numriddle/features/auth/application/session_controller.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  static const _duration = Duration(milliseconds: 2800);
  Timer? _finishTimer;
  Timer? _progressTimer;
  int _activeSegment = 0;

  @override
  void initState() {
    super.initState();
    _finishTimer = Timer(_duration, () {
      ref.read(sessionControllerProvider.notifier).markSplashComplete();
    });
    _progressTimer = Timer.periodic(const Duration(milliseconds: 420), (_) {
      if (mounted) {
        setState(() => _activeSegment = (_activeSegment + 1) % 4);
      }
    });
  }

  @override
  void dispose() {
    _finishTimer?.cancel();
    _progressTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFF222846),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
    child: Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF171A18), Color(0xFF202543)],
            stops: [0.18, 1],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const CustomPaint(painter: _SplashBackdropPainter()),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final logoSize = (constraints.maxWidth * .12).clamp(
                    36.0,
                    48.0,
                  );
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        Expanded(
                          flex: 6,
                          child: Center(
                            child: LayoutBuilder(
                              builder: (context, visualConstraints) {
                                final diameter = math.min(
                                  visualConstraints.maxWidth,
                                  visualConstraints.maxHeight,
                                );
                                return SizedBox(
                                  width: diameter,
                                  height: diameter,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      const CustomPaint(
                                        size: Size.infinite,
                                        painter: _SplashOrbitPainter(),
                                      ),
                                      NrMascot(
                                        pose: NrPose.wave,
                                        size: diameter * .66,
                                        semanticLabel:
                                            'NumRiddle mascot waving',
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(
                                text: 'Num',
                                style: TextStyle(color: Color(0xFFFBF8F1)),
                              ),
                              const TextSpan(
                                text: 'Riddle',
                                style: TextStyle(color: Color(0xFFFFB15C)),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.fredoka(
                            fontSize: logoSize,
                            height: 1,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 17),
                        Text(
                          'CODEBREAKER ARCADE',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.nunito(
                            color: const Color(0xFFB7BCD4),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 3.2,
                          ),
                        ),
                        const SizedBox(height: 48),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(4, (index) {
                            const colors = [
                              Color(0xFFFFB15C),
                              Color(0xFFFF8548),
                              Color(0xFF4CC38A),
                              Color(0xFF3B405D),
                            ];
                            final active = index == _activeSegment;
                            return AnimatedContainer(
                              duration: Duration(
                                milliseconds:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? 0
                                    : 240,
                              ),
                              width: 44,
                              height: 16,
                              margin: EdgeInsets.only(
                                right: index == 3 ? 0 : 11,
                              ),
                              decoration: BoxDecoration(
                                color: colors[index],
                                borderRadius: BorderRadius.circular(7),
                                boxShadow: active
                                    ? [
                                        BoxShadow(
                                          color: colors[index].withAlpha(120),
                                          blurRadius: 18,
                                          spreadRadius: 2,
                                        ),
                                      ]
                                    : null,
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'LOADING PUZZLE',
                          style: GoogleFonts.nunito(
                            color: const Color(0xFF858BAA),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 3.5,
                          ),
                        ),
                        const Spacer(flex: 1),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'VERSION 1.0',
                            style: GoogleFonts.nunito(
                              color: const Color(0xFF737A9C),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SplashBackdropPainter extends CustomPainter {
  const _SplashBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * .5, size.height * .405);
    final radius = math.min(size.width * .54, size.height * .32);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(center, radius, [
          const Color(0x55F0783E),
          const Color(0x00202143),
        ]),
    );

    final outerRadius = size.width * .43;
    final ringPaint = Paint()
      ..color = const Color(0x243D332B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, outerRadius, ringPaint);

    final dashedPaint = Paint()
      ..color = const Color(0x554F4438)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final dashedPath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: outerRadius * .78));
    for (final metric in dashedPath.computeMetrics()) {
      for (double distance = 0; distance < metric.length; distance += 14) {
        canvas.drawPath(
          metric.extractPath(distance, math.min(distance + 7, metric.length)),
          dashedPaint,
        );
      }
    }

    _drawNumber(
      canvas,
      '8',
      Offset(size.width * .52, size.height * .055),
      37,
      0,
    );
    _drawNumber(
      canvas,
      '7',
      Offset(size.width * .08, size.height * .14),
      63,
      -.25,
    );
    _drawNumber(
      canvas,
      '3',
      Offset(size.width * .79, size.height * .13),
      48,
      .17,
    );
    _drawNumber(
      canvas,
      '2',
      Offset(size.width * .85, size.height * .42),
      52,
      -.1,
    );
    _drawNumber(
      canvas,
      '5',
      Offset(size.width * .04, size.height * .49),
      50,
      .15,
    );
    _drawNumber(
      canvas,
      '9',
      Offset(size.width * .14, size.height * .72),
      70,
      .1,
    );
    _drawNumber(
      canvas,
      '1',
      Offset(size.width * .84, size.height * .67),
      64,
      -.18,
    );
    _drawNumber(
      canvas,
      '3',
      Offset(size.width * .1, size.height * .85),
      54,
      -.1,
    );
    _drawNumber(
      canvas,
      '4',
      Offset(size.width * .65, size.height * .87),
      50,
      -.2,
    );
    _drawNumber(
      canvas,
      '6',
      Offset(size.width * .34, size.height * .91),
      46,
      .1,
    );

    _drawTile(
      canvas,
      Offset(size.width * .87, size.height * .22),
      18,
      0xA65E3D,
    );
    _drawTile(
      canvas,
      Offset(size.width * .15, size.height * .29),
      14,
      0xA87943,
    );
    _drawTile(
      canvas,
      Offset(size.width * .08, size.height * .41),
      19,
      0xA95838,
    );
    _drawTile(canvas, Offset(size.width * .9, size.height * .55), 17, 0x997D4A);
    _drawTile(
      canvas,
      Offset(size.width * .17, size.height * .67),
      11,
      0x667BAE,
    );
    _drawTile(
      canvas,
      Offset(size.width * .87, size.height * .72),
      20,
      0x9951A17D,
    );
  }

  void _drawNumber(
    Canvas canvas,
    String text,
    Offset center,
    double size,
    double angle,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: const Color(0x21FFB15C),
          fontSize: size,
          fontWeight: FontWeight.w900,
          fontFamily: GoogleFonts.fredoka().fontFamily,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
  }

  void _drawTile(Canvas canvas, Offset center, double size, int color) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-.25);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: size, height: size),
        Radius.circular(size * .28),
      ),
      Paint()..color = Color(color),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SplashBackdropPainter oldDelegate) => false;
}

class _SplashOrbitPainter extends CustomPainter {
  const _SplashOrbitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      math.min(size.width, size.height) * .49,
      Paint()
        ..color = const Color(0x425D4835)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_SplashOrbitPainter oldDelegate) => false;
}
