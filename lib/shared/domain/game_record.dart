import 'package:numriddle/shared/domain/feedback_mode.dart';

class GameRecord {
  const GameRecord({
    required this.mode,
    required this.won,
    required this.attempts,
    required this.duration,
    required this.finishedAt,
  });

  final FeedbackMode mode;
  final bool won;
  final int attempts;
  final Duration duration;
  final DateTime finishedAt;

  Map<String, Object> toJson() => {
    'mode': mode.name,
    'won': won,
    'attempts': attempts,
    'durationSeconds': duration.inSeconds,
    'finishedAt': finishedAt.toIso8601String(),
  };

  factory GameRecord.fromJson(Map<String, dynamic> json) => GameRecord(
    mode: FeedbackMode.values.byName(json['mode'] as String),
    won: json['won'] as bool,
    attempts: json['attempts'] as int,
    duration: Duration(seconds: json['durationSeconds'] as int),
    finishedAt: DateTime.parse(json['finishedAt'] as String),
  );
}
