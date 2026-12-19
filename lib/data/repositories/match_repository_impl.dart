import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'package:numriddle/core/network/dio_client.dart';
import 'package:numriddle/data/datasources/auth_session_manager.dart';
import 'package:numriddle/data/datasources/match_remote_datasource.dart';
import 'package:numriddle/data/models/match_room_model.dart';
import 'package:numriddle/data/repositories/auth_repository_impl.dart';
import 'package:numriddle/domain/entities/feedback_mode.dart';
import 'package:numriddle/domain/entities/match_room.dart';
import 'package:numriddle/domain/repositories/match_repository.dart';

class MatchRepositoryImpl implements MatchRepository {
  MatchRepositoryImpl(this._remote, this._sessionManager);
  final MatchRemoteDataSource _remote;
  final AuthSessionManager _sessionManager;

  @override
  Future<MatchRoom> createRoom({required FeedbackMode mode}) async {
    final json = await _sessionManager.authorized(
      (token) => _remote.createRoom(accessToken: token),
    );
    return MatchRoomModel.fromJson(json).toEntity();
  }

  @override
  Future<String> joinRoom(String roomCode) async {
    final json = await _sessionManager.authorized(
      (token) => _remote.joinRoom(accessToken: token, roomCode: roomCode),
    );
    return json['matchId'] as String;
  }

  @override
  Future<void> leaveMatch(String matchId) async {
    await _sessionManager.authorized(
      (token) => _remote.leaveMatch(accessToken: token, matchId: matchId),
    );
  }

  @override
  Future<void> rematch(String matchId) async {
    await _sessionManager.authorized(
      (token) => _remote.rematch(accessToken: token, matchId: matchId),
    );
  }

  @override
  Future<MatchConnection> connectMatch(String matchId) async {
    final channel = await _sessionManager.authorized(
      (token) => _remote.connectMatch(accessToken: token, matchId: matchId),
    );
    return _WebSocketMatchConnection(channel);
  }
}

class _WebSocketMatchConnection implements MatchConnection {
  const _WebSocketMatchConnection(this._channel);
  final WebSocketChannel _channel;

  @override
  Stream<Object?> get stream => _channel.stream;

  @override
  void send(String data) => _channel.sink.add(data);

  @override
  Future<void> close() => _channel.sink.close();
}

final matchRepositoryProvider = Provider<MatchRepository>((ref) {
  return MatchRepositoryImpl(
    MatchRemoteDataSource(ref.watch(dioProvider)),
    ref.watch(authSessionManagerProvider),
  );
});
