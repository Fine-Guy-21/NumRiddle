import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/audio/game_audio.dart';
import 'package:numriddle/core/theme/numriddle_widgets.dart';
import 'package:numriddle/core/widgets/dialogs/account_data_dialog.dart';
import 'package:numriddle/core/widgets/error_snackbar.dart';
import 'package:numriddle/data/repositories/auth_repository_impl.dart';
import 'package:numriddle/domain/entities/profile.dart';
import 'package:numriddle/domain/entities/settings_preferences.dart';
import 'package:numriddle/features/auth/application/session_controller.dart';
import 'package:numriddle/features/profile/application/records_controller.dart';
import 'package:numriddle/features/profile/application/sync_controller.dart';
import 'package:numriddle/features/settings/application/settings_controller.dart';

const _edge = Color(0xFFE5DDC9);
const _blue = Color(0xFF4F6FE8);
const _green = Color(0xFF2E9F78);

class SettingsScreen extends ConsumerStatefulWidget {
  static const routeName = 'settings';
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _connectingGoogle = false;
  bool _connectingFacebook = false;

  void _menuFeedback() {
    final prefs = ref.read(settingsControllerProvider).preferences;
    if (prefs.sound) {
      unawaited(ref.read(gameAudioProvider).play(GameSound.button));
    }
    if (prefs.haptics) {
      unawaited(HapticFeedback.selectionClick());
    }
  }

  Future<void> _connectProvider(IdentityProvider provider) async {
    final isGoogle = provider == IdentityProvider.google;
    if (isGoogle ? _connectingGoogle : _connectingFacebook) return;
    setState(() {
      if (isGoogle) {
        _connectingGoogle = true;
      } else {
        _connectingFacebook = true;
      }
    });
    try {
      final social = ref.read(authSocialDataSourceProvider);
      final token = isGoogle
          ? await social.googleIdToken()
          : await social.facebookAccessToken();
      if (token == null) return;

      final session = ref.read(sessionControllerProvider);
      final sessionCtrl = ref.read(sessionControllerProvider.notifier);

      if (session.isAccountMode) {
        await sessionCtrl.linkIdentity(provider: provider, token: token);
        return;
      }

      // Guest → sign-in flow with merge dialog when local records exist.
      final recordsCtrl = ref.read(recordsControllerProvider.notifier);
      final syncCtrl = ref.read(syncControllerProvider);
      final localRecords = ref.read(recordsControllerProvider).records;
      final providerName = isGoogle ? 'Google' : 'Facebook';

      await sessionCtrl.signInWithProvider(
        provider: provider,
        token: token,
        onBeforeCommit: () async {
          final remote = await syncCtrl.pullAll();
          if (localRecords.isEmpty) {
            await recordsCtrl.setRecords(remote.records);
            return true;
          }
          if (!mounted) return false;
          final choice = await showDialog<AccountDataChoice>(
            context: context,
            barrierDismissible: false,
            barrierColor: const Color(0x99171A18),
            builder: (_) => NrAccountDataDialog(
              providerName: providerName,
              localCount: localRecords.length,
              accountCount: remote.records.length,
            ),
          );
          if (choice == null || choice == AccountDataChoice.keepLocal) {
            return false;
          }
          if (choice == AccountDataChoice.merge) {
            await syncCtrl.push(localRecords);
            final merged = <String, dynamic>{};
            // Simple merge — local wins on collision.
            final combined = [...remote.records];
            final ids = combined.map((r) => r.clientId).toSet();
            for (final r in localRecords) {
              if (!ids.contains(r.clientId)) combined.add(r);
            }
            merged.clear();
            await recordsCtrl.setRecords(combined);
          } else {
            await recordsCtrl.setRecords(remote.records);
          }
          return true;
        },
      );
    } on Object catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) {
        setState(() {
          if (isGoogle) {
            _connectingGoogle = false;
          } else {
            _connectingFacebook = false;
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(settingsControllerProvider).preferences;
    final session = ref.watch(sessionControllerProvider);
    final colors = Theme.of(context).colorScheme;

    return Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _SettingsGrid())),
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
          children: [
            const _SettingsHero(),
            const SizedBox(height: 22),
            Text('APPEARANCE', style: _eyebrow(colors.onSurfaceVariant)),
            const SizedBox(height: 10),
            _ThemeToggle(
              mode: prefs.themeMode,
              onChanged: (mode) {
                _menuFeedback();
                unawaited(
                  ref
                      .read(settingsControllerProvider.notifier)
                      .setThemeMode(mode),
                );
              },
            ),
            const SizedBox(height: 18),
            Text('FEEDBACK', style: _eyebrow(colors.onSurfaceVariant)),
            const SizedBox(height: 10),
            _ToggleCard(
              icon: Icons.volume_up_rounded,
              accent: _blue,
              label: 'Sound',
              description: 'Music and effect audio.',
              value: prefs.sound,
              onChanged: (v) {
                _menuFeedback();
                unawaited(
                  ref.read(settingsControllerProvider.notifier).setSound(v),
                );
              },
            ),
            const SizedBox(height: 10),
            _ToggleCard(
              icon: Icons.vibration_rounded,
              accent: _green,
              label: 'Haptics',
              description: 'Subtle vibration on taps.',
              value: prefs.haptics,
              onChanged: (v) {
                _menuFeedback();
                unawaited(
                  ref.read(settingsControllerProvider.notifier).setHaptics(v),
                );
              },
            ),
            const SizedBox(height: 18),
            Text('ACCOUNT', style: _eyebrow(colors.onSurfaceVariant)),
            const SizedBox(height: 10),
            if (!session.hasGoogle)
              _ProviderCard(
                icon: Icons.g_mobiledata_rounded,
                accent: const Color(0xFFDB4437),
                label: 'Connect Google',
                description: session.isAccountMode
                    ? 'Link Google to this account.'
                    : 'Sign in to sync your progress.',
                loading: _connectingGoogle,
                onTap: () => _connectProvider(IdentityProvider.google),
              )
            else
              const _ConnectedCard(
                icon: Icons.g_mobiledata_rounded,
                accent: Color(0xFFDB4437),
                label: 'Google',
              ),
            const SizedBox(height: 10),
            if (!session.hasFacebook)
              _ProviderCard(
                icon: Icons.facebook_rounded,
                accent: const Color(0xFF1877F2),
                label: 'Connect Facebook',
                description: 'Coming soon on this build.',
                loading: _connectingFacebook,
                disabled: true,
                onTap: () {},
              )
            else
              const _ConnectedCard(
                icon: Icons.facebook_rounded,
                accent: Color(0xFF1877F2),
                label: 'Facebook',
              ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- hero
class _SettingsHero extends StatelessWidget {
  const _SettingsHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF171B20), Color(0xFF222436), Color(0xFF2D2643)],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(color: Color(0x55373531), offset: Offset(0, 6)),
        ],
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _HeroGrid())),
          Positioned(
            right: 4,
            bottom: -8,
            child: NrMascot(
              pose: NrPose.wave,
              size: 130,
              semanticLabel: 'NumRiddle mascot',
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SETTINGS',
                  style: GoogleFonts.nunito(
                    color: const Color(0xFFFFB15C),
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tune it your\nway.',
                  style: GoogleFonts.fredoka(
                    fontSize: 26,
                    height: 1.05,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFFBF8F1),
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

// ------------------------------------------------------------ theme toggle
class _ThemeToggle extends StatelessWidget {
  const _ThemeToggle({required this.mode, required this.onChanged});
  final AppThemeMode mode;
  final ValueChanged<AppThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    final border = dark ? colors.outline : _edge;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: dark ? colors.surfaceContainerHighest : const Color(0xFFFFFEFA),
        border: Border.all(color: border, width: 2),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: border, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Expanded(
            child: _ThemeOption(
              icon: Icons.wb_sunny_rounded,
              label: 'Light',
              selected: mode == AppThemeMode.light,
              onTap: () => onChanged(AppThemeMode.light),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _ThemeOption(
              icon: Icons.nights_stay_rounded,
              label: 'Dark',
              selected: mode == AppThemeMode.dark,
              onTap: () => onChanged(AppThemeMode.dark),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label theme',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 48,
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(
                    colors: [Color(0xFFED713E), Color(0xFFFFB15C)],
                  )
                : null,
            borderRadius: BorderRadius.circular(14),
            boxShadow: selected
                ? const [
                    BoxShadow(color: Color(0xFFA9471F), offset: Offset(0, 3)),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? const Color(0xFF171A18)
                    : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: GoogleFonts.fredoka(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: selected ? const Color(0xFF171A18) : colors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------- toggle card
class _ToggleCard extends StatelessWidget {
  const _ToggleCard({
    required this.icon,
    required this.accent,
    required this.label,
    required this.description,
    required this.value,
    required this.onChanged,
  });
  final IconData icon;
  final Color accent;
  final String label;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final border = dark ? colors.outline : _edge;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? colors.surfaceContainerHighest : const Color(0xFFFFFEFA),
        border: Border.all(color: border, width: 2),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: border, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: Color.lerp(accent, Colors.black, 0.35)!,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.fredoka(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                Text(
                  description,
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
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

// --------------------------------------------------------- provider card
class _ProviderCard extends StatelessWidget {
  const _ProviderCard({
    required this.icon,
    required this.accent,
    required this.label,
    required this.description,
    required this.loading,
    required this.onTap,
    this.disabled = false,
  });
  final IconData icon;
  final Color accent;
  final String label;
  final String description;
  final bool loading;
  final VoidCallback onTap;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final border = dark ? colors.outline : _edge;
    final enabled = !disabled && !loading;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: disabled ? 0.5 : 1,
        child: GestureDetector(
          onTap: enabled ? onTap : null,
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: dark
                  ? colors.surfaceContainerHighest
                  : const Color(0xFFFFFEFA),
              border: Border.all(color: border, width: 2),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [BoxShadow(color: border, offset: const Offset(0, 4))],
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: Color.lerp(accent, Colors.black, 0.35)!,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: GoogleFonts.fredoka(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                        ),
                      ),
                      Text(
                        description,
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
                if (loading)
                  const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  )
                else
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.onSurface,
                    size: 28,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ConnectedCard extends StatelessWidget {
  const _ConnectedCard({
    required this.icon,
    required this.accent,
    required this.label,
  });
  final IconData icon;
  final Color accent;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        border: Border.all(color: accent.withValues(alpha: 0.55), width: 2),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.fredoka(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _green,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_rounded, color: Colors.white, size: 16),
                const SizedBox(width: 4),
                Text(
                  'LINKED',
                  style: GoogleFonts.nunito(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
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

// ---------------------------------------------------------------- helpers
TextStyle _eyebrow(Color color) => GoogleFonts.nunito(
  color: color,
  fontSize: 10,
  fontWeight: FontWeight.w900,
  letterSpacing: 0.8,
);

class _SettingsGrid extends CustomPainter {
  const _SettingsGrid();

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
  bool shouldRepaint(_SettingsGrid oldDelegate) => false;
}

class _HeroGrid extends CustomPainter {
  const _HeroGrid();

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
  }

  @override
  bool shouldRepaint(_HeroGrid oldDelegate) => false;
}
