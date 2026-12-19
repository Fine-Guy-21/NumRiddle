import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/router/route_names.dart';
import 'package:numriddle/core/theme/numriddle_colors.dart';
import 'package:numriddle/core/theme/numriddle_widgets.dart';
import 'package:numriddle/core/widgets/error_snackbar.dart';
import 'package:numriddle/data/repositories/match_repository_impl.dart';
import 'package:numriddle/domain/entities/feedback_mode.dart';
import 'package:numriddle/features/auth/application/session_controller.dart';

const _edge = Color(0xFFE5DDC9);
const _amber = Color(0xFFFFB15C);
const _amberDeep = Color(0xFFED713E);

class MultiplayerScreen extends ConsumerStatefulWidget {
  static const routeName = RouteNames.multiplayer;
  const MultiplayerScreen({super.key});

  @override
  ConsumerState<MultiplayerScreen> createState() => _MultiplayerScreenState();
}

class _MultiplayerScreenState extends ConsumerState<MultiplayerScreen> {
  final _roomCode = TextEditingController();
  bool _creating = false;
  bool _joining = false;

  @override
  void dispose() {
    _roomCode.dispose();
    super.dispose();
  }

  Future<void> _createRoom() async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      final room = await ref
          .read(matchRepositoryProvider)
          .createRoom(mode: FeedbackMode.logicGuess);
      if (!mounted) return;
      await context.push(
        RouteNames.duelPathFor(room.matchId, seat: 0, roomCode: room.roomCode),
      );
    } on Object catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _joinRoom() async {
    final code = _roomCode.text.trim();
    if (code.length != 6 || _joining) return;
    setState(() => _joining = true);
    try {
      final matchId = await ref.read(matchRepositoryProvider).joinRoom(code);
      if (!mounted) return;
      await context.push(RouteNames.duelPathFor(matchId, seat: 1));
    } on Object catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider);
    if (!session.isAccountMode) {
      return const _AccountRequiredView();
    }

    final colors = Theme.of(context).colorScheme;
    final busy = _creating || _joining;

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _LobbyGridPainter()),
          ),
          SafeArea(
            child: Column(
              children: [
                _topBar(context),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
                    children: [
                      const _DuelHero(),
                      const SizedBox(height: 22),
                      Text(
                        'CREATE A ROOM',
                        style: _eyebrow(colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 10),
                      _CreateCard(
                        loading: _creating,
                        disabled: busy,
                        onTap: _createRoom,
                      ),
                      const SizedBox(height: 16),
                      _OrDivider(),
                      const SizedBox(height: 16),
                      Text(
                        'JOIN A ROOM',
                        style: _eyebrow(colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 10),
                      _JoinCard(
                        controller: _roomCode,
                        loading: _joining,
                        disabled: busy,
                        onChanged: () => setState(() {}),
                        onTap: _joinRoom,
                      ),
                      const SizedBox(height: 18),
                      _InfoNote(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
    child: Row(
      children: [
        NrButton(
          label: '',
          semanticLabel: 'Back to home',
          icon: Icons.arrow_back_rounded,
          variant: NrButtonVariant.secondary,
          expand: false,
          height: 44,
          onPressed: () => context.pop(),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'CODE DUEL',
            style: GoogleFonts.nunito(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    ),
  );
}

// ------------------------------------------------------------- account gate
class _AccountRequiredView extends StatelessWidget {
  const _AccountRequiredView();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const NrMascot(
                  pose: NrPose.think,
                  size: 160,
                  semanticLabel: 'NumRiddle mascot thinking',
                ),
                const SizedBox(height: 18),
                Text(
                  'Account needed',
                  style: GoogleFonts.fredoka(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Connect with Google to play online duels.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.nunito(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 22),
                NrButton(
                  label: 'Go to settings',
                  icon: Icons.settings_rounded,
                  onPressed: () => context.go(RouteNames.settingsPath),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ hero
class _DuelHero extends StatelessWidget {
  const _DuelHero();

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<NumRiddleColors>()!;
    return Container(
      height: 210,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF171B20), Color(0xFF222436), Color(0xFF3A2B5F)],
        ),
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(color: Color(0x55373531), offset: Offset(0, 7)),
        ],
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _HeroGridPainter()),
          ),
          Positioned(
            right: -8,
            bottom: -6,
            child: NrMascot(
              pose: NrPose.think,
              size: 168,
              semanticLabel: 'NumRiddle mascot thinking about a duel',
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            child: SizedBox(
              width: 220,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: c.multiplayer.withValues(alpha: 0.32),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Text(
                      'CODE DUEL',
                      style: GoogleFonts.nunito(
                        color: _amber,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text.rich(
                    const TextSpan(
                      children: [
                        TextSpan(
                          text: 'Two codemakers.\n',
                          style: TextStyle(color: Color(0xFFFBF8F1)),
                        ),
                        TextSpan(
                          text: 'One winner.',
                          style: TextStyle(color: _amber),
                        ),
                      ],
                    ),
                    style: GoogleFonts.fredoka(
                      fontSize: 25,
                      height: 1.05,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Each player hides a code.\nRace to crack theirs first.',
                    style: GoogleFonts.nunito(
                      color: const Color(0xFFC5C7C4),
                      fontSize: 12.5,
                      height: 1.35,
                      fontWeight: FontWeight.w700,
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

// --------------------------------------------------------- create card
class _CreateCard extends StatefulWidget {
  const _CreateCard({
    required this.loading,
    required this.disabled,
    required this.onTap,
  });
  final bool loading;
  final bool disabled;
  final VoidCallback onTap;

  @override
  State<_CreateCard> createState() => _CreateCardState();
}

class _CreateCardState extends State<_CreateCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.extension<NumRiddleColors>()!;
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final border = dark ? colors.outline : _edge;
    final enabled = !widget.disabled;
    final dy = _down && enabled ? 3.0 : 0.0;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final accent = c.multiplayer;

    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Create a private room',
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled || widget.loading ? 1 : 0.55,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapUp: enabled ? (_) => setState(() => _down = false) : null,
          onTapCancel: enabled ? () => setState(() => _down = false) : null,
          onTap: enabled ? widget.onTap : null,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: AnimatedContainer(
              duration: Duration(milliseconds: reduce ? 0 : 80),
              height: 100,
              transform: Matrix4.translationValues(0, dy, 0),
              decoration: BoxDecoration(
                color: dark
                    ? colors.surfaceContainerHighest
                    : const Color(0xFFFFFEFA),
                border: Border.all(color: border, width: 2),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.45),
                    offset: Offset(0, 5 - dy),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const SizedBox(width: 15),
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          accent,
                          Color.lerp(accent, Colors.black, 0.14)!,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Color.lerp(accent, Colors.black, 0.42)!,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: widget.loading
                        ? const Center(
                            child: SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            ),
                          )
                        : const Icon(
                            Icons.group_add_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Create a room',
                          style: GoogleFonts.fredoka(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Get a code. Share with a friend.',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.nunito(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Color.lerp(accent, Colors.black, 0.4)!,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------- join card
class _JoinCard extends StatelessWidget {
  const _JoinCard({
    required this.controller,
    required this.loading,
    required this.disabled,
    required this.onChanged,
    required this.onTap,
  });
  final TextEditingController controller;
  final bool loading;
  final bool disabled;
  final VoidCallback onChanged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final border = dark ? colors.outline : _edge;
    final enabled = !disabled && controller.text.length == 6;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark ? colors.surfaceContainerHighest : const Color(0xFFFFFEFA),
        border: Border.all(color: border, width: 2),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: border, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _amberDeep,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.key_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Join a room',
                      style: GoogleFonts.fredoka(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    Text(
                      'Enter the 6-character invite code.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.nunito(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: controller,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            style: GoogleFonts.fredoka(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: 5,
            ),
            decoration: InputDecoration(
              hintText: '7K2P9Q',
              counterText: '',
              hintStyle: GoogleFonts.fredoka(
                fontSize: 24,
                letterSpacing: 5,
                color: colors.onSurfaceVariant.withValues(alpha: 0.5),
              ),
            ),
            onChanged: (value) {
              final normalized = value.toUpperCase().replaceAll(
                RegExp('[^A-HJ-NP-Z2-9]'),
                '',
              );
              if (normalized != value) {
                controller.value = TextEditingValue(
                  text: normalized,
                  selection: TextSelection.collapsed(offset: normalized.length),
                );
              }
              onChanged();
            },
          ),
          const SizedBox(height: 10),
          NrButton(
            label: loading ? 'Joining…' : 'Join with code',
            icon: Icons.login_rounded,
            onPressed: enabled && !loading ? onTap : null,
            variant: NrButtonVariant.primary,
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- utility UI
class _OrDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(child: Divider(color: colors.outline, thickness: 2)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'OR',
            style: GoogleFonts.nunito(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(child: Divider(color: colors.outline, thickness: 2)),
      ],
    );
  }
}

class _InfoNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline_rounded,
          size: 18,
          color: colors.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Duels run in Logic Guess mode. Each player gets 30 seconds per '
            'turn, and the turn passes automatically when time runs out.',
            style: GoogleFonts.nunito(
              fontSize: 12,
              height: 1.4,
              fontWeight: FontWeight.w700,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

TextStyle _eyebrow(Color color) => GoogleFonts.nunito(
  color: color,
  fontSize: 10,
  fontWeight: FontWeight.w900,
  letterSpacing: 0.8,
);

// ------------------------------------------------------------- painters
class _LobbyGridPainter extends CustomPainter {
  const _LobbyGridPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x169B917B)
      ..strokeWidth = 1;
    for (double x = 0; x <= size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_LobbyGridPainter oldDelegate) => false;
}

class _HeroGridPainter extends CustomPainter {
  const _HeroGridPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0x16FFFFFF)
      ..strokeWidth = 1;
    for (double x = 0; x <= size.width; x += 38) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y <= size.height; y += 38) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    // Purple glow behind mascot
    final center = Offset(size.width * .84, size.height * .55);
    final radius = size.height * .78;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x737A52E0), Color(0x22A98BFF), Color(0x00A98BFF)],
          stops: [0, .45, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(_HeroGridPainter oldDelegate) => false;
}
