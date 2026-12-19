import 'dart:math' as math;

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/theme/numriddle_colors.dart';

bool _reduceMotion() => WidgetsBinding
    .instance
    .platformDispatcher
    .accessibilityFeatures
    .disableAnimations;

// ---------------------------------------------------------------- Buttons
enum NrButtonVariant { primary, success, secondary }

/// Tactile 3D button. primary = orange→amber (Check code, Play),
/// success = green (Play again), secondary = raised (keypad keys, Done).
/// Keypad: NrButton(label: '5', mono: true, variant: NrButtonVariant.secondary, height: 52)
/// Backspace: NrButton(label: '', icon: Icons.backspace_outlined, semanticLabel: 'Delete', ...)
class NrButton extends StatefulWidget {
  const NrButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = NrButtonVariant.primary,
    this.expand = true,
    this.mono = false,
    this.height = 56,
    this.semanticLabel,
    this.onTapDown,
  });
  final String label;
  final String? semanticLabel;
  final VoidCallback? onPressed;
  final IconData? icon;
  final NrButtonVariant variant;
  final bool expand, mono;
  final double height;
  final VoidCallback? onTapDown;

  @override
  State<NrButton> createState() => _NrButtonState();
}

class _NrButtonState extends State<NrButton> {
  bool _down = false;
  static const _depth = 4.0;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<NumRiddleColors>()!;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final enabled = widget.onPressed != null;
    Gradient? gradient;
    Color fill = c.raised, fg = onSurface, edge = c.outline;
    if (enabled) {
      switch (widget.variant) {
        case NrButtonVariant.primary:
          gradient = LinearGradient(colors: [c.primaryStart, c.primaryEnd]);
          fg = const Color(0xFF171A18);
          edge = Color.lerp(c.primaryStart, Colors.black, .35)!;
        case NrButtonVariant.success:
          fill = c.exact;
          fg = c.onExact;
          edge = Color.lerp(c.exact, Colors.black, .35)!;
        case NrButtonVariant.secondary:
          break;
      }
    } else {
      fg = c.textSecondary;
    }
    final dy = _down && enabled ? _depth - 1 : 0.0;
    final style = TextStyle(
      color: fg,
      fontSize: widget.mono ? 22 : 16,
      fontWeight: FontWeight.w700,
      fontFamily: GoogleFonts.fredoka().fontFamily,
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTapDown != null
            ? (_) {
                if (enabled) setState(() => _down = true);
                widget.onTapDown!.call();
              }
            : enabled
            ? (_) => setState(() => _down = true)
            : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTap: widget.onPressed,
        child: Padding(
          padding: const EdgeInsets.only(bottom: _depth),
          child: AnimatedContainer(
            duration: Duration(milliseconds: _reduceMotion() ? 0 : 80),
            height: widget.height,
            transform: Matrix4.translationValues(0, dy, 0),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              gradient: gradient,
              color: gradient == null ? fill : null,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(color: edge, offset: Offset(0, _depth - dy)),
              ],
            ),
            child: Row(
              mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) Icon(widget.icon, color: fg, size: 22),
                if (widget.icon != null && widget.label.isNotEmpty)
                  const SizedBox(width: 8),
                if (widget.label.isNotEmpty) Text(widget.label, style: style),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------- Feedback tile
enum NrMark { empty, exact, present, absent }

/// One clue/guess tile. No glyphs: each state differs in color AND form:
/// exact = solid, raised 3D tile; present = hollow ring; absent = flat, muted.
/// Flips when [mark] changes; stagger with [revealDelay] per tile.
class NrFeedbackTile extends StatefulWidget {
  const NrFeedbackTile({
    super.key,
    required this.mark,
    this.digit,
    this.size = 56,
    this.revealDelay = Duration.zero,
  });
  final NrMark mark;
  final String? digit;
  final double size;
  final Duration revealDelay;

  @override
  State<NrFeedbackTile> createState() => _NrFeedbackTileState();
}

class _NrFeedbackTileState extends State<NrFeedbackTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  NrMark _prev = NrMark.empty;

  @override
  void initState() {
    super.initState();
    _play();
  }

  @override
  void didUpdateWidget(NrFeedbackTile old) {
    super.didUpdateWidget(old);
    if (old.mark != widget.mark) {
      _prev = old.mark;
      _play();
    }
  }

  Future<void> _play() async {
    if (_reduceMotion() || widget.mark == NrMark.empty) {
      _ctl.value = 1;
      return;
    }
    _ctl.value = 0;
    if (widget.revealDelay > Duration.zero) {
      await Future.delayed(widget.revealDelay);
    }
    if (mounted) _ctl.forward();
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  static const _labels = {
    NrMark.empty: 'not checked',
    NrMark.exact: 'correct position',
    NrMark.present: 'in code, wrong position',
    NrMark.absent: 'not in code',
  };

  Widget _face(NrMark m, NumRiddleColors c, Color onSurface) {
    Color fill = c.raised, fg = onSurface;
    Border border = Border.all(color: c.outline, width: 2);
    switch (m) {
      case NrMark.exact:
        fill = c.exact;
        fg = c.onExact;
        border = Border.all(color: c.exact, width: 3);
      case NrMark.present:
        fill = c.present;
        fg = c.onPresent;
        border = Border.all(color: c.present, width: 3);
      case NrMark.absent:
        fill = c.absent;
        fg = c.onAbsent;
        border = Border.all(color: c.absent, width: 3);
      case NrMark.empty:
        break;
    }
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: fill,
        border: border,
        borderRadius: BorderRadius.circular(widget.size * .26),
        boxShadow: m == NrMark.exact
            ? [
                BoxShadow(
                  color: Color.lerp(c.exact, Colors.black, .35)!,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.digit != null)
            Text(
              widget.digit!,
              style: TextStyle(
                fontFamily: GoogleFonts.fredoka().fontFamily,
                fontWeight: FontWeight.w700,
                fontSize: widget.size * .44,
                color: fg,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<NumRiddleColors>()!;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Semantics(
      label: '${widget.digit ?? 'empty'}, ${_labels[widget.mark]}',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _ctl,
        builder: (_, _) {
          final t = _ctl.value;
          final showNew = t >= .5;
          final angle = showNew ? (t - 1) * math.pi : t * math.pi;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .002)
              ..rotateX(angle),
            child: _face(showNew ? widget.mark : _prev, c, onSurface),
          );
        },
      ),
    );
  }
}

// ----------------------------------------------------------------- Mascot
enum NrPose { wave, think, run, win, oops }

/// The NumRiddle mascot. Needs assets/mascot/*.png in pubspec.
/// wave = splash/home, think = how to play, run = loading, win = round won, oops = round lost.
class NrMascot extends StatefulWidget {
  const NrMascot({
    super.key,
    required this.pose,
    this.size = 160,
    this.animate = true,
    this.semanticLabel,
  });
  final NrPose pose;
  final double size;
  final bool animate;
  final String? semanticLabel;

  @override
  State<NrMascot> createState() => _NrMascotState();
}

class _NrMascotState extends State<NrMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(NrMascot old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final still = !widget.animate || MediaQuery.disableAnimationsOf(context);
    if (still) {
      _ctl.stop();
      _ctl.value = 0;
    } else if (!_ctl.isAnimating) {
      _ctl.repeat();
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return Semantics(
      label: widget.semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          width: s,
          height: s,
          child: AnimatedBuilder(
            animation: _ctl,
            builder: (_, _) {
              final w = math.sin(_ctl.value * 2 * math.pi);
              double dy = 0, rot = 0, sx = 1, sy = 1, hop = 0;
              switch (widget.pose) {
                case NrPose.run:
                  hop = math.sin(_ctl.value * 4 * math.pi).abs();
                  dy = -hop * s * .10;
                  sx = 1 + .05 * (1 - hop);
                  sy = 1 - .05 * (1 - hop);
                case NrPose.win:
                  hop = w.abs();
                  dy = -hop * s * .14;
                  rot = w * .06;
                  sx = 1 + .05 * (1 - hop);
                  sy = 1 - .05 * (1 - hop);
                case NrPose.think:
                  rot = w * .05;
                  dy = -w * s * .01;
                case NrPose.oops:
                  rot = w * .035;
                  dy = math.cos(_ctl.value * 2 * math.pi) * s * .008;
                case NrPose.wave:
                  dy = -(w + 1) / 2 * s * .03;
                  rot = w * .02;
              }
              final shadowW = s * .5 * (1 - .3 * hop);
              return Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Positioned(
                    bottom: s * .10,
                    child: Container(
                      width: shadowW,
                      height: s * .05,
                      decoration: BoxDecoration(
                        color: Colors.black.withAlpha((50 - 20 * hop).round()),
                        borderRadius: BorderRadius.all(
                          Radius.elliptical(shadowW / 2, s * .025),
                        ),
                      ),
                    ),
                  ),
                  Transform.translate(
                    offset: Offset(0, dy),
                    child: Transform.rotate(
                      angle: rot,
                      alignment: Alignment.bottomCenter,
                      child: Transform.scale(
                        scaleX: sx,
                        scaleY: sy,
                        alignment: Alignment.bottomCenter,
                        child: Image.asset(
                          'assets/mascot/mascot_${widget.pose.name}.png',
                          width: s,
                          height: s,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- Loader
/// Mascot hops with squash-and-stretch while four slot tiles fill in sequence.
class NrLoader extends StatefulWidget {
  const NrLoader({super.key, this.size = 160, this.message});
  final double size;
  final String? message;

  @override
  State<NrLoader> createState() => _NrLoaderState();
}

class _NrLoaderState extends State<NrLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctl.value = 1;
      _ctl.stop();
    } else if (!_ctl.isAnimating) {
      _ctl.repeat();
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<NumRiddleColors>()!;
    final colors = [c.primaryEnd, c.present, c.exact, c.info];
    return Semantics(
      label: widget.message ?? 'Loading',
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: NrMascot(pose: NrPose.run, size: widget.size),
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: AnimatedBuilder(
              animation: _ctl,
              builder: (_, _) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 4; i++)
                    Container(
                      width: 22,
                      height: 22,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: _ctl.value * 4 > i ? colors[i] : c.raised,
                        border: Border.all(
                          color: _ctl.value * 4 > i ? colors[i] : c.outline,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (widget.message != null) ...[
            const SizedBox(height: 12),
            Text(
              widget.message!,
              style: TextStyle(
                color: c.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
