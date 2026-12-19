abstract final class RouteNames {
  // Auth
  static const splash = 'splash';
  static const splashPath = '/splash';
  static const login = 'login';
  static const loginPath = '/login';

  // Shell tabs
  static const play = 'play';
  static const playPath = '/';
  static const howToPlay = 'how-to-play';
  static const howToPlayPath = '/how-to-play';
  static const settings = 'settings';
  static const settingsPath = '/settings';
  static const profile = 'profile';
  static const profilePath = '/profile';

  // Single player
  static const game = 'game';
  static const gamePath = '/game/:mode';
  static String gamePathFor(String mode) => '/game/$mode';

  // Multiplayer
  static const multiplayer = 'multiplayer';
  static const multiplayerPath = '/multiplayer';
  static const duel = 'duel';
  static const duelPath = '/duel/:matchId';
  static String duelPathFor(
    String matchId, {
    required int seat,
    String? roomCode,
  }) {
    final q = {'seat': '$seat', if (roomCode != null) 'roomCode': roomCode};
    return Uri(path: '/duel/$matchId', queryParameters: q).toString();
  }
}
