import 'dart:async';

import 'package:numriddle/features/multiplayer/domain/entities/match_room.dart';

abstract interface class MatchRepository {
  Future<String> get userId;

  Future<MatchRoom> createRoom();

  Future<String> joinRoom(String roomCode);

  Future<MatchConnection> connectMatch(String matchId);
}

abstract interface class MatchConnection {
  Stream<Object?> get stream;

  void send(String data);

  Future<void> close();
}
