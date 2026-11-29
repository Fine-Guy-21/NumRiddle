import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:numriddle/features/multiplayer/data/multiplayer_api.dart';
import 'package:numriddle/features/multiplayer/domain/entities/match_room.dart';
import 'package:numriddle/features/multiplayer/domain/repositories/match_repository.dart';

class MatchRepositoryImpl implements MatchRepository {
  const MatchRepositoryImpl(this._api);

  final MultiplayerApi _api;

  @override
  Future<String> get userId => _api.userId;

  @override
  Future<MatchRoom> createRoom() async {
    final response = await _api.createRoom();
    return MatchRoom(
      matchId: response['matchId'] as String,
      roomCode: response['roomCode'] as String,
    );
  }

  @override
  Future<String> joinRoom(String roomCode) async {
    final response = await _api.joinRoom(roomCode);
    return response['matchId'] as String;
  }

  @override
  Future<MatchConnection> connectMatch(String matchId) async =>
      _WebSocketMatchConnection(await _api.connectMatch(matchId));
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
