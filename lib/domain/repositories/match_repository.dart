import 'package:numriddle/domain/entities/feedback_mode.dart';
import 'package:numriddle/domain/entities/match_room.dart';

abstract class MatchRepository {
  Future<MatchRoom> createRoom({required FeedbackMode mode});

  /// Joins a room by code. Returns the match id of the joined room.
  Future<String> joinRoom(String roomCode);

  Future<MatchConnection> connectMatch(String matchId);

  /// Notifies the server that the current user left the match. The server
  /// discards the room when the host leaves alone, or promotes the remaining
  /// player to host otherwise.
  Future<void> leaveMatch(String matchId);

  /// Starts a new round in the same room with the same opponent after a
  /// completed match.
  Future<void> rematch(String matchId);
}

abstract class MatchConnection {
  Stream<Object?> get stream;
  void send(String data);
  Future<void> close();
}
