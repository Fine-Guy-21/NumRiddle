import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numriddle/core/error/failure.dart';
import 'package:numriddle/core/network/error_mapper.dart';

void main() {
  test('maps invalid Google identity token separately from session expiry', () {
    final failure = mapDioError(
      DioException(
        requestOptions: RequestOptions(path: '/api/v1/auth/link'),
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: '/api/v1/auth/link'),
          statusCode: 401,
          data: {'error': 'invalid_identity_token'},
        ),
      ),
    );

    expect(failure, isA<ValidationFailure>());
    expect(failure.code, 'invalid_identity_token');
  });

  test('maps a plain 401 to an expired session', () {
    final failure = mapDioError(
      DioException(
        requestOptions: RequestOptions(path: '/api/v1/me'),
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: '/api/v1/me'),
          statusCode: 401,
        ),
      ),
    );

    expect(failure, isA<UnauthorizedFailure>());
  });
}
