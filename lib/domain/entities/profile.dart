/// Identity providers supported by the backend (`IdentityProvider` Prisma enum).
enum IdentityProvider {
  apple,
  facebook,
  google,
  oidc;

  String get wire => switch (this) {
    IdentityProvider.apple => 'APPLE',
    IdentityProvider.facebook => 'FACEBOOK',
    IdentityProvider.google => 'GOOGLE',
    IdentityProvider.oidc => 'OIDC',
  };

  static IdentityProvider? tryFromWire(String value) => switch (value) {
    'APPLE' => IdentityProvider.apple,
    'FACEBOOK' => IdentityProvider.facebook,
    'GOOGLE' => IdentityProvider.google,
    'OIDC' => IdentityProvider.oidc,
    _ => null,
  };
}

enum ProfileKind { guest, account }

/// Profile returned by `GET /api/v1/me`.
class Profile {
  const Profile({
    required this.id,
    required this.kind,
    this.displayName,
    this.avatarKey,
    this.avatarUrl,
    this.createdAt,
    this.connectedProviders = const {},
  });

  final String id;
  final ProfileKind kind;
  final String? displayName;
  final String? avatarKey;
  final String? avatarUrl;
  final DateTime? createdAt;
  final Set<IdentityProvider> connectedProviders;

  bool get isAccount => kind == ProfileKind.account;
  bool get hasGoogle => connectedProviders.contains(IdentityProvider.google);
  bool get hasFacebook =>
      connectedProviders.contains(IdentityProvider.facebook);

  Profile copyWith({
    ProfileKind? kind,
    String? displayName,
    String? avatarKey,
    String? avatarUrl,
    DateTime? createdAt,
    Set<IdentityProvider>? connectedProviders,
  }) => Profile(
    id: id,
    kind: kind ?? this.kind,
    displayName: displayName ?? this.displayName,
    avatarKey: avatarKey ?? this.avatarKey,
    avatarUrl: avatarUrl ?? this.avatarUrl,
    createdAt: createdAt ?? this.createdAt,
    connectedProviders: connectedProviders ?? this.connectedProviders,
  );
}
