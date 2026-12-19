import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/audio/game_audio.dart';
import 'package:numriddle/core/router/route_names.dart';
import 'package:numriddle/core/theme/numriddle_widgets.dart';
import 'package:numriddle/core/widgets/error_snackbar.dart';
import 'package:numriddle/domain/entities/feedback_mode.dart';
import 'package:numriddle/features/auth/application/session_controller.dart';

class HomeScreen extends ConsumerWidget {
  static const routeName = RouteNames.play;
  const HomeScreen({super.key});

  // void _feedback(WidgetRef ref) {
  //   final session = ref.read(sessionControllerProvider);
  //   final settings = ref.read(gameAudioProvider);
  //   if (settings.hashCode > 0) {
  //     // Read settings via provider below in _feedbackSound.
  //   }
  //   // Actual sound/haptics handled by provider lookup in caller
  //   // because HomeScreen is stateless. See _menuFeedback below.
  // }

  void _menuFeedback(BuildContext context, WidgetRef ref) {
    // Audio + haptics come from settings + audio providers.
    final audio = ref.read(gameAudioProvider);
    // Haptics/sound state checked by the audio provider's `_enabled` flag.
    audio.play(GameSound.button);
    // Haptics gated by settings — read via provider in build below if needed.
  }

  void _startGame(BuildContext context, FeedbackMode mode) {
    context.push(RouteNames.gamePathFor(mode.name));
  }

  void _openMultiplayer(BuildContext context, WidgetRef ref) {
    final session = ref.read(sessionControllerProvider);
    if (!session.isAccountMode) {
      showMessageSnackBar(context, 'Connect with Google to play online.');
      return;
    }
    context.push(RouteNames.multiplayerPath);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final session = ref.watch(sessionControllerProvider);
    final avatarUrl = session.avatarUrl;

    return Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _HomeGridPainter())),
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Row(
              children: [
                Image.asset(
                  'assets/logo/numriddle-icon-1024.png',
                  width: 48,
                  height: 48,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Num',
                          style: TextStyle(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? Colors.white
                                : const Color(0xFF171A18),
                          ),
                        ),
                        const TextSpan(
                          text: 'Riddle',
                          style: TextStyle(color: Color(0xFFED713E)),
                        ),
                      ],
                    ),
                    style: GoogleFonts.fredoka(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Listener(
                  onPointerDown: (_) => _menuFeedback(context, ref),
                  child: IconButton(
                    tooltip: 'Open profile',
                    onPressed: () => context.go(RouteNames.profilePath),
                    style: IconButton.styleFrom(
                      padding: EdgeInsets.zero,
                      fixedSize: const Size.square(50),
                      backgroundColor: colors.primaryContainer,
                      shape: const CircleBorder(),
                    ),
                    icon: CircleAvatar(
                      radius: 21,
                      backgroundColor: colors.primaryContainer,
                      child: avatarUrl == null
                          ? Icon(
                              Icons.person_rounded,
                              color: colors.onPrimaryContainer,
                            )
                          : ClipOval(
                              child: Image.network(
                                avatarUrl,
                                width: 50,
                                height: 50,
                                cacheWidth: 50,
                                cacheHeight: 50,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Icon(
                                  Icons.person_rounded,
                                  color: colors.onPrimaryContainer,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _HomeHero(),
            const SizedBox(height: 22),
            Text(
              'Choose your game',
              style: GoogleFonts.fredoka(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            _ModeCard(
              key: const ValueKey('mode_logic'),
              title: 'Logic Guess',
              detail: 'Count clues. Think it through.',
              attempts: '10 tries',
              clueType: 'number clues',
              icon: Icons.lightbulb_outline_rounded,
              color: const Color(0xFF4F6FE8),
              onTapDown: () => _menuFeedback(context, ref),
              onTap: () => _startGame(context, FeedbackMode.logicGuess),
            ),
            const SizedBox(height: 14),
            _ModeCard(
              key: const ValueKey('mode_color'),
              title: 'Color Match',
              detail: 'Color clues for every digit.',
              attempts: '8 tries',
              clueType: 'color clues',
              icon: Icons.palette_outlined,
              color: const Color(0xFFD8478F),
              onTapDown: () => _menuFeedback(context, ref),
              onTap: () => _startGame(context, FeedbackMode.colorMatch),
            ),
            const SizedBox(height: 14),
            _ComingSoonCard(onTap: () => _openMultiplayer(context, ref)),
          ],
        ),
      ],
    );
  }
}

class _HomeHero extends StatelessWidget {
  const _HomeHero();

  @override
  Widget build(BuildContext context) => Container(
    height: 250,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: const Color(0xFF1A1D24),
      borderRadius: BorderRadius.circular(30),
      boxShadow: const [
        BoxShadow(color: Color(0x55373531), offset: Offset(0, 7)),
      ],
    ),
    child: Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _HeroGridPainter())),
        const Align(
          alignment: Alignment(.70, .2),
          child: Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: NrMascot(
              pose: NrPose.wave,
              size: 160,
              semanticLabel: 'NumRiddle mascot waving',
            ),
          ),
        ),
        Positioned(
          left: 20,
          bottom: 18,
          width: 230,
          child: Text(
            'A little logic goes a long way.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.nunito(
              color: const Color(0xFFB4B8B2),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: SizedBox(
            width: 230,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x263F4144),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text(
                    '4 digits · 1–9 · no repeats',
                    style: GoogleFonts.nunito(
                      color: const Color(0xFFFFB15C),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text.rich(
                  const TextSpan(
                    children: [
                      TextSpan(
                        text: 'Think sharp.\n',
                        style: TextStyle(color: Color(0xFFFBF8F1)),
                      ),
                      TextSpan(
                        text: 'Crack the\ncode.',
                        style: TextStyle(color: Color(0xFFFFB15C)),
                      ),
                    ],
                  ),
                  style: GoogleFonts.fredoka(
                    fontSize: 27,
                    height: 1.02,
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

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    super.key,
    required this.title,
    required this.detail,
    required this.attempts,
    required this.clueType,
    required this.icon,
    required this.color,
    required this.onTap,
    this.onTapDown,
  });

  final String title;
  final String detail;
  final String attempts;
  final String clueType;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onTapDown;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: '$title. $detail $attempts, $clueType.',
      child: GestureDetector(
        onTapDown: onTapDown == null ? null : (_) => onTapDown!.call(),
        onTap: onTap,
        child: Container(
          height: 128,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: dark ? colors.surfaceContainerHighest : Colors.white,
            border: Border.all(
              color: dark ? colors.outline : const Color(0xFFE7E0CE),
              width: 2,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(color: color.withAlpha(90), offset: const Offset(0, 5)),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                left: -44,
                top: -50,
                child: Container(
                  width: 134,
                  height: 134,
                  decoration: BoxDecoration(
                    color: color.withAlpha(24),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            color,
                            Color.lerp(color, Colors.black, .12)!,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(21),
                        boxShadow: [
                          BoxShadow(
                            color: Color.lerp(color, Colors.black, .42)!,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(icon, size: 34, color: Colors.white),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.fredoka(
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                              color: colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            detail,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.nunito(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _InfoPill(attempts),
                              _InfoPill(clueType),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color.lerp(color, Colors.black, .4)!,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: dark ? colors.surface : const Color(0xFFF3EFE5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.nunito(
          color: colors.onSurfaceVariant,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ComingSoonCard extends StatelessWidget {
  const _ComingSoonCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        height: 92,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: dark
              ? colors.surfaceContainerHighest
              : const Color(0xFFF6F0FC),
          border: Border.all(
            color: dark ? colors.outline : const Color(0xFFE2D9EE),
            width: 2,
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFF8052E5),
                borderRadius: BorderRadius.circular(17),
              ),
              child: const Icon(Icons.people_alt_rounded, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Code duel',
                    style: GoogleFonts.fredoka(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  Text(
                    'Race to crack their secret',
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
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: dark ? colors.surface : const Color(0xFFE8DDFB),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Text(
                'PLAY',
                style: GoogleFonts.nunito(
                  color: dark
                      ? const Color(0xFFA98BFF)
                      : const Color(0xFF8052E5),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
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
    final glowCenter = Offset(size.width * .74, size.height * .52);
    final glowRadius = size.height * .74;
    canvas.drawCircle(
      glowCenter,
      glowRadius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x73FFB15C), Color(0x33FF8A4C), Color(0x00FF8A4C)],
          stops: [0, .45, 1],
        ).createShader(Rect.fromCircle(center: glowCenter, radius: glowRadius)),
    );
    final coreRadius = glowRadius * .42;
    canvas.drawCircle(
      glowCenter,
      coreRadius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x4DFFD9A0), Color(0x00FFD9A0)],
        ).createShader(Rect.fromCircle(center: glowCenter, radius: coreRadius)),
    );
  }

  @override
  bool shouldRepaint(_HeroGridPainter oldDelegate) => false;
}

class _HomeGridPainter extends CustomPainter {
  const _HomeGridPainter();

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
  bool shouldRepaint(_HomeGridPainter oldDelegate) => false;
}
