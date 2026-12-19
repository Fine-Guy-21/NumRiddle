abstract final class ApiEndpoints {
  static const guestSession = '/api/v1/auth/guest';
  static const refreshSession = '/api/v1/auth/refresh';
  static const logoutSession = '/api/v1/auth/logout';
  static const linkIdentity = '/api/v1/auth/link';
  static const providerSession = '/api/v1/auth/provider';
  static const profile = '/api/v1/me';
  static const avatar = '/api/v1/me/avatar';
  static const syncPush = '/api/v1/sync/push';
  static const syncPull = '/api/v1/sync/pull';
  static const matches = '/api/v1/matches';
  static const joinMatch = '/api/v1/matches/join';

  static String realtimeTicket(String matchId) =>
      '$matches/$matchId/realtime-ticket';

  static String leaveMatch(String matchId) => '$matches/$matchId/leave';

  static String rematch(String matchId) => '$matches/$matchId/rematch';
}
