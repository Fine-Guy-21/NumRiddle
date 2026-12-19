import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/error/app_exception.dart';
import 'package:numriddle/core/error/error_handler.dart';

void showErrorSnackBar(BuildContext context, Object error) {
  final exception = error is DioException ? mapDioError(error) : error;
  final message = switch (exception) {
    ConfigurationException(code: 'api_base_url_missing') =>
      'The game server is not configured for this build.',
    ConfigurationException(code: 'google_configuration_missing') =>
      'Google connection is not configured yet.',
    ConfigurationException(code: 'google_server_client_id_missing') =>
      'Android Google connection needs a Web OAuth client ID.',
    ConfigurationException(code: 'facebook_configuration_missing') =>
      'Facebook sign-in is not configured yet.',
    AuthException(code: 'google.canceled') => 'Google connection was canceled.',
    AuthException(code: 'google.missing_id_token') =>
      'Google did not return an ID token. Check the OAuth client setup.',
    AuthException(code: 'google.unsupported_platform') =>
      'Google connection is supported on Android and iOS only.',
    AuthException(code: 'unauthorized') =>
      'Your session expired. Reconnect in Settings.',
    AuthException(code: final c) when c != null && c.startsWith('google.') =>
      _authMessage(exception),
    AuthException() => 'Could not connect. Please try again.',
    ConfigurationException() => 'This feature is not configured yet.',
    NetworkException() =>
      'Could not reach the game server. Check your connection.',
    ForbiddenException() => 'You are not allowed to do that.',
    NotFoundException(code: 'room_not_found') =>
      'That room code is invalid or has expired.',
    NotFoundException() => 'That game could not be found.',
    ConflictException(code: 'already_in_room') =>
      'You cannot join your own room.',
    ConflictException(code: 'identity_already_linked') =>
      'That account is already linked to another player.',
    ConflictException(code: 'turn_delay') =>
      'Wait until your next turn is ready.',
    ConflictException() =>
      'That action is no longer available. Refresh and try again.',
    ValidationException(code: 'invalid_identity_token') =>
      'The provider could not verify this account.',
    ValidationException() => 'Check the information and try again.',
    ServerException(
      code: 'realtime_unavailable' || 'match_service_unavailable',
    ) =>
      'The multiplayer service is not configured yet.',
    ServerException(code: 'identity_provider_unavailable') =>
      'Google could not verify the account. Check the backend OAuth client ID.',
    ServerException() => 'The game server had a problem. Please try again.',
    _ => 'Something went wrong. Please try again.',
  };
  showMessageSnackBar(context, message);
}

String _authMessage(AuthException failure) {
  if (!kDebugMode) return 'Could not connect Google. Please try again.';
  final code = failure.code?.replaceFirst('google.', '') ?? 'unknown';
  final details = failure.details?.replaceAll(RegExp(r'\s+'), ' ').trim();
  final detail = details == null || details.isEmpty
      ? ''
      : ': ${details.substring(0, details.length.clamp(0, 180))}';
  return 'Google connection failed ($code)$detail.';
}

void showMessageSnackBar(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
