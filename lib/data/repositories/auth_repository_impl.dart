import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:numriddle/core/error/app_exception.dart';

import 'package:numriddle/core/network/dio_client.dart';
import 'package:numriddle/data/datasources/auth_local_datasource.dart';
import 'package:numriddle/data/datasources/auth_remote_datasource.dart';
import 'package:numriddle/data/datasources/auth_session_manager.dart';
import 'package:numriddle/data/datasources/auth_social_datasource.dart';
import 'package:numriddle/domain/entities/profile.dart';
import 'package:numriddle/domain/entities/session.dart';
import 'package:numriddle/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required AuthRemoteDataSource remote,
    required AuthLocalDataSource local,
    required AuthSessionManager sessionManager,
    required AuthSocialDataSource social,
  }) : _remote = remote,
       _local = local,
       _sessionManager = sessionManager,
       _social = social;

  final AuthRemoteDataSource _remote;
  final AuthLocalDataSource _local;
  final AuthSessionManager _sessionManager;
  final AuthSocialDataSource _social;

  /// Exposed for feature controllers that want to drive Google silent recovery.
  AuthSocialDataSource get social => _social;

  @override
  Future<Session> signInAsGuest() async {
    final clientDeviceId = await _local.ensureClientDeviceId();
    final session = await _remote.createGuestSession(
      clientDeviceId: clientDeviceId,
    );
    await _sessionManager.storeSession(session, isAccount: false);
    _sessionManager.onGuestSessionCreated?.call();
    return session.toEntity();
  }

  @override
  Future<Session> signInWithProvider({
    required IdentityProvider provider,
    required String token,
  }) async {
    final clientDeviceId = await _local.ensureClientDeviceId();
    final session = await _remote.signInWithProvider(
      provider: provider.wire,
      token: token,
      clientDeviceId: clientDeviceId,
    );
    await _sessionManager.storeSession(session, isAccount: true);
    return session.toEntity();
  }

  @override
  Future<Session> refreshSession() async {
    await _sessionManager.refreshSession();
    final session = await _sessionManager.currentSession();
    if (session == null) {
      throw const AuthException('unauthorized');
    }
    return session.toEntity();
  }

  @override
  Future<void> signOut() async {
    try {
      await _sessionManager.authorized(
        (token) => _remote.logoutSession(accessToken: token),
      );
    } finally {
      await _sessionManager.clearSession();
    }
  }

  @override
  Future<Session?> currentSession() async {
    final model = await _sessionManager.currentSession();
    return model?.toEntity();
  }

  @override
  Future<void> linkIdentity({
    required IdentityProvider provider,
    required String token,
  }) async {
    await _sessionManager.authorized(
      (access) => _remote.linkIdentity(
        accessToken: access,
        provider: provider.wire,
        token: token,
      ),
    );
  }

  @override
  Future<void> markAsAccount() => _sessionManager.markAsAccount();
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    remote: AuthRemoteDataSource(ref.watch(dioProvider)),
    local: AuthLocalDataSource(),
    sessionManager: ref.watch(authSessionManagerProvider),
    social: AuthSocialDataSource(),
  );
});

final authSocialDataSourceProvider = Provider<AuthSocialDataSource>(
  (ref) => AuthSocialDataSource(),
);

final authLocalDataSourceProvider = Provider<AuthLocalDataSource>(
  (ref) => AuthLocalDataSource(),
);

final authSessionManagerProvider = Provider<AuthSessionManager>((ref) {
  return AuthSessionManager(
    local: ref.watch(authLocalDataSourceProvider),
    remote: AuthRemoteDataSource(ref.watch(dioProvider)),
  );
});
