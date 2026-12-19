import 'package:numriddle/domain/entities/feedback_mode.dart';

class MatchRoom {
  const MatchRoom({
    required this.matchId,
    required this.roomCode,
    required this.mode,
    required this.status,
    required this.expiresAt,
  });

  final String matchId;
  final String roomCode;
  final FeedbackMode mode;
  final MatchStatus status;
  final DateTime expiresAt;
}

enum MatchStatus { waiting, settingSecrets, live, finished, cancelled }

extension MatchStatusWire on MatchStatus {
  /// Wire value used by the backend enum (`WAITING`, `SETTING_SECRETS`, ...).
  String get wire => switch (this) {
    MatchStatus.waiting => 'WAITING',
    MatchStatus.settingSecrets => 'SETTING_SECRETS',
    MatchStatus.live => 'LIVE',
    MatchStatus.finished => 'FINISHED',
    MatchStatus.cancelled => 'CANCELLED',
  };

  static MatchStatus fromWire(String value) => switch (value) {
    'WAITING' => MatchStatus.waiting,
    'SETTING_SECRETS' => MatchStatus.settingSecrets,
    'LIVE' => MatchStatus.live,
    'FINISHED' => MatchStatus.finished,
    'CANCELLED' => MatchStatus.cancelled,
    _ => MatchStatus.waiting,
  };
}
