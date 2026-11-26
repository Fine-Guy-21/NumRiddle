import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    required this.themeMode,
    required this.sound,
    required this.haptics,
    required this.onTheme,
    required this.onSound,
    required this.onHaptics,
    this.onTapDown,
    super.key,
  });
  final ThemeMode themeMode;
  final bool sound;
  final bool haptics;
  final ValueChanged<ThemeMode> onTheme;
  final ValueChanged<bool> onSound;
  final ValueChanged<bool> onHaptics;
  final VoidCallback? onTapDown;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
      children: [
        Text('MAKE IT YOURS', style: _eyebrow(colors.primary)),
        const SizedBox(height: 8),
        Text(
          'Settings',
          style: GoogleFonts.fredoka(
            fontSize: 38,
            height: 1.02,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 25),
        Text('APPEARANCE', style: _eyebrow(colors.onSurfaceVariant)),
        const SizedBox(height: 7),
        Listener(
          onPointerDown: (_) => onTapDown?.call(),
          child: SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: themeMode == ThemeMode.dark,
            onChanged: (value) =>
                onTheme(value ? ThemeMode.dark : ThemeMode.light),
            secondary: Icon(
              themeMode == ThemeMode.dark
                  ? Icons.dark_mode_rounded
                  : Icons.light_mode_rounded,
            ),
            title: const Text('Dark theme'),
            subtitle: Text(themeMode == ThemeMode.dark ? 'On' : 'Off'),
          ),
        ),
        const Divider(height: 1),
        const SizedBox(height: 22),
        Text('FEEDBACK', style: _eyebrow(colors.onSurfaceVariant)),
        const SizedBox(height: 7),
        Listener(
          onPointerDown: (_) => onTapDown?.call(),
          child: SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: sound,
            onChanged: onSound,
            secondary: const Icon(Icons.volume_up_rounded),
            title: const Text('Sound'),
            subtitle: const Text('Background music and game sounds'),
          ),
        ),
        const Divider(height: 1),
        Listener(
          onPointerDown: (_) => onTapDown?.call(),
          child: SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: haptics,
            onChanged: onHaptics,
            secondary: const Icon(Icons.vibration_rounded),
            title: const Text('Haptics'),
            subtitle: const Text('Button taps and round results'),
          ),
        ),
        const Divider(height: 1),
        const SizedBox(height: 26),
        Text('ABOUT', style: _eyebrow(colors.onSurfaceVariant)),
        const SizedBox(height: 13),
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.grid_4x4_rounded,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NumRiddle',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  'Version 1.0 · Codebreaker arcade',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  TextStyle _eyebrow(Color color) => GoogleFonts.nunito(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.7,
    color: color,
  );
}
