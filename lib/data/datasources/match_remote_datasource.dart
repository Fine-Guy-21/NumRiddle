import 'package:dio/dio.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'package:numriddle/core/error/error_handler.dart';
import 'package:numriddle/core/network/api_endpoints.dart';
import 'package:numriddle/core/network/debug_http_log_interceptor.dart';

class MatchRemoteDataSource {
  MatchRemoteDataSource(this._dio);
  final Dio _dio;

  Future<Map<String, dynamic>> createRoom({required String accessToken}) =>
      guardDio(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.matches,
          data: const {'mode': 'logicGuess'},
          options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
        );
        return Map<String, dynamic>.from(res.data!);
      });

  Future<Map<String, dynamic>> joinRoom({
    required String accessToken,
    required String roomCode,
  }) => guardDio(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.joinMatch,
      data: {'roomCode': roomCode},
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
    return Map<String, dynamic>.from(res.data!);
  });

  Future<void> leaveMatch({
    required String accessToken,
    required String matchId,
  }) => guardDio(() async {
    await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.leaveMatch(matchId),
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
  });

  Future<void> rematch({
    required String accessToken,
    required String matchId,
  }) => guardDio(() async {
    await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.rematch(matchId),
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
  });

  Future<WebSocketChannel> connectMatch({
    required String accessToken,
    required String matchId,
  }) async {
    final ticket = await guardDio(() async {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.realtimeTicket(matchId),
        options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
      );
      return Map<String, dynamic>.from(res.data!);
    });
    final websocketUrl = ticket['websocketUrl'] as String;
    DebugHttpLogInterceptor.logSocket('CONNECT', websocketUrl, {
      'subprotocols': ticket['subprotocols'],
    });
    try {
      final channel = WebSocketChannel.connect(
        Uri.parse(websocketUrl),
        protocols: List<String>.from(ticket['subprotocols'] as List),
      );
      await channel.ready;
      DebugHttpLogInterceptor.logSocket('CONNECTED', websocketUrl, {
        'status': 'connected',
      });
      return channel;
    } on Object catch (error) {
      DebugHttpLogInterceptor.logSocket('CONNECT FAILED', websocketUrl, {
        'errorType': error.runtimeType.toString(),
      });
      rethrow;
    }
  }
}
