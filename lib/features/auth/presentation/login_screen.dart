import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/widgets/error_snackbar.dart';
import 'package:numriddle/core/theme/numriddle_widgets.dart';
import 'package:numriddle/data/repositories/auth_repository_impl.dart';
import 'package:numriddle/domain/entities/profile.dart';
import 'package:numriddle/features/auth/application/session_controller.dart';
import 'package:numriddle/features/profile/application/records_controller.dart';
import 'package:numriddle/features/profile/application/sync_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

enum _LoginAction { google, facebook, guest }

class _LoginScreenState extends ConsumerState<LoginScreen> {
  _LoginAction? _busy;

  Future<void> _run(_LoginAction which, Future<void> Function() action) async {
    if (_busy != null) return;
    setState(() => _busy = which);
    try {
      await action();
    } on Object catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _signInAsGuest() async {
    await ref.read(sessionControllerProvider.notifier).signInAsGuest();
    // Router reacts to state change and redirects to `/`.
  }

  Future<void> _signInWithGoogle() async {
    final social = ref.read(authSocialDataSourceProvider);
    final sessionCtrl = ref.read(sessionControllerProvider.notifier);
    final recordsCtrl = ref.read(recordsControllerProvider.notifier);
    final syncCtrl = ref.read(syncControllerProvider);

    final token = await social.googleIdToken();
    if (token == null) return;

    await sessionCtrl.signInWithProvider(
      provider: IdentityProvider.google,
      token: token,
      onBeforeCommit: () async {
        // First-launch sign-in: local records are empty. Just pull remote.
        final remote = await syncCtrl.pullAll();
        await recordsCtrl.setRecords(remote.records);
        return true;
      },
    );
  }

  void _facebookComingSoon() {
    showMessageSnackBar(context, 'Facebook sign-in is coming soon.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final busy = _busy != null;
    final orange = dark ? const Color(0xFFFF8A4C) : const Color(0xFFED713E);

    return Scaffold(
      backgroundColor: const Color(0xFF1A1D24),
      body: Column(
        children: [
          Expanded(child: _LoginHero(busy: busy)),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(34),
              ),
              border: Border(
                top: BorderSide(color: colors.outline.withAlpha(120), width: 2),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 26, 22, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Get started',
                          style: GoogleFonts.fredoka(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Save your progress or jump straight in.',
                          style: GoogleFonts.nunito(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 18),
                        _SocialButton(
                          label: _busy == _LoginAction.google
                              ? 'Connecting…'
                              : 'Continue with Google',
                          leading: Image.asset(
                            'assets/icons/google_g.png',
                            width: 24,
                            height: 24,
                          ),
                          loading: _busy == _LoginAction.google,
                          spinnerColor: orange,
                          background: Colors.white,
                          foreground: const Color(0xFF171A18),
                          edge: colors.outline,
                          border: colors.outline,
                          onPressed: busy
                              ? null
                              : () => _run(
                                  _LoginAction.google,
                                  _signInWithGoogle,
                                ),
                        ),
                        const SizedBox(height: 12),
                        _SocialButton(
                          label: 'Continue with Facebook',
                          leading: Image.asset(
                            'assets/icons/facebook_f.png',
                            width: 24,
                            height: 24,
                          ),
                          loading: _busy == _LoginAction.facebook,
                          spinnerColor: Colors.white,
                          background: const Color(0xFF1877F2),
                          foreground: Colors.white,
                          edge: const Color(0xFF0E4FA8),
                          onPressed: busy
                              ? null
                              : () => _run(
                                  _LoginAction.facebook,
                                  () async => _facebookComingSoon(),
                                ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Divider(
                                color: colors.outline,
                                thickness: 2,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Text(
                                'OR',
                                style: GoogleFonts.nunito(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(
                                color: colors.outline,
                                thickness: 2,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _SocialButton(
                          label: 'Continue as guest',
                          leading: Icon(
                            Icons.bolt_rounded,
                            color: orange,
                            size: 24,
                          ),
                          loading: _busy == _LoginAction.guest,
                          spinnerColor: orange,
                          background: colors.surface,
                          foreground: orange,
                          edge: colors.outline,
                          border: colors.outline,
                          onPressed: busy
                              ? null
                              : () => _run(_LoginAction.guest, _signInAsGuest),
                        ),
                        const SizedBox(height: 18),
                        Text.rich(
                          TextSpan(
                            text: 'By continuing you agree to our ',
                            children: const [
                              TextSpan(
                                text: 'Terms',
                                style: TextStyle(
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                              TextSpan(text: ' and '),
                              TextSpan(
                                text: 'Privacy Policy',
                                style: TextStyle(
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.nunito(
                            fontSize: 11.5,
                            height: 1.4,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------- hero
class _LoginHero extends StatelessWidget {
  const _LoginHero({required this.busy});
  final bool busy;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF171A18), Color(0xFF1F2340)],
      ),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(child: CustomPaint(painter: _LoginHeroPainter())),
        const Align(
          alignment: Alignment(-.82, -.62),
          child: _FloatTile('3', Color(0xFFFFB15C), -.24),
        ),
        const Align(
          alignment: Alignment(.88, -.40),
          child: _FloatTile('7', Color(0xFF4CC38A), .2),
        ),
        const Align(
          alignment: Alignment(.62, -.88),
          child: _FloatTile('5', Color(0xFF8FA8DD), -.14),
        ),
        const Align(
          alignment: Alignment(-.88, .12),
          child: _FloatTile('9', Color(0xFFFF7AB8), .18),
        ),
        const Align(
          alignment: Alignment(.9, .16),
          child: _FloatTile('2', Color(0xFFFF8A4C), -.2),
        ),
        SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, box) {
              final mascot = math.min(box.maxHeight * .56, 240.0);
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  NrMascot(
                    pose: busy ? NrPose.run : NrPose.wave,
                    size: mascot,
                    semanticLabel: busy
                        ? 'NumRiddle mascot running'
                        : 'NumRiddle mascot waving',
                  ),
                  Text.rich(
                    const TextSpan(
                      children: [
                        TextSpan(
                          text: 'Num',
                          style: TextStyle(color: Color(0xFFFBF8F1)),
                        ),
                        TextSpan(
                          text: 'Riddle',
                          style: TextStyle(color: Color(0xFFFF8A4C)),
                        ),
                      ],
                    ),
                    style: GoogleFonts.fredoka(
                      fontSize: 44,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Think sharp. Crack the code.',
                    style: GoogleFonts.fredoka(
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFFFFC27A),
                    ),
                  ),
                  const SizedBox(height: 34),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _FloatTile extends StatelessWidget {
  const _FloatTile(this.digit, this.color, this.angle);
  final String digit;
  final Color color;
  final double angle;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: angle,
    child: Container(
      width: 44,
      height: 50,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [
          BoxShadow(color: Color(0x40000000), offset: Offset(0, 4)),
        ],
      ),
      child: Text(
        digit,
        style: GoogleFonts.fredoka(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF171A18),
        ),
      ),
    ),
  );
}

class _LoginHeroPainter extends CustomPainter {
  const _LoginHeroPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0x0DFFFFFF)
      ..strokeWidth = 1;
    for (double x = 0; x <= size.width; x += 26) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y <= size.height; y += 26) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final center = Offset(size.width * .5, size.height * .36);
    final radius = size.width * .66;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x66FFB15C), Color(0x33FF8A4C), Color(0x00FF8A4C)],
          stops: [0, .45, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(_LoginHeroPainter oldDelegate) => false;
}

// --------------------------------------------------------------- buttons
class _SocialButton extends StatefulWidget {
  const _SocialButton({
    required this.label,
    required this.leading,
    required this.background,
    required this.foreground,
    required this.edge,
    required this.onPressed,
    this.border,
    this.loading = false,
    this.spinnerColor,
  });

  final String label;
  final Widget leading;
  final Color background;
  final Color foreground;
  final Color edge;
  final Color? border;
  final VoidCallback? onPressed;
  final bool loading;
  final Color? spinnerColor;

  @override
  State<_SocialButton> createState() => _SocialButtonState();
}

class _SocialButtonState extends State<_SocialButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final dy = _down && enabled ? 3.0 : 0.0;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled || widget.loading ? 1 : .5,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapUp: enabled ? (_) => setState(() => _down = false) : null,
          onTapCancel: enabled ? () => setState(() => _down = false) : null,
          onTap: widget.onPressed,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: AnimatedContainer(
              duration: Duration(milliseconds: reduce ? 0 : 80),
              height: 56,
              transform: Matrix4.translationValues(0, dy, 0),
              decoration: BoxDecoration(
                color: widget.background,
                borderRadius: BorderRadius.circular(18),
                border: widget.border == null
                    ? null
                    : Border.all(color: widget.border!, width: 2),
                boxShadow: [
                  BoxShadow(color: widget.edge, offset: Offset(0, 4 - dy)),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: widget.loading
                        ? CircularProgressIndicator(
                            strokeWidth: 2.6,
                            color: widget.spinnerColor ?? widget.foreground,
                          )
                        : widget.leading,
                  ),
                  const SizedBox(width: 12),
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

// import 'dart:math' as math;

// import 'package:google_fonts/google_fonts.dart';
// import 'package:material_ui/material_ui.dart';
// import 'package:numriddle/core/theme/numriddle_widgets.dart';
// import 'package:numriddle/core/widgets/failure_snackbar.dart';

// class LoginScreen extends StatefulWidget {
//   const LoginScreen({
//     required this.onGoogle,
//     required this.onFacebook,
//     required this.onGuest,
//     super.key,
//   });

//   final Future<void> Function() onGoogle;
//   final VoidCallback onFacebook;
//   final Future<void> Function() onGuest;

//   @override
//   State<LoginScreen> createState() => _LoginScreenState();
// }

// enum _LoginAction { google, facebook, guest }

// class _LoginScreenState extends State<LoginScreen> {
//   _LoginAction? _busy;

//   Future<void> _run(_LoginAction which, Future<void> Function() action) async {
//     setState(() => _busy = which);
//     try {
//       await action();
//     } on Object catch (error) {
//       if (mounted) showFailureSnackBar(context, error);
//     } finally {
//       if (mounted) setState(() => _busy = null);
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);
//     final colors = theme.colorScheme;
//     final dark = theme.brightness == Brightness.dark;
//     final busy = _busy != null;
//     final orange = dark ? const Color(0xFFFF8A4C) : const Color(0xFFED713E);

//     return Scaffold(
//       backgroundColor: const Color(
//         0xFF1A1D24,
//       ), // hero colour behind the status bar
//       body: Column(
//         children: [
//           Expanded(child: _LoginHero(busy: busy)),
//           Container(
//             width: double.infinity,
//             decoration: BoxDecoration(
//               color: theme.scaffoldBackgroundColor,
//               borderRadius: const BorderRadius.vertical(
//                 top: Radius.circular(34),
//               ),
//               border: Border(
//                 top: BorderSide(color: colors.outline.withAlpha(120), width: 2),
//               ),
//             ),
//             child: SafeArea(
//               top: false,
//               child: Center(
//                 child: ConstrainedBox(
//                   constraints: const BoxConstraints(maxWidth: 460),
//                   child: Padding(
//                     padding: const EdgeInsets.fromLTRB(22, 26, 22, 14),
//                     child: Column(
//                       mainAxisSize: MainAxisSize.min,
//                       crossAxisAlignment: CrossAxisAlignment.stretch,
//                       children: [
//                         Text(
//                           'Get started',
//                           style: GoogleFonts.fredoka(
//                             fontSize: 26,
//                             fontWeight: FontWeight.w700,
//                             color: colors.onSurface,
//                           ),
//                         ),
//                         const SizedBox(height: 4),
//                         Text(
//                           'Save your progress or jump straight in.',
//                           style: GoogleFonts.nunito(
//                             fontSize: 14,
//                             fontWeight: FontWeight.w700,
//                             color: colors.onSurfaceVariant,
//                           ),
//                         ),
//                         const SizedBox(height: 18),
//                         _SocialButton(
//                           label: _busy == _LoginAction.google
//                               ? 'Connecting…'
//                               : 'Continue with Google',
//                           leading: Image.asset(
//                             'assets/icons/google_g.png',
//                             width: 24,
//                             height: 24,
//                           ),
//                           loading: _busy == _LoginAction.google,
//                           spinnerColor: orange,
//                           background: Colors.white,
//                           foreground: const Color(0xFF171A18),
//                           edge: colors.outline,
//                           border: colors.outline,
//                           onPressed: busy
//                               ? null
//                               : () =>
//                                     _run(_LoginAction.google, widget.onGoogle),
//                         ),
//                         const SizedBox(height: 12),
//                         _SocialButton(
//                           label: 'Continue with Facebook',
//                           leading: Image.asset(
//                             'assets/icons/facebook_f.png',
//                             width: 24,
//                             height: 24,
//                           ),
//                           loading: _busy == _LoginAction.facebook,
//                           spinnerColor: Colors.white,
//                           background: const Color(0xFF1877F2),
//                           foreground: Colors.white,
//                           edge: const Color(0xFF0E4FA8),
//                           onPressed: busy
//                               ? null
//                               : () => _run(
//                                   _LoginAction.facebook,
//                                   () async => widget.onFacebook(),
//                                 ),
//                         ),
//                         const SizedBox(height: 14),
//                         Row(
//                           children: [
//                             Expanded(
//                               child: Divider(
//                                 color: colors.outline,
//                                 thickness: 2,
//                               ),
//                             ),
//                             Padding(
//                               padding: const EdgeInsets.symmetric(
//                                 horizontal: 12,
//                               ),
//                               child: Text(
//                                 'OR',
//                                 style: GoogleFonts.nunito(
//                                   fontSize: 12,
//                                   fontWeight: FontWeight.w800,
//                                   color: colors.onSurfaceVariant,
//                                 ),
//                               ),
//                             ),
//                             Expanded(
//                               child: Divider(
//                                 color: colors.outline,
//                                 thickness: 2,
//                               ),
//                             ),
//                           ],
//                         ),
//                         const SizedBox(height: 14),
//                         _SocialButton(
//                           label: 'Continue as guest',
//                           leading: Icon(
//                             Icons.bolt_rounded,
//                             color: orange,
//                             size: 24,
//                           ),
//                           loading: _busy == _LoginAction.guest,
//                           spinnerColor: orange,
//                           background: colors.surface,
//                           foreground: orange,
//                           edge: colors.outline,
//                           border: colors.outline,
//                           onPressed: busy
//                               ? null
//                               : () => _run(_LoginAction.guest, widget.onGuest),
//                         ),
//                         const SizedBox(height: 18),
//                         Text.rich(
//                           TextSpan(
//                             text: 'By continuing you agree to our ',
//                             children: const [
//                               TextSpan(
//                                 text: 'Terms',
//                                 style: TextStyle(
//                                   decoration: TextDecoration.underline,
//                                 ),
//                               ),
//                               TextSpan(text: ' and '),
//                               TextSpan(
//                                 text: 'Privacy Policy',
//                                 style: TextStyle(
//                                   decoration: TextDecoration.underline,
//                                 ),
//                               ),
//                             ],
//                           ),
//                           textAlign: TextAlign.center,
//                           style: GoogleFonts.nunito(
//                             fontSize: 11.5,
//                             height: 1.4,
//                             fontWeight: FontWeight.w700,
//                             color: colors.onSurfaceVariant,
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                 ),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ------------------------------------------------------------------- hero
// class _LoginHero extends StatelessWidget {
//   const _LoginHero({required this.busy});
//   final bool busy;

//   @override
//   Widget build(BuildContext context) => DecoratedBox(
//     decoration: const BoxDecoration(
//       gradient: LinearGradient(
//         begin: Alignment.topLeft,
//         end: Alignment.bottomRight,
//         colors: [Color(0xFF171A18), Color(0xFF1F2340)],
//       ),
//     ),
//     child: Stack(
//       fit: StackFit.expand,
//       children: [
//         const Positioned.fill(child: CustomPaint(painter: _LoginHeroPainter())),
//         const Align(
//           alignment: Alignment(-.82, -.62),
//           child: _FloatTile('3', Color(0xFFFFB15C), -.24),
//         ),
//         const Align(
//           alignment: Alignment(.88, -.40),
//           child: _FloatTile('7', Color(0xFF4CC38A), .2),
//         ),
//         const Align(
//           alignment: Alignment(.62, -.88),
//           child: _FloatTile('5', Color(0xFF8FA8DD), -.14),
//         ),
//         const Align(
//           alignment: Alignment(-.88, .12),
//           child: _FloatTile('9', Color(0xFFFF7AB8), .18),
//         ),
//         const Align(
//           alignment: Alignment(.9, .16),
//           child: _FloatTile('2', Color(0xFFFF8A4C), -.2),
//         ),
//         SafeArea(
//           bottom: false,
//           child: LayoutBuilder(
//             builder: (context, box) {
//               final mascot = math.min(box.maxHeight * .56, 240.0);
//               return Column(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: [
//                   NrMascot(
//                     pose: busy ? NrPose.run : NrPose.wave,
//                     size: mascot,
//                     semanticLabel: busy
//                         ? 'NumRiddle mascot running'
//                         : 'NumRiddle mascot waving',
//                   ),
//                   Text.rich(
//                     const TextSpan(
//                       children: [
//                         TextSpan(
//                           text: 'Num',
//                           style: TextStyle(color: Color(0xFFFBF8F1)),
//                         ),
//                         TextSpan(
//                           text: 'Riddle',
//                           style: TextStyle(color: Color(0xFFFF8A4C)),
//                         ),
//                       ],
//                     ),
//                     style: GoogleFonts.fredoka(
//                       fontSize: 44,
//                       height: 1,
//                       fontWeight: FontWeight.w700,
//                       letterSpacing: -1,
//                     ),
//                   ),
//                   const SizedBox(height: 8),
//                   Text(
//                     'Think sharp. Crack the code.',
//                     style: GoogleFonts.fredoka(
//                       fontSize: 17,
//                       fontWeight: FontWeight.w500,
//                       color: const Color(0xFFFFC27A),
//                     ),
//                   ),
//                   const SizedBox(
//                     height: 34,
//                   ), // room for the sheet's rounded top
//                 ],
//               );
//             },
//           ),
//         ),
//       ],
//     ),
//   );
// }

// class _FloatTile extends StatelessWidget {
//   const _FloatTile(this.digit, this.color, this.angle);
//   final String digit;
//   final Color color;
//   final double angle;

//   @override
//   Widget build(BuildContext context) => Transform.rotate(
//     angle: angle,
//     child: Container(
//       width: 44,
//       height: 50,
//       alignment: Alignment.center,
//       decoration: BoxDecoration(
//         color: color,
//         borderRadius: BorderRadius.circular(15),
//         boxShadow: const [
//           BoxShadow(color: Color(0x40000000), offset: Offset(0, 4)),
//         ],
//       ),
//       child: Text(
//         digit,
//         style: GoogleFonts.fredoka(
//           fontSize: 22,
//           fontWeight: FontWeight.w700,
//           color: const Color(0xFF171A18),
//         ),
//       ),
//     ),
//   );
// }

// class _LoginHeroPainter extends CustomPainter {
//   const _LoginHeroPainter();

//   @override
//   void paint(Canvas canvas, Size size) {
//     final grid = Paint()
//       ..color = const Color(0x0DFFFFFF)
//       ..strokeWidth = 1;
//     for (double x = 0; x <= size.width; x += 26) {
//       canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
//     }
//     for (double y = 0; y <= size.height; y += 26) {
//       canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
//     }
//     final center = Offset(size.width * .5, size.height * .36);
//     final radius = size.width * .66;
//     canvas.drawCircle(
//       center,
//       radius,
//       Paint()
//         ..shader = const RadialGradient(
//           colors: [Color(0x66FFB15C), Color(0x33FF8A4C), Color(0x00FF8A4C)],
//           stops: [0, .45, 1],
//         ).createShader(Rect.fromCircle(center: center, radius: radius)),
//     );
//   }

//   @override
//   bool shouldRepaint(_LoginHeroPainter oldDelegate) => false;
// }

// // --------------------------------------------------------------- buttons
// /// Tactile 3D button used for the three sign-in options.
// class _SocialButton extends StatefulWidget {
//   const _SocialButton({
//     required this.label,
//     required this.leading,
//     required this.background,
//     required this.foreground,
//     required this.edge,
//     required this.onPressed,
//     this.border,
//     this.loading = false,
//     this.spinnerColor,
//   });

//   final String label;
//   final Widget leading;
//   final Color background;
//   final Color foreground;
//   final Color edge;
//   final Color? border;
//   final VoidCallback? onPressed;
//   final bool loading;
//   final Color? spinnerColor;

//   @override
//   State<_SocialButton> createState() => _SocialButtonState();
// }

// class _SocialButtonState extends State<_SocialButton> {
//   bool _down = false;

//   @override
//   Widget build(BuildContext context) {
//     final enabled = widget.onPressed != null;
//     final dy = _down && enabled ? 3.0 : 0.0;
//     final reduce = MediaQuery.disableAnimationsOf(context);
//     return Semantics(
//       button: true,
//       enabled: enabled,
//       label: widget.label,
//       excludeSemantics: true,
//       child: Opacity(
//         opacity: enabled || widget.loading ? 1 : .5,
//         child: GestureDetector(
//           behavior: HitTestBehavior.opaque,
//           onTapDown: enabled ? (_) => setState(() => _down = true) : null,
//           onTapUp: enabled ? (_) => setState(() => _down = false) : null,
//           onTapCancel: enabled ? () => setState(() => _down = false) : null,
//           onTap: widget.onPressed,
//           child: Padding(
//             padding: const EdgeInsets.only(bottom: 4),
//             child: AnimatedContainer(
//               duration: Duration(milliseconds: reduce ? 0 : 80),
//               height: 56,
//               transform: Matrix4.translationValues(0, dy, 0),
//               decoration: BoxDecoration(
//                 color: widget.background,
//                 borderRadius: BorderRadius.circular(18),
//                 border: widget.border == null
//                     ? null
//                     : Border.all(color: widget.border!, width: 2),
//                 boxShadow: [
//                   BoxShadow(color: widget.edge, offset: Offset(0, 4 - dy)),
//                 ],
//               ),
//               child: Row(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: [
//                   SizedBox(
//                     width: 24,
//                     height: 24,
//                     child: widget.loading
//                         ? CircularProgressIndicator(
//                             strokeWidth: 2.6,
//                             color: widget.spinnerColor ?? widget.foreground,
//                           )
//                         : widget.leading,
//                   ),
//                   const SizedBox(width: 12),
//                   Text(
//                     widget.label,
//                     style: GoogleFonts.fredoka(
//                       fontSize: 17,
//                       fontWeight: FontWeight.w600,
//                       color: widget.foreground,
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }
