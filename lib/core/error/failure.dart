sealed class AppFailure implements Exception {
  const AppFailure(this.code);

  final String? code;
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure() : super(null);
}

final class ConfigurationFailure extends AppFailure {
  const ConfigurationFailure([super.code = 'missing_configuration']);
}

final class GoogleAuthFailure extends AppFailure {
  const GoogleAuthFailure(super.code, {this.details});

  final String? details;
}

final class UnauthorizedFailure extends AppFailure {
  const UnauthorizedFailure() : super('unauthorized');
}

final class ForbiddenFailure extends AppFailure {
  const ForbiddenFailure([super.code = 'forbidden']);
}

final class NotFoundFailure extends AppFailure {
  const NotFoundFailure([super.code = 'not_found']);
}

final class ConflictFailure extends AppFailure {
  const ConflictFailure([super.code = 'conflict']);
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure([super.code = 'invalid_request']);
}

final class ServerFailure extends AppFailure {
  const ServerFailure([super.code = 'server_error']);
}

final class UnknownFailure extends AppFailure {
  const UnknownFailure() : super(null);
}
