import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/audio/game_audio.dart';
import 'package:numriddle/core/router/route_names.dart';
import 'package:numriddle/core/theme/numriddle_nav.dart';

// PENDING (built in later batches):
import 'package:numriddle/features/auth/application/session_controller.dart';
import 'package:numriddle/features/auth/presentation/login_screen.dart';
import 'package:numriddle/features/settings/application/settings_controller.dart';
import 'package:numriddle/features/splash/presentation/splash_screen.dart';
import 'package:numriddle/features/home/presentation/home_screen.dart';
import 'package:numriddle/features/how_to_play/presentation/how_to_play_screen.dart';
import 'package:numriddle/features/profile/presentation/profile_screen.dart';
import 'package:numriddle/features/settings/presentation/settings_screen.dart';
import 'package:numriddle/features/single_player/presentation/game_screen.dart';
import 'package:numriddle/features/multiplayer/presentation/multiplayer_screen.dart';
import 'package:numriddle/features/multiplayer/presentation/duel_screen.dart';
import 'package:numriddle/domain/entities/feedback_mode.dart';
import 'package:numriddle/domain/entities/session_state.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen<SessionState>(
    sessionControllerProvider,
    (_, _) => refresh.value++,
  );
  final router = GoRouter(
    initialLocation: RouteNames.splashPath,
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionControllerProvider);
      final loc = state.matchedLocation;

      // Splash phase — let the splash animation play.
      if (!session.splashComplete) {
        return loc == RouteNames.splashPath ? null : RouteNames.splashPath;
      }

      // Splash done, needs onboarding.
      if (session.needsOnboarding) {
        return loc == RouteNames.loginPath ? null : RouteNames.loginPath;
      }

      // Onboarded — keep user off splash/login.
      if (loc == RouteNames.splashPath || loc == RouteNames.loginPath) {
        return RouteNames.playPath;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: RouteNames.splashPath,
        name: RouteNames.splash,
        builder: (_, _) => const SplashScreen(),
      ),
      GoRoute(
        path: RouteNames.loginPath,
        name: RouteNames.login,
        builder: (_, _) => const LoginScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) =>
            _AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.playPath,
                name: RouteNames.play,
                builder: (_, _) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.howToPlayPath,
                name: RouteNames.howToPlay,
                builder: (_, _) => const HowToPlayScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.settingsPath,
                name: RouteNames.settings,
                builder: (_, _) => const SettingsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.profilePath,
                name: RouteNames.profile,
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.gamePath,
        name: RouteNames.game,
        builder: (_, state) {
          final modeName = state.pathParameters['mode']!;
          final mode = FeedbackMode.values.byName(modeName);
          return GameScreen(mode: mode);
        },
      ),
      GoRoute(
        path: RouteNames.multiplayerPath,
        name: RouteNames.multiplayer,
        builder: (_, _) => const MultiplayerScreen(),
      ),
      GoRoute(
        path: RouteNames.duelPath,
        name: RouteNames.duel,
        builder: (_, state) {
          final matchId = state.pathParameters['matchId']!;
          final seat = int.parse(state.uri.queryParameters['seat']!);
          final roomCode = state.uri.queryParameters['roomCode'];
          return DuelScreen(matchId: matchId, seat: seat, roomCode: roomCode);
        },
      ),
    ],
  );
  ref.onDispose(() {
    refresh.dispose();
    router.dispose();
  });
  return router;
});

/// The shell wrapping the four bottom-nav tabs.
///
/// Reads sound/haptics from the settings controller so the tap feedback stays
/// in sync with the user's preferences.
class _AppShell extends ConsumerWidget {
  const _AppShell({required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final audio = ref.read(gameAudioProvider);

    void feedback() {
      if (settings.preferences.sound) unawaited(audio.play(GameSound.button));
      if (settings.preferences.haptics) {
        unawaited(HapticFeedback.selectionClick());
      }
    }

    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 80),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: navigationShell,
            ),
          ),
        ),
      ),
      bottomNavigationBar: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: NrBottomBar(
            selectedIndex: navigationShell.currentIndex,
            onTapDown: feedback,
            onSelected: navigationShell.goBranch,
          ),
        ),
      ),
    );
  }
}
