import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/theme/numriddle_widgets.dart';

/// The choice a user makes in [NrAccountDataDialog].
enum AccountDataChoice { merge, useAccount, keepLocal }

const _dlgBlue = Color(0xFF4F6FE8);
const _dlgGreen = Color(0xFF2E9F78);
const _dlgEdge = Color(0xFFE5DDC9);

/// Dialog shown when a user signs in with a provider and already has local
/// game history. Returns the chosen [AccountDataChoice] or `null` when the
/// user closes it without deciding.
class NrAccountDataDialog extends StatelessWidget {
  const NrAccountDataDialog({
    required this.providerName,
    required this.localCount,
    required this.accountCount,
    super.key,
  });

  final String providerName;
  final int localCount;
  final int accountCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final edge = dark ? colors.outline : _dlgEdge;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.fromLTRB(20, 80, 20, 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              decoration: BoxDecoration(
                color: dark
                    ? colors.surfaceContainerHighest
                    : const Color(0xFFFFFEFA),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: edge, width: 2),
                boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 5))],
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 68, 20, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Choose game history',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.fredoka(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pick what happens to your rounds when you link $providerName.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.nunito(
                        fontSize: 13.5,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _CountChip(
                            icon: Icons.phone_android_rounded,
                            label: 'THIS DEVICE',
                            count: localCount,
                            color: _dlgBlue,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CountChip(
                            icon: Icons.cloud_done_rounded,
                            label: providerName.toUpperCase(),
                            count: accountCount,
                            color: _dlgGreen,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _ChoiceCard(
                      primary: true,
                      tag: 'RECOMMENDED',
                      icon: Icons.merge_rounded,
                      accent: const Color(0xFFED713E),
                      title: 'Link local rounds',
                      description:
                          'Upload local rounds and combine both histories.',
                      onTap: () =>
                          Navigator.pop(context, AccountDataChoice.merge),
                    ),
                    const SizedBox(height: 10),
                    _ChoiceCard(
                      icon: Icons.cloud_download_rounded,
                      accent: _dlgBlue,
                      title: 'Use connected account',
                      description: 'Replace this device’s history with the account’s rounds.',
                      onTap: () =>
                          Navigator.pop(context, AccountDataChoice.useAccount),
                    ),
                    const SizedBox(height: 10),
                    _ChoiceCard(
                      icon: Icons.link_off_rounded,
                      accent: colors.onSurfaceVariant,
                      title: 'Keep local, unlinked',
                      description: 'Keep this device’s history separate from the account.',
                      onTap: () =>
                          Navigator.pop(context, AccountDataChoice.keepLocal),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: -70,
              left: 0,
              right: 0,
              child: Center(
                child: NrMascot(
                  pose: NrPose.think,
                  size: 128,
                  semanticLabel: 'NumRiddle mascot thinking',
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
                  onTap: () => Navigator.pop(context),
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

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.icon,
    required this.label,
    required this.count,
    required this.color,
  });

  final IconData icon;
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withAlpha(90), width: 2),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white, size: 19),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.nunito(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .4,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  '$count ${count == 1 ? 'round' : 'rounds'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.fredoka(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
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

class _ChoiceCard extends StatefulWidget {
  const _ChoiceCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.description,
    required this.onTap,
    this.primary = false,
    this.tag,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String description;
  final VoidCallback onTap;
  final bool primary;
  final String? tag;

  @override
  State<_ChoiceCard> createState() => _ChoiceCardState();
}

class _ChoiceCardState extends State<_ChoiceCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final primary = widget.primary;
    final border = dark ? colors.outline : _dlgEdge;
    final fg = primary ? const Color(0xFF171A18) : colors.onSurface;
    final sub = primary ? const Color(0xCC171A18) : colors.onSurfaceVariant;
    final edge = primary ? const Color(0xFFA9471F) : border;
    final dy = _down ? 3.0 : 0.0;

    return Semantics(
      button: true,
      label: '${widget.title}. ${widget.description}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: AnimatedContainer(
            duration: Duration(milliseconds: reduce ? 0 : 80),
            transform: Matrix4.translationValues(0, dy, 0),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: primary
                  ? const LinearGradient(
                      colors: [Color(0xFFED713E), Color(0xFFFFB15C)],
                    )
                  : null,
              color: primary ? null : colors.surface,
              borderRadius: BorderRadius.circular(22),
              border: primary ? null : Border.all(color: border, width: 2),
              boxShadow: [BoxShadow(color: edge, offset: Offset(0, 4 - dy))],
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: primary ? const Color(0x40FFFFFF) : widget.accent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    widget.icon,
                    size: 25,
                    color: primary ? const Color(0xFF171A18) : Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            widget.title,
                            style: GoogleFonts.fredoka(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: fg,
                            ),
                          ),
                          if (widget.tag != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF171A18),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                widget.tag!,
                                style: GoogleFonts.nunito(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: .4,
                                  color: const Color(0xFFFFC27A),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.description,
                        style: GoogleFonts.nunito(
                          fontSize: 12.5,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          color: sub,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, color: fg, size: 26),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
