import 'package:dio/dio.dart';
import 'package:numriddle/core/error/failure.dart';

AppFailure mapDioError(DioException error) {
  if (switch (error.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.connectionError => true,
    _ => false,
  }) {
    return const NetworkFailure();
  }

  final response = error.response;
  if (response == null) return const UnknownFailure();
  final data = response.data;
  final code = data is Map ? data['error']?.toString() : null;
  if (code == 'invalid_identity_token') return ValidationFailure(code);
  if (code == 'identity_provider_unavailable') return ServerFailure(code);

  return switch (response.statusCode) {
    400 || 413 || 422 => ValidationFailure(code),
    401 => const UnauthorizedFailure(),
    403 => ForbiddenFailure(code),
    404 => NotFoundFailure(code),
    409 => ConflictFailure(code),
    final status when status != null && status >= 500 => ServerFailure(code),
    _ => UnknownFailure(),
  };
}
