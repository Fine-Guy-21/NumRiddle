import 'package:material_ui/material_ui.dart';

import 'numriddle_colors.dart';

/// Custom NumRiddle tab icons, drawn in code (no image or SVG dependency).
enum NrNavIcon { play, howToPlay, stats, settings }

class NrNavIconPainter extends CustomPainter {
  NrNavIconPainter(this.type, this.color);
  final NrNavIcon type;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    RRect rr(double x, double y, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));
    switch (type) {
      case NrNavIcon.play:
        final p = Path()
          ..moveTo(18, 12)
          ..lineTo(36, 24)
          ..lineTo(18, 36)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(
          p,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..strokeJoin = StrokeJoin.round,
        );
      case NrNavIcon.howToPlay:
        canvas.drawCircle(const Offset(24, 20), 11, fill);
        canvas.drawRRect(rr(19, 27, 10, 9, 3), fill);
        canvas.drawRRect(rr(19, 38, 10, 5, 2.5), fill);
      case NrNavIcon.stats:
        canvas.drawRRect(rr(9, 26, 9, 13, 3.5), fill);
        canvas.drawRRect(rr(19.5, 17, 9, 22, 3.5), fill);
        canvas.drawRRect(rr(30, 8, 9, 31, 3.5), fill);
      case NrNavIcon.settings:
        final line = Paint()
          ..color = color.withAlpha(130)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(10, 16), const Offset(38, 16), line);
        canvas.drawLine(const Offset(10, 32), const Offset(38, 32), line);
        canvas.drawCircle(const Offset(19, 16), 6.5, fill);
        canvas.drawCircle(const Offset(31, 32), 6.5, fill);
    }
  }

  @override
  bool shouldRepaint(NrNavIconPainter old) =>
      old.type != type || old.color != color;
}

class NrNavDestination {
  const NrNavDestination(this.icon, this.label);
  final NrNavIcon icon;
  final String label;
}

const nrDefaultDestinations = [
  NrNavDestination(NrNavIcon.play, 'Play'),
  NrNavDestination(NrNavIcon.howToPlay, 'How to play'),
  NrNavDestination(NrNavIcon.stats, 'Stats'),
  NrNavDestination(NrNavIcon.settings, 'Settings'),
];

/// Drop-in replacement for NavigationBar:
/// Scaffold(bottomNavigationBar: NrBottomBar(selectedIndex: i, onSelected: (v) => setState(() => i = v)))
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
    final c = Theme.of(context).extension<NumRiddleColors>()!;
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.outline, width: 1.5)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
            child: Row(
              children: [
                for (var i = 0; i < destinations.length; i++)
                  Expanded(
                    child: _NrNavItem(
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
      ),
    );
  }
}

class _NrNavItem extends StatelessWidget {
  const _NrNavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
    this.onTapDown,
  });
  final NrNavDestination destination;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onTapDown;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<NumRiddleColors>()!;
    final scheme = Theme.of(context).colorScheme;
    final dur = Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 240,
    );
    final start = c.primaryStart;
    final end = c.primaryEnd;
    final edge = selected
        ? Color.lerp(start, Colors.black, .4)!
        : const Color(0xFFC9C8C1);
    final fg = start.computeLuminance() > .35
        ? const Color(0xFF171A18)
        : Colors.white;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: onTapDown == null ? null : (_) => onTapDown!.call(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: selected ? 1.08 : 1,
                duration: dur,
                curve: Curves.easeOutBack,
                child: AnimatedContainer(
                  duration: dur,
                  curve: Curves.easeOutCubic,
                  width: 56,
                  height: 46,
                  transform: Matrix4.translationValues(0, selected ? -3 : 0, 0),
                  decoration: BoxDecoration(
                    gradient: selected
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [start, end],
                          )
                        : const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFFF0EFEA), Color(0xFFDFDED7)],
                          ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(color: edge, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Center(
                    child: CustomPaint(
                      size: const Size(28, 28),
                      painter: NrNavIconPainter(
                        destination.icon,
                        selected ? fg : c.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                  color: selected ? scheme.onSurface : c.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
