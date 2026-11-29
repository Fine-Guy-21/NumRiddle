import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:numriddle/core/error/failure.dart';
import 'package:numriddle/core/network/error_mapper.dart';

void showFailureSnackBar(BuildContext context, Object error) {
  final failure = error is DioException ? mapDioError(error) : error;
  final message = switch (failure) {
    ConfigurationFailure(code: 'api_base_url_missing') =>
      'The game server is not configured for this build.',
    ConfigurationFailure(code: 'google_configuration_missing') =>
      'Google connection is not configured yet.',
    ConfigurationFailure(code: 'google_server_client_id_missing') =>
      'Android Google connection needs a Web OAuth client ID.',
    ConfigurationFailure(code: 'facebook_configuration_missing') =>
      'Facebook sign-in is not configured yet.',
    GoogleAuthFailure(code: 'canceled') => 'Google connection was canceled.',
    GoogleAuthFailure(code: 'missing_id_token') =>
      'Google did not return an ID token. Check the OAuth client setup.',
    GoogleAuthFailure(code: 'unsupported_platform') =>
      'Google connection is supported on Android and iOS only.',
    GoogleAuthFailure() => _googleAuthMessage(failure),
    ConfigurationFailure() => 'This feature is not configured yet.',
    NetworkFailure() =>
      'Could not reach the game server. Check your connection.',
    UnauthorizedFailure() => 'Your session expired. Reconnect in Settings.',
    ForbiddenFailure() => 'You are not allowed to do that.',
    NotFoundFailure(code: 'room_not_found') =>
      'That room code is invalid or has expired.',
    NotFoundFailure() => 'That game could not be found.',
    ConflictFailure(code: 'already_in_room') =>
      'You cannot join your own room.',
    ConflictFailure(code: 'identity_already_linked') =>
      'That account is already linked to another player.',
    ConflictFailure(code: 'turn_delay') =>
      'Wait until your next turn is ready.',
    ConflictFailure() =>
      'That action is no longer available. Refresh and try again.',
    ValidationFailure(code: 'invalid_identity_token') =>
      'The provider could not verify this account.',
    ValidationFailure() => 'Check the information and try again.',
    ServerFailure(
      code: 'realtime_unavailable' || 'match_service_unavailable',
    ) =>
      'The multiplayer service is not configured yet.',
    ServerFailure(code: 'identity_provider_unavailable') =>
      'Google could not verify the account. Check the backend OAuth client ID.',
    ServerFailure() => 'The game server had a problem. Please try again.',
    _ => 'Something went wrong. Please try again.',
  };
  showMessageSnackBar(context, message);
}

String _googleAuthMessage(GoogleAuthFailure failure) {
  if (!kDebugMode) return 'Could not connect Google. Please try again.';
  final details = failure.details?.replaceAll(RegExp(r'\s+'), ' ').trim();
  final detail = details == null || details.isEmpty
      ? ''
      : ': ${details.substring(0, details.length.clamp(0, 180))}';
  return 'Google connection failed (${failure.code})$detail.';
}

void showMessageSnackBar(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
