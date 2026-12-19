import 'package:numriddle/domain/entities/profile.dart';

/// DTO for the `user` object returned by `GET /api/v1/me`.
///
/// Server shape:
/// `{ id, kind, displayName, avatarKey, avatarUrl, createdAt, identities: [{ provider }] }`
class ProfileModel {
  const ProfileModel({
    required this.id,
    required this.kind,
    this.displayName,
    this.avatarKey,
    this.avatarUrl,
    this.createdAt,
    this.identityProviders = const [],
  });

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    final identities = (json['identities'] as List?) ?? const [];
    return ProfileModel(
      id: json['id'] as String,
      kind: json['kind'] as String,
      displayName: json['displayName'] as String?,
      avatarKey: json['avatarKey'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : null,
      identityProviders: identities
          .whereType<Map>()
          .map((m) => m['provider'])
          .whereType<String>()
          .toList(),
    );
  }

  Profile toEntity() => Profile(
    id: id,
    kind: kind == 'ACCOUNT' ? ProfileKind.account : ProfileKind.guest,
    displayName: displayName,
    avatarKey: avatarKey,
    avatarUrl: avatarUrl,
    createdAt: createdAt,
    connectedProviders: identityProviders
        .map(IdentityProvider.tryFromWire)
        .whereType<IdentityProvider>()
        .toSet(),
  );

  final String id;
  final String kind;
  final String? displayName;
  final String? avatarKey;
  final String? avatarUrl;
  final DateTime? createdAt;
  final List<String> identityProviders;
}
