import 'package:uuid/uuid.dart';

import 'package:numriddle/domain/entities/feedback_mode.dart';

/// One finished round. Immutable. No JSON knowledge (see GameRecordModel in
/// the data layer).
class GameRecord {
  GameRecord({
    String? clientId,
    required this.mode,
    required this.won,
    required this.attempts,
    required this.duration,
    required this.finishedAt,
  }) : clientId = clientId ?? const Uuid().v4();

  final String clientId;
  final FeedbackMode mode;
  final bool won;
  final int attempts;
  final Duration duration;
  final DateTime finishedAt;

  GameRecord copyWith({
    String? clientId,
    FeedbackMode? mode,
    bool? won,
    int? attempts,
    Duration? duration,
    DateTime? finishedAt,
  }) => GameRecord(
    clientId: clientId ?? this.clientId,
    mode: mode ?? this.mode,
    won: won ?? this.won,
    attempts: attempts ?? this.attempts,
    duration: duration ?? this.duration,
    finishedAt: finishedAt ?? this.finishedAt,
  );
}
