import 'package:material_ui/material_ui.dart';

import 'dart:math' as math;

/// Sticker-style icons for the three game modes, drawn in code.
enum NrModeIcon { logic, color, friends, createRoom, joinRoom }

class NrModeIconPainter extends CustomPainter {
  NrModeIconPainter(this.type, this.color, {this.accent, this.outline});
  final NrModeIcon type;
  final Color color;
  final Color? accent;
  final Color? outline;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    final acc = accent ?? color;

    // Main shape: dark sticker cut line underneath, then the fill.
    void shape(Path p, Color c) {
      if (outline != null) {
        canvas.drawPath(
          p,
          Paint()
            ..color = outline!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.4
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round
            ..isAntiAlias = true,
        );
      }
      canvas.drawPath(
        p,
        Paint()
          ..color = c
          ..isAntiAlias = true,
      );
    }

    void detail(Path p, {bool stroke = false, double w = 3}) {
      canvas.drawPath(
        p,
        Paint()
          ..color = acc
          ..style = stroke ? PaintingStyle.stroke : PaintingStyle.fill
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true,
      );
    }

    Path rr(double x, double y, double w, double h, double r) => Path()
      ..addRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      );

    Path ring(double x, double y, double s, double r, double t) => Path.combine(
      PathOperation.difference,
      rr(x, y, s, s, r),
      rr(x + t, y + t, s - 2 * t, s - 2 * t, r - t * .6),
    );

    Path person(
      double cx,
      double headY,
      double headR,
      double bodyX,
      double bodyY,
      double bodyW,
      double bodyH,
    ) {
      return Path()
        ..addOval(Rect.fromCircle(center: Offset(cx, headY), radius: headR))
        ..addRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(bodyX, bodyY, bodyW, bodyH),
            topLeft: Radius.circular(bodyW / 2),
            topRight: Radius.circular(bodyW / 2),
            bottomLeft: const Radius.circular(4),
            bottomRight: const Radius.circular(4),
          ),
        );
    }

    switch (type) {
      case NrModeIcon.logic: // lightbulb with three rays
        shape(
          Path()..addOval(
            Rect.fromCircle(center: const Offset(24, 20), radius: 11),
          ),
          color,
        );
        shape(rr(19, 28, 10, 10, 3), color);
        detail(rr(19, 40, 10, 5, 2.5));
        detail(
          Path()..addOval(
            Rect.fromCircle(center: const Offset(19.5, 16.5), radius: 2.2),
          ),
        );
        detail(
          Path()
            ..moveTo(24, 5.5)
            ..lineTo(24, 2.5)
            ..moveTo(13.7, 9.7)
            ..lineTo(11.6, 7.6)
            ..moveTo(34.3, 9.7)
            ..lineTo(36.4, 7.6),
          stroke: true,
        );
      case NrModeIcon.color: // four slots: solid, ring, accent, solid
        shape(rr(7.5, 7.5, 15, 15, 5), color);
        shape(ring(25.5, 7.5, 15, 5, 4.2), color);
        shape(rr(7.5, 25.5, 15, 15, 5), acc);
        shape(rr(25.5, 25.5, 15, 15, 5), color);
      case NrModeIcon.createRoom: // door with a plus badge
        shape(rr(8, 6, 24, 36, 6), color);
        detail(rr(12.5, 11, 15, 10, 3)); // upper door panel
        detail(
          Path()..addOval(
            Rect.fromCircle(center: const Offset(27, 31), radius: 2.2),
          ),
        ); // door knob
        shape(
          Path()..addOval(
            Rect.fromCircle(center: const Offset(36, 12), radius: 8.5),
          ),
          acc,
        ); // badge
        canvas.drawPath(
          Path()
            ..moveTo(36, 8)
            ..lineTo(36, 16)
            ..moveTo(32, 12)
            ..lineTo(40, 12),
          Paint()
            ..color = outline ?? color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2
            ..strokeCap = StrokeCap.round
            ..isAntiAlias = true,
        ); // plus
      case NrModeIcon.joinRoom: // key
        final bow = Path.combine(
          PathOperation.difference,
          Path()..addOval(
            Rect.fromCircle(center: const Offset(13, 24), radius: 9.5),
          ),
          Path()
            ..addOval(Rect.fromCircle(center: const Offset(13, 24), radius: 4)),
        );
        var keyPath = Path.combine(
          PathOperation.union,
          bow,
          rr(19, 21.2, 23, 5.6, 2.8),
        );
        keyPath = Path.combine(
          PathOperation.union,
          keyPath,
          rr(31, 25, 4.4, 8, 1.8),
        );
        keyPath = Path.combine(
          PathOperation.union,
          keyPath,
          rr(38, 25, 4.4, 6, 1.8),
        );
        canvas.save();
        canvas.translate(22.95, 24);
        canvas.rotate(math.pi); // 180 degrees
        canvas.translate(-22.95, -24);

        shape(keyPath, color);
        detail(rr(23, 22.6, 8, 2.8, 1.4));
        canvas.restore();
      case NrModeIcon.friends: // two stickers: one behind, one in front
        shape(person(31.5, 14, 6.5, 21, 24, 21, 12), acc);
        shape(person(18, 19, 8, 5, 31, 26, 13), color);
    }
  }

  @override
  bool shouldRepaint(NrModeIconPainter old) =>
      old.type != type ||
      old.color != color ||
      old.accent != accent ||
      old.outline != outline;
}

/// The tilted sticker tile that holds the icon. Pops when [active].
class NrModeSticker extends StatelessWidget {
  const NrModeSticker({
    super.key,
    required this.icon,
    required this.color,
    this.size = 68,
    this.tilt = -4,
    this.active = false,
    this.child,
  });

  final NrModeIcon icon;
  final Color color;
  final double size;

  /// Resting tilt in degrees, so the cards feel hand-placed.
  final double tilt;

  /// True while the card is pressed.
  final bool active;

  /// Replaces the icon (for example a loading spinner).
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final dur = Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 240,
    );
    return SizedBox(
      width: size,
      height: size,
      child: AnimatedScale(
        duration: dur,
        curve: Curves.easeOutBack,
        scale: active ? 1.1 : 1,
        child: AnimatedRotation(
          duration: dur,
          curve: Curves.easeOutBack,
          turns: (active ? -8.0 : tilt) / 360,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [color, Color.lerp(color, Colors.black, .16)!],
              ),
              borderRadius: BorderRadius.circular(size * .3),
              border: Border.all(
                color: dark ? const Color(0xFF3A413C) : Colors.white,
                width: 4,
              ),
              boxShadow: [
                BoxShadow(
                  color: Color.lerp(color, Colors.black, .45)!.withAlpha(140),
                  offset: const Offset(0, 4),
                ),
                BoxShadow(
                  color: Colors.black.withAlpha(40),
                  offset: const Offset(0, 8),
                  blurRadius: 12,
                ),
              ],
            ),
            child: Center(
              child:
                  child ??
                  CustomPaint(
                    size: Size.square(size * .58),
                    painter: NrModeIconPainter(
                      icon,
                      Colors.white,
                      accent: const Color(0xFFFFE3B0),
                      outline: const Color(0xFF171A18),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}
