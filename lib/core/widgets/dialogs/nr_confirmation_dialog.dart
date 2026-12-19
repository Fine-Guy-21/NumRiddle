import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/theme/numriddle_widgets.dart';

class NrConfirmationDialog extends StatelessWidget {
  const NrConfirmationDialog({
    required this.title,
    required this.content,
    required this.confirmLabel,
    this.cancelLabel = 'Cancel',
    this.confirmIcon,
    this.heightFactor,
    this.mascotLabel = 'NumRiddle mascot',
    this.onConfirmTapDown,
    this.onCloseTapDown,
    super.key,
  });

  final String title;
  final Widget content;
  final String confirmLabel;
  final String? cancelLabel;
  final IconData? confirmIcon;
  final double? heightFactor;
  final String mascotLabel;
  final VoidCallback? onConfirmTapDown;
  final VoidCallback? onCloseTapDown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final edge = dark ? colors.outline : const Color(0xFFE5DDC9);
    final height = heightFactor == null
        ? null
        : MediaQuery.sizeOf(context).height * heightFactor!;
    final verticalSpace = height == null
        ? null
        : MediaQuery.sizeOf(context).height - height;
    final insetPadding = verticalSpace == null
        ? const EdgeInsets.fromLTRB(20, 80, 20, 24)
        : EdgeInsets.fromLTRB(
            20,
            verticalSpace.clamp(0, 80).toDouble(),
            20,
            verticalSpace - verticalSpace.clamp(0, 80).toDouble(),
          );
    final titleWidget = Text(
      title,
      textAlign: TextAlign.center,
      style: GoogleFonts.fredoka(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
    );
    final cancel = cancelLabel;
    final actionRow = Row(
      children: [
        if (cancel != null)
          Expanded(
            child: _ConfirmationDialogButton(
              label: cancel,
              fill: colors.surface,
              edge: edge,
              border: edge,
              foreground: colors.onSurface,
              onTap: () => Navigator.pop(context, false),
            ),
          ),
        if (cancel != null) const SizedBox(width: 12),
        Expanded(
          child: _ConfirmationDialogButton(
            label: confirmLabel,
            fill: const Color(0xFFF0564A),
            edge: const Color(0xFFB23A30),
            foreground: Colors.white,
            icon: confirmIcon,
            onTapDown: onConfirmTapDown,
            onTap: () => Navigator.pop(context, true),
          ),
        ),
      ],
    );
    final Widget cardContents;
    if (height == null) {
      cardContents = SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 68, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            titleWidget,
            const SizedBox(height: 6),
            content,
            const SizedBox(height: 22),
            actionRow,
          ],
        ),
      );
    } else {
      cardContents = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 68),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: titleWidget,
          ),
          const SizedBox(height: 6),
          Expanded(
            child: SingleChildScrollView(
              key: const Key('nr-confirmation-dialog-scroll'),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: content,
            ),
          ),
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            child: actionRow,
          ),
        ],
      );
    }
    final card = Container(
      decoration: BoxDecoration(
        color: dark ? colors.surfaceContainerHighest : const Color(0xFFFFFEFA),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: edge, width: 2),
        boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 5))],
      ),
      child: cardContents,
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: insetPadding,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (height == null)
              card
            else
              SizedBox(
                key: const Key('nr-confirmation-dialog-fixed-height'),
                height: height,
                child: card,
              ),
            Positioned(
              top: -70,
              left: 0,
              right: 0,
              child: Center(
                child: NrMascot(
                  pose: NrPose.wave,
                  size: 128,
                  semanticLabel: mascotLabel,
                ),
              ),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: Semantics(
                button: true,
                label: 'Close',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) => onCloseTapDown?.call(),
                  onTap: () => Navigator.pop(context, false),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: colors.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: edge, width: 2),
                          boxShadow: [
                            BoxShadow(color: edge, offset: const Offset(0, 3)),
                          ],
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 22,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfirmationDialogButton extends StatefulWidget {
  const _ConfirmationDialogButton({
    required this.label,
    required this.fill,
    required this.edge,
    required this.foreground,
    required this.onTap,
    this.onTapDown,
    this.icon,
    this.border,
  });

  final String label;
  final IconData? icon;
  final Color fill;
  final Color edge;
  final Color foreground;
  final Color? border;
  final VoidCallback onTap;
  final VoidCallback? onTapDown;

  @override
  State<_ConfirmationDialogButton> createState() =>
      _ConfirmationDialogButtonState();
}

class _ConfirmationDialogButtonState extends State<_ConfirmationDialogButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final dy = _down ? 3.0 : 0.0;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          setState(() => _down = true);
          widget.onTapDown?.call();
        },
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: AnimatedContainer(
            duration: Duration(milliseconds: reduce ? 0 : 80),
            height: 54,
            transform: Matrix4.translationValues(0, dy, 0),
            decoration: BoxDecoration(
              color: widget.fill,
              borderRadius: BorderRadius.circular(18),
              border: widget.border == null
                  ? null
                  : Border.all(color: widget.border!, width: 2),
              boxShadow: [
                BoxShadow(color: widget.edge, offset: Offset(0, 4 - dy)),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, color: widget.foreground, size: 22),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    widget.label,
                    style: GoogleFonts.fredoka(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: widget.foreground,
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
