import 'package:numriddle/shared/domain/feedback_mode.dart';
import 'package:uuid/uuid.dart';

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

  Map<String, Object> toJson() => {
    'clientId': clientId,
    'mode': mode.name,
    'won': won,
    'attempts': attempts,
    'durationSeconds': duration.inSeconds,
    'finishedAt': finishedAt.toUtc().toIso8601String(),
  };

  factory GameRecord.fromJson(Map<String, dynamic> json) => GameRecord(
    clientId: json['clientId'] as String?,
    mode: FeedbackMode.values.byName(json['mode'] as String),
    won: json['won'] as bool,
    attempts: json['attempts'] as int,
    duration: Duration(seconds: json['durationSeconds'] as int),
    finishedAt: DateTime.parse(json['finishedAt'] as String),
  );
}

List<GameRecord> mergeGameRecords(
  Iterable<GameRecord> local,
  Iterable<GameRecord> remote,
) {
  final merged = {for (final record in local) record.clientId: record};
  for (final record in remote) {
    merged.putIfAbsent(record.clientId, () => record);
  }
  return merged.values.toList();
}
