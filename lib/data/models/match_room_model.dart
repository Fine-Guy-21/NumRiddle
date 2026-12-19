import 'package:numriddle/domain/entities/feedback_mode.dart';
import 'package:numriddle/domain/entities/match_room.dart';

class MatchRoomModel {
  const MatchRoomModel({
    required this.matchId,
    required this.roomCode,
    required this.mode,
    required this.status,
    required this.expiresAt,
  });

  factory MatchRoomModel.fromJson(Map<String, dynamic> json) => MatchRoomModel(
    matchId: json['matchId'] as String,
    roomCode: json['roomCode'] as String,
    mode: json['mode'] as String,
    status: json['status'] as String,
    expiresAt: DateTime.parse(json['expiresAt'] as String),
  );

  MatchRoom toEntity() => MatchRoom(
    matchId: matchId,
    roomCode: roomCode,
    mode: FeedbackMode.values.byName(mode),
    status: MatchStatusWire.fromWire(status),
    expiresAt: expiresAt,
  );

  final String matchId;
  final String roomCode;
  final String mode;
  final String status;
  final DateTime expiresAt;
}
