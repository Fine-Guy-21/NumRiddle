import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'numriddle_colors.dart';

/// Custom NumRiddle tab icons, drawn in code (no image or SVG dependency).
/// NOTE: `stats` is the Profile tab icon (name kept so nothing else breaks).
enum NrNavIcon { play, howToPlay, stats, settings }

/// Sticker-style icon painter.
/// * inactive: flat [color] + soft [accent], no outline
/// * active:   white [color] + warm [accent] + ink [outline] (sticker cut line)
class NrNavIconPainter extends CustomPainter {
  NrNavIconPainter(this.type, this.color, {this.accent, this.outline});
  final NrNavIcon type;
  final Color color;
  final Color? accent;
  final Color? outline;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    final acc = accent ?? color;

    // Draws a main shape: optional outline underneath, then fill (+ round
    // stroke of the same colour so corners come out soft).
    void shape(Path p, Color c, {double soften = 0}) {
      if (outline != null) {
        canvas.drawPath(
          p,
          Paint()
            ..color = outline!
            ..style = PaintingStyle.stroke
            ..strokeWidth = soften + 3.4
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
      if (soften > 0) {
        canvas.drawPath(
          p,
          Paint()
            ..color = c
            ..style = PaintingStyle.stroke
            ..strokeWidth = soften
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true,
        );
      }
    }

    void detail(Path p, {bool stroke = false, double w = 3.4}) {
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

    switch (type) {
      case NrNavIcon.play:
        shape(
          Path()
            ..moveTo(16, 11)
            ..lineTo(38, 24)
            ..lineTo(16, 37)
            ..close(),
          color,
          soften: 5,
        );
        detail(
          Path()
            ..moveTo(22.5, 18.5)
            ..lineTo(30, 24)
            ..lineTo(22.5, 29.5)
            ..close(),
        );
      case NrNavIcon.howToPlay:
        shape(
          Path()..addOval(
            Rect.fromCircle(center: const Offset(24, 19), radius: 11),
          ),
          color,
        );
        shape(rr(19, 27, 10, 10, 3), color);
        detail(rr(19, 39, 10, 5, 2.5));
        detail(
          Path()..addOval(
            Rect.fromCircle(center: const Offset(19.5, 15.5), radius: 2.2),
          ),
        );
      case NrNavIcon.settings:
        final gear = Path();
        var first = true;
        for (var i = 0; i < 8; i++) {
          final t = i * 45.0;
          for (final s in const [
            (14.8, -17.0),
            (20.8, -9.0),
            (20.8, 9.0),
            (14.8, 17.0),
          ]) {
            final a = (t + s.$2) * math.pi / 180;
            final x = 24 + s.$1 * math.sin(a);
            final y = 24 - s.$1 * math.cos(a);
            if (first) {
              gear.moveTo(x, y);
              first = false;
            } else {
              gear.lineTo(x, y);
            }
          }
        }
        gear.close();
        shape(gear, color, soften: 3);
        detail(
          Path()
            ..addOval(Rect.fromCircle(center: const Offset(24, 24), radius: 6)),
        );
      case NrNavIcon.stats: // Profile
        shape(
          Path()..addOval(
            Rect.fromCircle(center: const Offset(24, 16), radius: 8.6),
          ),
          color,
        );
        shape(
          Path()..addRRect(
            RRect.fromRectAndCorners(
              const Rect.fromLTWH(8, 29, 32, 14),
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: const Radius.circular(5),
              bottomRight: const Radius.circular(5),
            ),
          ),
          color,
        );
        detail(
          Path()
            ..moveTo(19, 35.5)
            ..lineTo(24, 39.5)
            ..lineTo(29, 35.5),
          stroke: true,
        );
    }
  }

  @override
  bool shouldRepaint(NrNavIconPainter old) =>
      old.type != type ||
      old.color != color ||
      old.accent != accent ||
      old.outline != outline;
}

class NrNavDestination {
  const NrNavDestination(this.icon, this.label);
  final NrNavIcon icon;
  final String label;
}

const nrDefaultDestinations = [
  NrNavDestination(NrNavIcon.play, 'Play'),
  NrNavDestination(NrNavIcon.howToPlay, 'How to play'),
  NrNavDestination(NrNavIcon.settings, 'Settings'),
  NrNavDestination(NrNavIcon.stats, 'Profile'),
];

class NrBottomBar extends StatelessWidget {
  const NrBottomBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    this.onTapDown,
    this.destinations = nrDefaultDestinations,
  });
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback? onTapDown;
  final List<NrNavDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inset = MediaQuery.paddingOf(context).bottom;

    const baseHeight = 60.0;

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Half-height container pinned to the bottom
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: baseHeight + inset,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(22),
                ),
              ),
            ),
          ),
          // Stickers on top (this child sets the overall bar height)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
              child: Row(
                children: [
                  for (var i = 0; i < destinations.length; i++)
                    Expanded(
                      child: _NrNavItem(
                        index: i,
                        destination: destinations[i],
                        selected: i == selectedIndex,
                        onTapDown: onTapDown,
                        onTap: () => onSelected(i),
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

class _NrNavItem extends StatelessWidget {
  const _NrNavItem({
    required this.index,
    required this.destination,
    required this.selected,
    required this.onTap,
    this.onTapDown,
  });
  final int index;
  final NrNavDestination destination;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onTapDown;

  /// Resting tilt (degrees) for each sticker, so the row feels hand-placed.
  static const _restTilt = [-4.0, 3.0, -3.0, 4.0];
  static const _ink = Color(0xFF171A18);

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<NumRiddleColors>()!;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final dur = Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 280,
    );

    final tilt = selected ? -7.0 : _restTilt[index % _restTilt.length];
    final border = dark ? const Color(0xFF3A413C) : Colors.white;
    final restFill = dark ? const Color(0xFF262C28) : const Color(0xFFE5DFCF);
    final restIcon = dark ? const Color(0xFF7C847E) : const Color(0xFFADA794);
    final restAccent = dark ? const Color(0xFF4B524D) : const Color(0xFFCFC9B7);
    final labelRest = c.textSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: onTapDown == null ? null : (_) => onTapDown!.call(),
        onTap: onTap,
        child: SizedBox(
          height: 92,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              // Sparkles around the active sticker
              Positioned(
                top: 16,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: selected ? 1 : 0,
                    duration: dur,
                    child: SizedBox(
                      width: 60,
                      height: 60,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: const [
                          Positioned(left: -10, top: -2, child: _Sparkle(12)),
                          Positioned(right: -12, top: -10, child: _Sparkle(16)),
                          Positioned(
                            right: -6,
                            bottom: -4,
                            child: _Sparkle(10),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // The sticker
              Positioned(
                top: 16,
                child: AnimatedSlide(
                  duration: dur,
                  curve: Curves.easeOutBack,
                  offset: Offset(0, selected ? -0.22 : 0),
                  child: AnimatedScale(
                    duration: dur,
                    curve: Curves.easeOutBack,
                    scale: selected ? 1.16 : 1,
                    child: AnimatedRotation(
                      duration: dur,
                      curve: Curves.easeOutBack,
                      turns: tilt / 360,
                      child: AnimatedContainer(
                        duration: dur,
                        curve: Curves.easeOutCubic,
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          gradient: selected
                              ? LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [c.primaryStart, c.primaryEnd],
                                )
                              : LinearGradient(colors: [restFill, restFill]),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: border, width: 4),
                          boxShadow: [
                            BoxShadow(
                              color: selected
                                  ? Color.lerp(
                                      c.primaryStart,
                                      Colors.black,
                                      .45,
                                    )!.withAlpha(110)
                                  : Colors.black.withAlpha(dark ? 90 : 26),
                              offset: Offset(0, selected ? 5 : 3),
                            ),
                            if (selected)
                              BoxShadow(
                                color: Colors.black.withAlpha(46),
                                offset: const Offset(0, 9),
                                blurRadius: 14,
                              ),
                          ],
                        ),
                        child: Center(
                          child: CustomPaint(
                            size: const Size(28, 28),
                            painter: NrNavIconPainter(
                              destination.icon,
                              selected ? Colors.white : restIcon,
                              accent: selected
                                  ? const Color(0xFFFFE3B0)
                                  : restAccent,
                              outline: selected ? _ink : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Label
              Positioned(
                bottom: 2,
                child: AnimatedSwitcher(
                  duration: dur,
                  child: selected
                      ? Transform.rotate(
                          key: const ValueKey('on'),
                          angle: -2 * math.pi / 180,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _ink,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              destination.label,
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFFFE3B0),
                              ),
                            ),
                          ),
                        )
                      : Padding(
                          key: const ValueKey('off'),
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            destination.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: labelRest,
                                ),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sparkle extends StatelessWidget {
  const _Sparkle(this.size);
  final double size;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size, size), painter: _SparklePainter());
}

class _SparklePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Path()
      ..moveTo(w / 2, 0)
      ..quadraticBezierTo(w * .56, h * .44, w, h / 2)
      ..quadraticBezierTo(w * .56, h * .56, w / 2, h)
      ..quadraticBezierTo(w * .44, h * .56, 0, h / 2)
      ..quadraticBezierTo(w * .44, h * .44, w / 2, 0)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..color = const Color(0xFFF5B521)
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
// import 'package:material_ui/material_ui.dart';

// import 'numriddle_colors.dart';

// /// Custom NumRiddle tab icons, drawn in code (no image or SVG dependency).
// enum NrNavIcon { play, howToPlay, stats, settings }

// class NrNavIconPainter extends CustomPainter {
//   NrNavIconPainter(this.type, this.color);
//   final NrNavIcon type;
//   final Color color;

//   @override
//   void paint(Canvas canvas, Size size) {
//     canvas.scale(size.width / 48);
//     final fill = Paint()
//       ..color = color
//       ..style = PaintingStyle.fill
//       ..isAntiAlias = true;
//     RRect rr(double x, double y, double w, double h, double r) =>
//         RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));
//     switch (type) {
//       case NrNavIcon.play:
//         final p = Path()
//           ..moveTo(18, 12)
//           ..lineTo(36, 24)
//           ..lineTo(18, 36)
//           ..close();
//         canvas.drawPath(p, fill);
//         canvas.drawPath(
//           p,
//           Paint()
//             ..color = color
//             ..style = PaintingStyle.stroke
//             ..strokeWidth = 6
//             ..strokeJoin = StrokeJoin.round,
//         );
//       case NrNavIcon.howToPlay:
//         canvas.drawCircle(const Offset(24, 20), 11, fill);
//         canvas.drawRRect(rr(19, 27, 10, 9, 3), fill);
//         canvas.drawRRect(rr(19, 38, 10, 5, 2.5), fill);
//       case NrNavIcon.stats:
//         canvas.drawCircle(const Offset(24, 17), 7.5, fill);
//         // Shoulders / torso (rounded pill base)
//         canvas.drawRRect(
//           RRect.fromRectAndCorners(
//             const Rect.fromLTWH(11, 28, 26, 12),
//             topLeft: const Radius.circular(12),
//             topRight: const Radius.circular(12),
//             bottomLeft: const Radius.circular(5),
//             bottomRight: const Radius.circular(5),
//           ),
//           fill,
//         );
//       case NrNavIcon.settings:
//         final line = Paint()
//           ..color = color.withAlpha(130)
//           ..style = PaintingStyle.stroke
//           ..strokeWidth = 5
//           ..strokeCap = StrokeCap.round;
//         canvas.drawLine(const Offset(10, 16), const Offset(38, 16), line);
//         canvas.drawLine(const Offset(10, 32), const Offset(38, 32), line);
//         canvas.drawCircle(const Offset(19, 16), 6.5, fill);
//         canvas.drawCircle(const Offset(31, 32), 6.5, fill);
//     }
//   }

//   @override
//   bool shouldRepaint(NrNavIconPainter old) =>
//       old.type != type || old.color != color;
// }

// class NrNavDestination {
//   const NrNavDestination(this.icon, this.label);
//   final NrNavIcon icon;
//   final String label;
// }

// const nrDefaultDestinations = [
//   NrNavDestination(NrNavIcon.play, 'Play'),
//   NrNavDestination(NrNavIcon.howToPlay, 'How to play'),
//   NrNavDestination(NrNavIcon.settings, 'Settings'),
//   NrNavDestination(NrNavIcon.stats, 'Profile'),
// ];

// /// Drop-in replacement for NavigationBar:
// /// Scaffold(bottomNavigationBar: NrBottomBar(selectedIndex: i, onSelected: (v) => setState(() => i = v)))
// class NrBottomBar extends StatelessWidget {
//   const NrBottomBar({
//     super.key,
//     required this.selectedIndex,
//     required this.onSelected,
//     this.onTapDown,
//     this.destinations = nrDefaultDestinations,
//   });
//   final int selectedIndex;
//   final ValueChanged<int> onSelected;
//   final VoidCallback? onTapDown;
//   final List<NrNavDestination> destinations;

//   @override
//   Widget build(BuildContext context) {
//     final c = Theme.of(context).extension<NumRiddleColors>()!;
//     return Material(
//       color: Theme.of(context).colorScheme.surface,
//       child: Container(
//         decoration: BoxDecoration(
//           border: Border(top: BorderSide(color: c.outline, width: 1.5)),
//         ),
//         child: SafeArea(
//           top: false,
//           child: Padding(
//             padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
//             child: Row(
//               children: [
//                 for (var i = 0; i < destinations.length; i++)
//                   Expanded(
//                     child: _NrNavItem(
//                       destination: destinations[i],
//                       selected: i == selectedIndex,
//                       onTapDown: onTapDown,
//                       onTap: () => onSelected(i),
//                     ),
//                   ),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }

// class _NrNavItem extends StatelessWidget {
//   const _NrNavItem({
//     required this.destination,
//     required this.selected,
//     required this.onTap,
//     this.onTapDown,
//   });
//   final NrNavDestination destination;
//   final bool selected;
//   final VoidCallback onTap;
//   final VoidCallback? onTapDown;

//   @override
//   Widget build(BuildContext context) {
//     final c = Theme.of(context).extension<NumRiddleColors>()!;
//     final scheme = Theme.of(context).colorScheme;
//     final dur = Duration(
//       milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 240,
//     );
//     final start = c.primaryStart;
//     final end = c.primaryEnd;
//     final edge = selected
//         ? Color.lerp(start, Colors.black, .4)!
//         : const Color(0xFFC9C8C1);
//     final fg = start.computeLuminance() > .35
//         ? const Color(0xFF171A18)
//         : Colors.white;
//     return Semantics(
//       button: true,
//       selected: selected,
//       label: destination.label,
//       excludeSemantics: true,
//       child: GestureDetector(
//         behavior: HitTestBehavior.opaque,
//         onTapDown: onTapDown == null ? null : (_) => onTapDown!.call(),
//         onTap: onTap,
//         child: ConstrainedBox(
//           constraints: const BoxConstraints(minHeight: 64),
//           child: Column(
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               AnimatedScale(
//                 scale: selected ? 1.08 : 1,
//                 duration: dur,
//                 curve: Curves.easeOutBack,
//                 child: AnimatedContainer(
//                   duration: dur,
//                   curve: Curves.easeOutCubic,
//                   width: 56,
//                   height: 46,
//                   transform: Matrix4.translationValues(0, selected ? -3 : 0, 0),
//                   decoration: BoxDecoration(
//                     gradient: selected
//                         ? LinearGradient(
//                             begin: Alignment.topLeft,
//                             end: Alignment.bottomRight,
//                             colors: [start, end],
//                           )
//                         : const LinearGradient(
//                             begin: Alignment.topLeft,
//                             end: Alignment.bottomRight,
//                             colors: [Color(0xFFF0EFEA), Color(0xFFDFDED7)],
//                           ),
//                     borderRadius: BorderRadius.circular(16),
//                     boxShadow: [
//                       BoxShadow(color: edge, offset: const Offset(0, 4)),
//                     ],
//                   ),
//                   child: Center(
//                     child: CustomPaint(
//                       size: const Size(28, 28),
//                       painter: NrNavIconPainter(
//                         destination.icon,
//                         selected ? fg : c.textSecondary,
//                       ),
//                     ),
//                   ),
//                 ),
//               ),
//               const SizedBox(height: 8),
//               Text(
//                 destination.label,
//                 maxLines: 1,
//                 overflow: TextOverflow.ellipsis,
//                 style: Theme.of(context).textTheme.labelSmall?.copyWith(
//                   fontSize: 11,
//                   fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
//                   color: selected ? scheme.onSurface : c.textSecondary,
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }
