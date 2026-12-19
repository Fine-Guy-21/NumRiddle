import 'package:numriddle/domain/entities/feedback_mode.dart';
import 'package:numriddle/domain/entities/game_record.dart';

/// DTO for game records.
///
/// Used for both:
/// - Local storage (`shared_preferences`), where the JSON has `finishedAt`.
/// - Sync pull responses, where the JSON has both `clientFinishedAt` (the
///   client's original timestamp) and `finishedAt` (server receive time).
///
/// `fromJson` prefers `clientFinishedAt` when present so timestamps stay
/// consistent with locally created records.
class GameRecordModel {
  const GameRecordModel({
    required this.clientId,
    required this.mode,
    required this.won,
    required this.attempts,
    required this.durationSeconds,
    required this.finishedAt,
  });

  factory GameRecordModel.fromJson(Map<String, dynamic> json) {
    final finishedAt =
        (json['clientFinishedAt'] as String?) ?? (json['finishedAt'] as String);
    return GameRecordModel(
      clientId: json['clientId'] as String,
      mode: json['mode'] as String,
      won: json['won'] as bool,
      attempts: json['attempts'] as int,
      durationSeconds: json['durationSeconds'] as int,
      finishedAt: DateTime.parse(finishedAt),
    );
  }

  factory GameRecordModel.fromEntity(GameRecord record) => GameRecordModel(
    clientId: record.clientId,
    mode: record.mode.name,
    won: record.won,
    attempts: record.attempts,
    durationSeconds: record.duration.inSeconds,
    finishedAt: record.finishedAt,
  );

  /// Sync push / local storage format.
  Map<String, dynamic> toJson() => {
    'clientId': clientId,
    'mode': mode,
    'won': won,
    'attempts': attempts,
    'durationSeconds': durationSeconds,
    'finishedAt': finishedAt.toUtc().toIso8601String(),
  };

  GameRecord toEntity() => GameRecord(
    clientId: clientId,
    mode: FeedbackMode.values.byName(mode),
    won: won,
    attempts: attempts,
    duration: Duration(seconds: durationSeconds),
    finishedAt: finishedAt,
  );

  final String clientId;
  final String mode;
  final bool won;
  final int attempts;
  final int durationSeconds;
  final DateTime finishedAt;
}
