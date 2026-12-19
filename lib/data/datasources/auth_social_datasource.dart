import 'package:flutter/foundation.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:numriddle/core/constants/app_env.dart';
import 'package:numriddle/core/error/app_exception.dart';

class AuthSocialDataSource {
  String get _googleClientId => AppEnv.googleClientId;
  String get _googleServerClientId => AppEnv.googleServerClientId;
  String get _facebookAppId => AppEnv.facebookAppId;

  Future<void>? _googleInitialization;
  Future<void>? _facebookInitialization;

  Future<String?> googleIdToken() async {
    try {
      await _initializeGoogle();
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: const ['email'],
      );
      final token = account.authentication.idToken;
      if (token == null) {
        throw const AuthException('google.missing_id_token');
      }
      return token;
    } on GoogleSignInException catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[AUTH] Google SDK ${error.code.name}: ${error.description}',
        );
      }
      throw AuthException(
        'google.${error.code.name}',
        details: error.description,
      );
    }
  }

  Future<String?> tryGoogleIdTokenSilently() async {
    await _initializeGoogle();
    final attempt = GoogleSignIn.instance.attemptLightweightAuthentication();
    if (attempt == null) return null;
    final account = await attempt;
    return account?.authentication.idToken;
  }

  Future<void> _initializeGoogle() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      throw const AuthException('google.unsupported_platform');
    }
    if (defaultTargetPlatform == TargetPlatform.android &&
        _googleServerClientId.isEmpty) {
      throw const ConfigurationException('google_server_client_id_missing');
    }
    if (_googleClientId.isEmpty && _googleServerClientId.isEmpty) {
      throw const ConfigurationException('google_configuration_missing');
    }
    _googleInitialization ??= GoogleSignIn.instance.initialize(
      clientId: _googleClientId.isEmpty ? null : _googleClientId,
      serverClientId: _googleServerClientId.isEmpty
          ? null
          : _googleServerClientId,
    );
    await _googleInitialization;
  }

  Future<String?> facebookAccessToken() async {
    if (_facebookAppId.isEmpty) {
      throw const ConfigurationException('facebook_configuration_missing');
    }
    if (kIsWeb || _isDesktop) {
      _facebookInitialization ??= FacebookAuth.instance.webAndDesktopInitialize(
        appId: _facebookAppId,
        cookie: true,
        xfbml: false,
        version: 'v23.0',
      );
      await _facebookInitialization;
    }

    final result = await FacebookAuth.instance.login(
      permissions: const ['email', 'public_profile'],
      loginTracking: defaultTargetPlatform == TargetPlatform.iOS
          ? LoginTracking.limited
          : LoginTracking.enabled,
    );
    if (result.status == LoginStatus.cancelled) return null;
    if (result.status != LoginStatus.success || result.accessToken == null) {
      throw const AuthException('facebook.sign_in_failed');
    }
    return result.accessToken!.tokenString;
  }

  bool get _isDesktop => switch (defaultTargetPlatform) {
    TargetPlatform.macOS ||
    TargetPlatform.windows ||
    TargetPlatform.linux => true,
    _ => false,
  };
}
