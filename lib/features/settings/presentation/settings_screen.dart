import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:numriddle/app/theme/numriddle_widgets.dart';

const _orange = Color(0xFFED713E);
const _logic = Color(0xFF4F6FE8);
const _colorMatch = Color(0xFFD8478F);
const _facebook = Color(0xFF1877F2);
const _win = Color(0xFF2E9F78);

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    required this.themeMode,
    required this.sound,
    required this.haptics,
    required this.onTheme,
    required this.onSound,
    required this.onHaptics,
    this.googleConnected = false,
    this.facebookConnected = false,
    this.onConnectGoogle,
    this.onConnectFacebook,
    this.onTapDown,
    super.key,
  });
  final ThemeMode themeMode;
  final bool sound;
  final bool haptics;
  final ValueChanged<ThemeMode> onTheme;
  final ValueChanged<bool> onSound;
  final ValueChanged<bool> onHaptics;
  final bool googleConnected;
  final bool facebookConnected;
  final VoidCallback? onConnectGoogle;
  final VoidCallback? onConnectFacebook;
  final VoidCallback? onTapDown;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = themeMode == ThemeMode.dark;
    return Stack(
      children: [
        const Positioned.fill(
          child: CustomPaint(painter: _SettingsGridPainter()),
        ),
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
          children: [
            Text('MAKE IT YOURS', style: _eyebrow(colors.primary)),
            const SizedBox(height: 7),
            Text(
              'Settings',
              style: GoogleFonts.fredoka(
                fontSize: 40,
                height: 1.05,
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 22),

            // ---------------------------------------------------- appearance
            _section(context, 'APPEARANCE'),
            _card(
              context,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: _ThemeOption(
                      label: 'Light',
                      icon: Icons.light_mode_rounded,
                      selected: !dark,
                      previewBg: const Color(0xFFFBF8F1),
                      previewInk: const Color(0xFF171A18),
                      onPointerDown: onTapDown,
                      onTap: () => onTheme(ThemeMode.light),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ThemeOption(
                      label: 'Dark',
                      icon: Icons.dark_mode_rounded,
                      selected: dark,
                      previewBg: const Color(0xFF171A18),
                      previewInk: const Color(0xFFFBF8F1),
                      onPointerDown: onTapDown,
                      onTap: () => onTheme(ThemeMode.dark),
                    ),
                  ),
                ],
              ),
            ),

            // ------------------------------------------------------ feedback
            const SizedBox(height: 20),
            _section(context, 'FEEDBACK'),
            _card(
              context,
              child: Column(
                children: [
                  _settingRow(
                    context,
                    chip: _logic,
                    icon: Icons.volume_up_rounded,
                    title: 'Sound',
                    subtitle: 'Background music and game sounds',
                    value: sound,
                    onChanged: onSound,
                  ),
                  _divider(context),
                  _settingRow(
                    context,
                    chip: _colorMatch,
                    icon: Icons.vibration_rounded,
                    title: 'Haptics',
                    subtitle: 'Button taps and round results',
                    value: haptics,
                    onChanged: onHaptics,
                  ),
                ],
              ),
            ),

            // ------------------------------------------- accounts (above About)
            const SizedBox(height: 20),
            _section(context, 'ACCOUNTS'),
            _card(
              context,
              child: Column(
                children: [
                  _accountRow(
                    context,
                    name: 'Google',
                    connected: googleConnected,
                    leading: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: colors.outline, width: 2),
                      ),
                      child: Image.asset(
                        'assets/icons/google_g.png',
                        width: 24,
                        height: 24,
                      ),
                    ),
                    onConnect: onConnectGoogle,
                  ),
                  _divider(context),
                  _accountRow(
                    context,
                    name: 'Facebook',
                    connected: facebookConnected,
                    leading: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _facebook,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Image.asset(
                        'assets/icons/facebook_f.png',
                        width: 24,
                        height: 24,
                      ),
                    ),
                    onConnect: onConnectFacebook,
                  ),
                ],
              ),
            ),

            // ----------------------------------------------------------- about
            const SizedBox(height: 20),
            _section(context, 'ABOUT'),
            const _AboutCard(),
          ],
        ),
      ],
    );
  }

  // --------------------------------------------------------------- helpers
  Widget _section(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Text(
      text,
      style: _eyebrow(Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );

  Widget _divider(BuildContext context) => Divider(
    height: 2,
    thickness: 2,
    indent: 72,
    color: Theme.of(context).colorScheme.outline.withAlpha(120),
  );

  Widget _card(
    BuildContext context, {
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 14),
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    final edge = dark ? colors.outline : const Color(0xFFE5DDC9);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: dark ? colors.surfaceContainerHighest : const Color(0xFFFFFEFA),
        border: Border.all(color: edge, width: 2),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 4))],
      ),
      child: child,
    );
  }

  Widget _settingRow(
    BuildContext context, {
    required Color chip,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Listener(
      onPointerDown: (_) => onTapDown?.call(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: chip,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.fredoka(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  Text(
                    subtitle,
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
            Switch.adaptive(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }

  Widget _accountRow(
    BuildContext context, {
    required String name,
    required bool connected,
    required Widget leading,
    required VoidCallback? onConnect,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.fredoka(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                Text(
                  connected ? 'Connected' : 'Not connected',
                  style: GoogleFonts.nunito(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: connected ? _win : colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (connected)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _win.withAlpha(36),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_rounded, color: _win, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    'Linked',
                    style: GoogleFonts.nunito(
                      color: _win,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            )
          else
            NrButton(
              label: 'Connect',
              semanticLabel: 'Connect $name',
              onPressed: onConnect,
              expand: false,
              height: 44,
            ),
        ],
      ),
    );
  }

  TextStyle _eyebrow(Color color) => GoogleFonts.nunito(
    color: color,
    fontSize: 10,
    fontWeight: FontWeight.w900,
    letterSpacing: .7,
  );
}

// ------------------------------------------------------------ theme picker
class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.previewBg,
    required this.previewInk,
    required this.onTap,
    this.onPointerDown,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final Color previewBg;
  final Color previewInk;
  final VoidCallback onTap;
  final VoidCallback? onPointerDown;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget mini(Color c, {bool ring = false}) => Expanded(
      child: Container(
        height: 18,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: ring ? Colors.transparent : c,
          border: ring ? Border.all(color: c, width: 2) : null,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: '$label theme',
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (_) => onPointerDown?.call(),
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? _orange : colors.outline,
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: selected ? const Color(0xFFA9471F) : colors.outline,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 64,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: previewBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FractionallySizedBox(
                        widthFactor: .6,
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(
                            color: previewInk,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          mini(const Color(0xFF4CC38A)),
                          mini(const Color(0xFFFF8A4C), ring: true),
                          mini(const Color(0xFF8A908C)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Icon(icon, size: 18, color: colors.onSurface),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: GoogleFonts.fredoka(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                    const Spacer(),
                    if (selected)
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 20,
                        color: _orange,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- about
class _AboutCard extends StatelessWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context) => Container(
    height: 112,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF171B20), Color(0xFF222436)],
      ),
      borderRadius: BorderRadius.circular(26),
      boxShadow: const [
        BoxShadow(color: Color(0x55373531), offset: Offset(0, 5)),
      ],
    ),
    child: Stack(
      children: [
        Positioned(
          right: -10,
          bottom: -14,
          child: NrMascot(
            pose: NrPose.wave,
            size: 108,
            semanticLabel: 'NumRiddle mascot waving',
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset(
                  'assets/logo/numriddle-icon-1024.png',
                  width: 64,
                  height: 64,
                ),
              ),
              const SizedBox(width: 14),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Version 1.0\nCodebreaker arcade',
                    style: GoogleFonts.nunito(
                      color: const Color(0xFFA9B0AB),
                      fontSize: 12.5,
                      height: 1.35,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SettingsGridPainter extends CustomPainter {
  const _SettingsGridPainter();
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
  bool shouldRepaint(_SettingsGridPainter oldDelegate) => false;
}

// import 'package:material_ui/material_ui.dart';
// import 'package:google_fonts/google_fonts.dart';

// class SettingsScreen extends StatelessWidget {
//   const SettingsScreen({
//     required this.themeMode,
//     required this.sound,
//     required this.haptics,
//     required this.onTheme,
//     required this.onSound,
//     required this.onHaptics,
//     this.googleConnected = false,
//     this.facebookConnected = false,
//     this.onConnectGoogle,
//     this.onConnectFacebook,
//     this.onTapDown,
//     super.key,
//   });
//   final ThemeMode themeMode;
//   final bool sound;
//   final bool haptics;
//   final ValueChanged<ThemeMode> onTheme;
//   final ValueChanged<bool> onSound;
//   final ValueChanged<bool> onHaptics;
//   final bool googleConnected;
//   final bool facebookConnected;
//   final VoidCallback? onConnectGoogle;
//   final VoidCallback? onConnectFacebook;
//   final VoidCallback? onTapDown;

//   @override
//   Widget build(BuildContext context) {
//     final colors = Theme.of(context).colorScheme;
//     return ListView(
//       padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
//       children: [
//         Text('MAKE IT YOURS', style: _eyebrow(colors.primary)),
//         const SizedBox(height: 8),
//         Text(
//           'Settings',
//           style: GoogleFonts.fredoka(
//             fontSize: 38,
//             height: 1.02,
//             color: colors.onSurface,
//           ),
//         ),
//         const SizedBox(height: 25),
//         Text('ACCOUNTS', style: _eyebrow(colors.onSurfaceVariant)),
//         const SizedBox(height: 7),
//         _accountRow(
//           context,
//           name: 'Google',
//           connected: googleConnected,
//           icon: Icons.g_mobiledata_rounded,
//           onConnect: onConnectGoogle,
//         ),
//         const Divider(height: 1),
//         _accountRow(
//           context,
//           name: 'Facebook',
//           connected: facebookConnected,
//           icon: Icons.facebook_rounded,
//           onConnect: onConnectFacebook,
//         ),
//         const Divider(height: 1),
//         const SizedBox(height: 22),
//         Text('APPEARANCE', style: _eyebrow(colors.onSurfaceVariant)),
//         const SizedBox(height: 7),
//         Listener(
//           onPointerDown: (_) => onTapDown?.call(),
//           child: SwitchListTile.adaptive(
//             contentPadding: EdgeInsets.zero,
//             value: themeMode == ThemeMode.dark,
//             onChanged: (value) =>
//                 onTheme(value ? ThemeMode.dark : ThemeMode.light),
//             secondary: Icon(
//               themeMode == ThemeMode.dark
//                   ? Icons.dark_mode_rounded
//                   : Icons.light_mode_rounded,
//             ),
//             title: const Text('Dark theme'),
//             subtitle: Text(themeMode == ThemeMode.dark ? 'On' : 'Off'),
//           ),
//         ),
//         const Divider(height: 1),
//         const SizedBox(height: 22),
//         Text('FEEDBACK', style: _eyebrow(colors.onSurfaceVariant)),
//         const SizedBox(height: 7),
//         Listener(
//           onPointerDown: (_) => onTapDown?.call(),
//           child: SwitchListTile.adaptive(
//             contentPadding: EdgeInsets.zero,
//             value: sound,
//             onChanged: onSound,
//             secondary: const Icon(Icons.volume_up_rounded),
//             title: const Text('Sound'),
//             subtitle: const Text('Background music and game sounds'),
//           ),
//         ),
//         const Divider(height: 1),
//         Listener(
//           onPointerDown: (_) => onTapDown?.call(),
//           child: SwitchListTile.adaptive(
//             contentPadding: EdgeInsets.zero,
//             value: haptics,
//             onChanged: onHaptics,
//             secondary: const Icon(Icons.vibration_rounded),
//             title: const Text('Haptics'),
//             subtitle: const Text('Button taps and round results'),
//           ),
//         ),
//         const Divider(height: 1),
//         const SizedBox(height: 26),
//         Text('ABOUT', style: _eyebrow(colors.onSurfaceVariant)),
//         const SizedBox(height: 13),
//         Row(
//           children: [
//             Container(
//               width: 42,
//               height: 42,
//               decoration: BoxDecoration(
//                 color: colors.primaryContainer,
//                 borderRadius: BorderRadius.circular(13),
//               ),
//               child: Icon(
//                 Icons.grid_4x4_rounded,
//                 color: colors.onPrimaryContainer,
//               ),
//             ),
//             const SizedBox(width: 12),
//             Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   'NumRiddle',
//                   style: Theme.of(context).textTheme.titleMedium,
//                 ),
//                 Text(
//                   'Version 1.0 · Codebreaker arcade',
//                   style: Theme.of(context).textTheme.bodySmall
//                       ?.copyWith(color: colors.onSurfaceVariant),
//                 ),
//               ],
//             ),
//           ],
//         ),
//       ],
//     );
//   }

//   TextStyle _eyebrow(Color color) => GoogleFonts.nunito(
//     fontSize: 10,
//     fontWeight: FontWeight.w700,
//     letterSpacing: 0.7,
//     color: color,
//   );

//   Widget _accountRow(
//     BuildContext context, {
//     required String name,
//     required bool connected,
//     required IconData icon,
//     required VoidCallback? onConnect,
//   }) {
//     final colors = Theme.of(context).colorScheme;
//     return ListTile(
//       contentPadding: EdgeInsets.zero,
//       leading: Icon(icon, color: connected ? colors.primary : null),
//       title: Text(name),
//       subtitle: Text(connected ? 'Connected' : 'Not connected'),
//       trailing: connected
//           ? Icon(Icons.check_circle_rounded, color: colors.primary)
//           : TextButton(onPressed: onConnect, child: Text('Connect $name')),
//     );
//   }
// }
