/// A signed-in session (guest or account).
///
/// Mirrors the auth endpoints:
/// - `/auth/guest` and `/auth/refresh` return the base fields
/// - `/auth/provider` additionally returns [displayName], [email], [pictureUrl]
class Session {
  const Session({
    required this.userId,
    required this.deviceId,
    required this.accessToken,
    required this.refreshToken,
    required this.accessExpiresAt,
    this.refreshExpiresAt,
    this.displayName,
    this.email,
    this.pictureUrl,
  });

  final String userId;
  final String deviceId;
  final String accessToken;
  final String refreshToken;
  final DateTime accessExpiresAt;

  /// Null only for migrated sessions — the server enforces expiry via 401.
  final DateTime? refreshExpiresAt;

  // Populated only by provider sign-in.
  final String? displayName;
  final String? email;
  final String? pictureUrl;

  bool get isAccessExpired => DateTime.now().isAfter(accessExpiresAt);

  Session copyWith({
    String? userId,
    String? deviceId,
    String? accessToken,
    String? refreshToken,
    DateTime? accessExpiresAt,
    Object? refreshExpiresAt = _sentinel,
    Object? displayName = _sentinel,
    Object? email = _sentinel,
    Object? pictureUrl = _sentinel,
  }) => Session(
    userId: userId ?? this.userId,
    deviceId: deviceId ?? this.deviceId,
    accessToken: accessToken ?? this.accessToken,
    refreshToken: refreshToken ?? this.refreshToken,
    accessExpiresAt: accessExpiresAt ?? this.accessExpiresAt,
    refreshExpiresAt: identical(refreshExpiresAt, _sentinel)
        ? this.refreshExpiresAt
        : refreshExpiresAt as DateTime?,
    displayName: identical(displayName, _sentinel)
        ? this.displayName
        : displayName as String?,
    email: identical(email, _sentinel) ? this.email : email as String?,
    pictureUrl: identical(pictureUrl, _sentinel)
        ? this.pictureUrl
        : pictureUrl as String?,
  );
}

const Object _sentinel = Object();
