import 'package:dio/dio.dart';

import 'package:numriddle/core/error/app_exception.dart';

/// Maps a raw [DioException] to the UI-safe [AppException] hierarchy.
AppException mapDioError(DioException error) {
  final isNetworkError = switch (error.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.connectionError => true,
    _ => false,
  };
  if (isNetworkError) return const NetworkException();

  final response = error.response;
  if (response == null) return const UnknownException();

  final data = response.data;
  final code = data is Map ? data['error']?.toString() : null;

  if (code == 'invalid_identity_token') return ValidationException(code);
  if (code == 'identity_provider_unavailable') return ServerException(code);

  return switch (response.statusCode) {
    400 || 413 || 422 => ValidationException(code),
    401 => const AuthException('unauthorized'),
    403 => ForbiddenException(code),
    404 => NotFoundException(code),
    409 => ConflictException(code),
    final s when s != null && s >= 500 => ServerException(code),
    _ => const UnknownException(),
  };
}

/// Runs [fn]; if it throws a [DioException], converts it via [mapDioError].
/// Datasources wrap every Dio call in this so repositories always receive
/// [AppException] subtypes.
Future<T> guardDio<T>(Future<T> Function() fn) async {
  try {
    return await fn();
  } on DioException catch (e) {
    throw mapDioError(e);
  }
}
