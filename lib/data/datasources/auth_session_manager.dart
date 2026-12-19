import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import 'package:numriddle/core/error/app_exception.dart';
import 'package:numriddle/data/datasources/auth_local_datasource.dart';
import 'package:numriddle/data/datasources/auth_remote_datasource.dart';
import 'package:numriddle/data/models/session_model.dart';

class AuthSessionManager {
  AuthSessionManager({
    required AuthLocalDataSource local,
    required AuthRemoteDataSource remote,
  }) : _local = local,
       _remote = remote;

  final AuthLocalDataSource _local;
  final AuthRemoteDataSource _remote;

  Future<void>? _refreshInProgress;

  /// Fires after a fresh guest session is created via `signInAsGuest`.
  /// Feature controllers set this to trigger silent account recovery.
  void Function()? onGuestSessionCreated;

  Future<SessionModel?> currentSession() async {
    final raw = await _local.readRawSession();
    if (raw == null) return null;
    try {
      return SessionModel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  Future<void> storeSession(
    SessionModel session, {
    required bool isAccount,
  }) async {
    await _local.writeRawSession(jsonEncode(session.toJson()));
    await _local.setAccountSession(isAccount);
  }

  Future<void> clearSession() => _local.clearAll();

  Future<void> markAsAccount() => _local.markAsAccount();

  Future<String> ensureServerDeviceId() async {
    final session = await currentSession();
    if (session != null) return session.deviceId;
    await refreshSession();
    final refreshed = await currentSession();
    if (refreshed == null) throw const AuthException('unauthorized');
    return refreshed.deviceId;
  }

  Future<SessionSnapshot> captureSnapshot() async => SessionSnapshot(
    rawSession: await _local.readRawSession(),
    accountSession: await _local.readAccountSession(),
  );

  Future<void> restoreSnapshot(SessionSnapshot snapshot) async {
    if (snapshot.rawSession == null) {
      await _local.deleteRawSession();
    } else {
      await _local.writeRawSession(snapshot.rawSession!);
    }
    if (snapshot.accountSession == null) {
      await _local.deleteAccountSession();
    } else {
      await _local.writeAccountSessionRaw(snapshot.accountSession!);
    }
  }

  /// Makes an authenticated request, retrying once after a forced token
  /// refresh if the server rejects with 401.
  Future<T> authorized<T>(
    Future<T> Function(String accessToken) request,
  ) async {
    final token = await _ensureAccessToken();
    try {
      return await request(token);
    } on AuthException catch (e) {
      if (e.code != 'unauthorized') rethrow;
    }
    await refreshSession();
    final newToken = await _ensureAccessToken();
    return await request(newToken);
  }

  Future<void> refreshSession() async {
    if (_refreshInProgress != null) {
      await _refreshInProgress;
      return;
    }
    final future = _refreshSessionOnce();
    _refreshInProgress = future;
    try {
      await future;
    } finally {
      _refreshInProgress = null;
    }
  }

  Future<String> _ensureAccessToken() async {
    final session = await currentSession();
    if (session == null) throw const AuthException('unauthorized');
    if (session.accessExpiresAt.isAfter(
      DateTime.now().add(const Duration(minutes: 1)),
    )) {
      return session.accessToken;
    }
    await refreshSession();
    final refreshed = await currentSession();
    if (refreshed == null) throw const AuthException('unauthorized');
    return refreshed.accessToken;
  }

  Future<void> _refreshSessionOnce() async {
    final session = await currentSession();
    if (session == null) throw const AuthException('unauthorized');
    final isAccount = await _local.isAccountSession();
    try {
      final refreshed = await _remote.refreshSession(
        refreshToken: session.refreshToken,
      );
      await storeSession(refreshed, isAccount: isAccount);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) await clearSession();
      rethrow;
    } on AuthException catch (e) {
      if (e.code == 'unauthorized') await clearSession();
      rethrow;
    }
  }
}

class SessionSnapshot {
  const SessionSnapshot({this.rawSession, this.accountSession});

  final String? rawSession;
  final String? accountSession;
}
