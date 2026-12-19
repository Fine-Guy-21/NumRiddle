/// Sealed base for all errors surfaced to the UI.
///
/// Every subclass carries a nullable [code] for programmatic handling
/// (snackbar message mapping, router redirects, etc.).
sealed class AppException implements Exception {
  const AppException(this.code);
  final String? code;
}

final class NetworkException extends AppException {
  const NetworkException() : super(null);
}

final class ConfigurationException extends AppException {
  const ConfigurationException([super.code = 'missing_configuration']);
}

/// Auth-layer failure (Google/Facebook/unauthorized). [details] is debug-only
/// and MUST NOT be shown to end users.
///
/// Codes used by the auth datasources:
///   `'google.canceled'`, `'google.missing_id_token'`,
///   `'google.unsupported_platform'`, `'unauthorized'`.
final class AuthException extends AppException {
  const AuthException(super.code, {this.details});
  final String? details;
}

final class ForbiddenException extends AppException {
  const ForbiddenException([super.code = 'forbidden']);
}

final class NotFoundException extends AppException {
  const NotFoundException([super.code = 'not_found']);
}

final class ConflictException extends AppException {
  const ConflictException([super.code = 'conflict']);
}

final class ValidationException extends AppException {
  const ValidationException([super.code = 'invalid_request']);
}

final class ServerException extends AppException {
  const ServerException([super.code = 'server_error']);
}

final class UnknownException extends AppException {
  const UnknownException() : super(null);
}
