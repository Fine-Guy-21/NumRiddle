import 'package:numriddle/domain/entities/session.dart';

class SessionModel {
  const SessionModel({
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

  factory SessionModel.fromJson(Map<String, dynamic> json) => SessionModel(
    userId: json['userId'] as String,
    deviceId: json['deviceId'] as String,
    accessToken: json['accessToken'] as String,
    refreshToken: json['refreshToken'] as String,
    accessExpiresAt: DateTime.parse(json['accessExpiresAt'] as String),
    refreshExpiresAt: json['refreshExpiresAt'] != null
        ? DateTime.parse(json['refreshExpiresAt'] as String)
        : null,
    displayName: json['displayName'] as String?,
    email: json['email'] as String?,
    pictureUrl: json['pictureUrl'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'deviceId': deviceId,
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'accessExpiresAt': accessExpiresAt.toIso8601String(),
    if (refreshExpiresAt != null)
      'refreshExpiresAt': refreshExpiresAt!.toIso8601String(),
    if (displayName != null) 'displayName': displayName,
    if (email != null) 'email': email,
    if (pictureUrl != null) 'pictureUrl': pictureUrl,
  };

  Session toEntity() => Session(
    userId: userId,
    deviceId: deviceId,
    accessToken: accessToken,
    refreshToken: refreshToken,
    accessExpiresAt: accessExpiresAt,
    refreshExpiresAt: refreshExpiresAt,
    displayName: displayName,
    email: email,
    pictureUrl: pictureUrl,
  );

  final String userId;
  final String deviceId;
  final String accessToken;
  final String refreshToken;
  final DateTime accessExpiresAt;
  final DateTime? refreshExpiresAt;
  final String? displayName;
  final String? email;
  final String? pictureUrl;
}
