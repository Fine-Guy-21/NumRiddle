import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numriddle/core/network/debug_http_log_interceptor.dart';

void main() {
  test('logs endpoint and payload while redacting tokens', () async {
    final lines = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..interceptors.add(DebugHttpLogInterceptor())
      ..httpClientAdapter = _FakeAdapter();

    try {
      await dio.post<Map<String, dynamic>>(
        '/api/v1/auth/provider',
        data: {'provider': 'GOOGLE', 'token': 'identity-token-secret'},
      );
    } finally {
      dio.close(force: true);
      debugPrint = originalDebugPrint;
    }

    final output = lines.join('\n');
    expect(output, contains('POST /api/v1/auth/provider'));
    expect(output, contains('"provider": "GOOGLE"'));
    expect(output, contains('[REDACTED]'));
    expect(output, contains('200 POST /api/v1/auth/provider'));
    expect(output, contains('"ok": true'));
    expect(output, isNot(contains('identity-token-secret')));
    expect(output, isNot(contains('response-token-secret')));
  });

  test('logs socket frames without exposing guesses', () {
    final lines = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');

    DebugHttpLogInterceptor.logSocket('SEND', 'ws://match/123', {
      'type': 'guess',
      'guess': '1234',
    });

    debugPrint = originalDebugPrint;
    final output = lines.join('\n');
    expect(output, contains('[WS] SEND ws://match/123'));
    expect(output, contains('"type": "guess"'));
    expect(output, isNot(contains('1234')));
  });
}

class _FakeAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    '{"accessToken":"response-token-secret","ok":true}',
    200,
    headers: {
      Headers.contentTypeHeader: ['application/json; charset=utf-8'],
    },
  );

  @override
  void close({bool force = false}) {}
}
