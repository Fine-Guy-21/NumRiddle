import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numriddle/features/multiplayer/data/multiplayer_api.dart';
import 'package:numriddle/features/multiplayer/data/repositories/match_repository_impl.dart';

void main() {
  test('createRoom maps the API response to a domain room', () async {
    final repository = MatchRepositoryImpl(_FakeMultiplayerApi());

    final room = await repository.createRoom();

    expect(room.matchId, 'match-123');
    expect(room.roomCode, 'A1B2C3');
  });

  test('joinRoom returns the domain match identifier', () async {
    final repository = MatchRepositoryImpl(_FakeMultiplayerApi());

    final matchId = await repository.joinRoom('A1B2C3');

    expect(matchId, 'match-123');
  });
}

class _FakeMultiplayerApi extends MultiplayerApi {
  _FakeMultiplayerApi() : super(dio: Dio());

  @override
  Future<Map<String, dynamic>> createRoom() async => {
    'matchId': 'match-123',
    'roomCode': 'A1B2C3',
  };

  @override
  Future<Map<String, dynamic>> joinRoom(String roomCode) async => {
    'matchId': 'match-123',
  };
}
