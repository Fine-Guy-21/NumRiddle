import 'package:numriddle/domain/entities/feedback_mode.dart';
import 'package:numriddle/domain/entities/match_room.dart';

abstract class MatchRepository {
  Future<MatchRoom> createRoom({required FeedbackMode mode});

  /// Joins a room by code. Returns the match id of the joined room.
  Future<String> joinRoom(String roomCode);

  Future<MatchConnection> connectMatch(String matchId);
}

abstract class MatchConnection {
  Stream<Object?> get stream;
  void send(String data);
  Future<void> close();
}
