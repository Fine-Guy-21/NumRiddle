import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:numriddle/core/constants/app_env.dart';
import 'package:numriddle/core/error/failure.dart';
import 'package:numriddle/core/network/api_endpoints.dart';
import 'package:numriddle/core/network/debug_http_log_interceptor.dart';
import 'package:numriddle/core/network/error_mapper.dart';

class MultiplayerApi {
  MultiplayerApi({required this._dio, FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _accessKey = 'numriddle.auth.access.v1';
  static const _refreshKey = 'numriddle.auth.refresh.v1';
  static const _accessExpiryKey = 'numriddle.auth.access_expiry.v1';
  static const _deviceKey = 'numriddle.auth.device.v1';
  static const _serverDeviceKey = 'numriddle.auth.server_device.v1';
  static const _userKey = 'numriddle.auth.user.v1';
  static const _accountSessionKey = 'numriddle.auth.account_session.v1';

  final Dio _dio;
  final FlutterSecureStorage _storage;
  Future<void> Function()? onGuestSessionCreated;
  Future<void>? _sessionRefreshInProgress;

  Future<String> get userId => _authorized((_) async {
    final id = await _storage.read(key: _userKey);
    if (id == null) throw const UnauthorizedFailure();
    return id;
  });

  Future<Map<String, dynamic>> createRoom() => _authorized((token) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.matches,
      data: const {'mode': 'logicGuess'},
      options: _authOptions(token),
    );
    return response.data!;
  });

  Future<Map<String, dynamic>> joinRoom(String roomCode) =>
      _authorized((token) async {
        final response = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.joinMatch,
          data: {'roomCode': roomCode},
          options: _authOptions(token),
        );
        return response.data!;
      });

  Future<Map<String, dynamic>> getProfile({bool allowGuestCreation = true}) =>
      _authorized((token) async {
        final response = await _dio.get<Map<String, dynamic>>(
          ApiEndpoints.profile,
          options: _authOptions(token),
        );
        return Map<String, dynamic>.from(response.data!['user'] as Map);
      }, allowGuestCreation: allowGuestCreation);

  Future<Map<String, dynamic>> updateProfile(String displayName) =>
      _authorized((token) async {
        final response = await _dio.patch<Map<String, dynamic>>(
          ApiEndpoints.profile,
          data: {'displayName': displayName},
          options: _authOptions(token),
        );
        return Map<String, dynamic>.from(response.data!['user'] as Map);
      }, allowGuestCreation: false);

  Future<void> uploadAvatar(Uint8List bytes, String contentType) =>
      _authorized((token) async {
        await _dio.put<void>(
          ApiEndpoints.avatar,
          data: bytes,
          options: Options(
            headers: {'Authorization': 'Bearer $token'},
            contentType: contentType,
          ),
        );
      }, allowGuestCreation: false);

  Future<void> linkIdentity({
    required String provider,
    required String token,
  }) => _authorized((accessToken) async {
    await _dio.post<void>(
      ApiEndpoints.linkIdentity,
      data: {'provider': provider, 'token': token},
      options: _authOptions(accessToken),
    );
  });

  Future<Map<String, dynamic>> signInWithIdentity({
    required String provider,
    required String token,
  }) async {
    if (AppEnv.apiBaseUrl.isEmpty) {
      throw const ConfigurationFailure('api_base_url_missing');
    }
    var deviceId = await _storage.read(key: _deviceKey);
    deviceId ??= const Uuid().v4();
    await _storage.write(key: _deviceKey, value: deviceId);
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.providerSession,
      data: {
        'provider': provider,
        'token': token,
        'clientDeviceId': deviceId,
        'platform': _platform,
      },
    );
    final session = response.data!;
    await _storeSession(session);
    await _storage.write(key: _accountSessionKey, value: 'true');
    return session;
  }

  Future<void> markCurrentSessionAsAccount() =>
      _storage.write(key: _accountSessionKey, value: 'true');

  Future<String> get syncDeviceId => _getServerDeviceId();

  Future<void> pushGameRecords(List<Map<String, Object>> records) async {
    final deviceId = await _getServerDeviceId();
    for (var start = 0; start < records.length; start += 100) {
      final end = (start + 100).clamp(0, records.length);
      final batch = records.sublist(start, end);
      await _authorized((token) async {
        await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.syncPush,
          data: {'deviceId': deviceId, 'records': batch},
          options: _authOptions(token),
        );
      }, allowGuestCreation: false);
    }
  }

  Future<Map<String, dynamic>> pullGameRecords(String cursor) async {
    await _getServerDeviceId();
    return _authorized((token) async {
      final response = await _dio.get<Map<String, dynamic>>(
        ApiEndpoints.syncPull,
        queryParameters: {'cursor': cursor},
        options: _authOptions(token),
      );
      return Map<String, dynamic>.from(response.data!);
    }, allowGuestCreation: false);
  }

  Future<void> logout() async {
    try {
      await _authorized((token) async {
        await _dio.post<void>(
          ApiEndpoints.logoutSession,
          options: _authOptions(token),
        );
      }, allowGuestCreation: false);
    } finally {
      await _clearSession();
    }
  }

  Future<Map<String, String?>> captureSession() async => {
    for (final key in [
      _accessKey,
      _refreshKey,
      _accessExpiryKey,
      _deviceKey,
      _serverDeviceKey,
      _userKey,
      _accountSessionKey,
    ])
      key: await _storage.read(key: key),
  };

  Future<void> restoreSession(Map<String, String?> session) async {
    for (final entry in session.entries) {
      final value = entry.value;
      if (value == null) {
        await _storage.delete(key: entry.key);
      } else {
        await _storage.write(key: entry.key, value: value);
      }
    }
  }

  Future<String> _getServerDeviceId() async {
    if (AppEnv.apiBaseUrl.isEmpty) {
      throw const ConfigurationFailure('api_base_url_missing');
    }
    final deviceId = await _storage.read(key: _serverDeviceKey);
    if (deviceId != null) return deviceId;

    await _refreshOrCreateGuest(allowGuestCreation: false);
    final refreshedDeviceId = await _storage.read(key: _serverDeviceKey);
    if (refreshedDeviceId == null) throw const UnauthorizedFailure();
    return refreshedDeviceId;
  }

  Future<WebSocketChannel> connectMatch(String matchId) async {
    final ticket = await _authorized((token) async {
      final response = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.realtimeTicket(matchId),
        options: _authOptions(token),
      );
      return response.data!;
    });
    final websocketUrl = ticket['websocketUrl'] as String;
    DebugHttpLogInterceptor.logSocket('CONNECT', websocketUrl, {
      'subprotocols': ticket['subprotocols'],
    });
    try {
      final channel = WebSocketChannel.connect(
        Uri.parse(websocketUrl),
        protocols: List<String>.from(ticket['subprotocols'] as List),
      );
      await channel.ready;
      DebugHttpLogInterceptor.logSocket('CONNECTED', websocketUrl, {
        'status': 'connected',
      });
      return channel;
    } on Object catch (error) {
      DebugHttpLogInterceptor.logSocket('CONNECT FAILED', websocketUrl, {
        'errorType': error.runtimeType.toString(),
      });
      rethrow;
    }
  }

  Options _authOptions(String token) => Options(
    headers: {'Authorization': 'Bearer $token'},
    contentType: Headers.jsonContentType,
  );

  Future<T> _authorized<T>(
    Future<T> Function(String accessToken) request, {
    bool allowGuestCreation = true,
  }) async {
    try {
      await _ensureSession(allowGuestCreation: allowGuestCreation);
      return await request((await _storage.read(key: _accessKey))!);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        try {
          await _refreshOrCreateGuest(allowGuestCreation: allowGuestCreation);
          return await request((await _storage.read(key: _accessKey))!);
        } on DioException catch (refreshError) {
          throw mapDioError(refreshError);
        }
      }
      throw mapDioError(error);
    }
  }

  Future<void> _ensureSession({bool allowGuestCreation = true}) async {
    if (AppEnv.apiBaseUrl.isEmpty) {
      throw const ConfigurationFailure('api_base_url_missing');
    }
    final access = await _storage.read(key: _accessKey);
    final expiry = DateTime.tryParse(
      (await _storage.read(key: _accessExpiryKey)) ?? '',
    );
    if (access != null &&
        expiry != null &&
        expiry.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      return;
    }
    await _refreshOrCreateGuest(allowGuestCreation: allowGuestCreation);
  }

  Future<void> _refreshOrCreateGuest({bool allowGuestCreation = true}) async {
    final pendingRefresh = _sessionRefreshInProgress;
    if (pendingRefresh != null) {
      await pendingRefresh;
      return;
    }

    final refresh = _refreshOrCreateGuestOnce(
      allowGuestCreation: allowGuestCreation,
    );
    _sessionRefreshInProgress = refresh;
    try {
      await refresh;
    } finally {
      if (identical(_sessionRefreshInProgress, refresh)) {
        _sessionRefreshInProgress = null;
      }
    }
  }

  Future<void> _refreshOrCreateGuestOnce({
    required bool allowGuestCreation,
  }) async {
    final isAccountSession =
        await _storage.read(key: _accountSessionKey) == 'true';
    final refreshToken = await _storage.read(key: _refreshKey);
    if (refreshToken != null) {
      try {
        final response = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.refreshSession,
          data: {'refreshToken': refreshToken},
        );
        await _storeSession(response.data!);
        return;
      } on DioException catch (error) {
        if (error.response?.statusCode != 401) rethrow;
        await _clearSession();
        if (!allowGuestCreation || isAccountSession) rethrow;
      }
    }

    if (!allowGuestCreation || isAccountSession) {
      throw const UnauthorizedFailure();
    }

    var deviceId = await _storage.read(key: _deviceKey);
    deviceId ??= const Uuid().v4();
    await _storage.write(key: _deviceKey, value: deviceId);
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.guestSession,
      data: {'clientDeviceId': deviceId, 'platform': _platform},
    );
    await _storeSession(response.data!);
    await _storage.write(key: _accountSessionKey, value: 'false');
    await onGuestSessionCreated?.call();
  }

  String get _platform {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => 'unknown',
    };
  }

  Future<void> _storeSession(Map<String, dynamic> session) async {
    await _storage.write(
      key: _accessKey,
      value: session['accessToken'] as String,
    );
    await _storage.write(
      key: _refreshKey,
      value: session['refreshToken'] as String,
    );
    await _storage.write(
      key: _accessExpiryKey,
      value: session['accessExpiresAt'] as String,
    );
    await _storage.write(key: _userKey, value: session['userId'] as String);
    final serverDeviceId = session['deviceId'];
    if (serverDeviceId is String) {
      await _storage.write(key: _serverDeviceKey, value: serverDeviceId);
    }
  }

  Future<void> _clearSession() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
    await _storage.delete(key: _accessExpiryKey);
    await _storage.delete(key: _userKey);
    await _storage.delete(key: _deviceKey);
    await _storage.delete(key: _serverDeviceKey);
    await _storage.delete(key: _accountSessionKey);
  }
}
