import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:numriddle/core/error/error_handler.dart';
import 'package:numriddle/core/network/api_endpoints.dart';
import 'package:numriddle/data/models/session_model.dart';

class AuthRemoteDataSource {
  AuthRemoteDataSource(this._dio);
  final Dio _dio;

  Future<SessionModel> createGuestSession({required String clientDeviceId}) =>
      guardDio(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.guestSession,
          data: {'clientDeviceId': clientDeviceId, 'platform': _platform},
        );
        return SessionModel.fromJson(res.data!);
      });

  Future<SessionModel> refreshSession({required String refreshToken}) =>
      guardDio(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.refreshSession,
          data: {'refreshToken': refreshToken},
        );
        return SessionModel.fromJson(res.data!);
      });

  Future<void> logoutSession({required String accessToken}) =>
      guardDio(() async {
        await _dio.post<void>(
          ApiEndpoints.logoutSession,
          options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
        );
      });

  Future<SessionModel> signInWithProvider({
    required String provider,
    required String token,
    required String clientDeviceId,
  }) => guardDio(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.providerSession,
      data: {
        'provider': provider,
        'token': token,
        'clientDeviceId': clientDeviceId,
        'platform': _platform,
      },
    );
    return SessionModel.fromJson(res.data!);
  });

  Future<void> linkIdentity({
    required String accessToken,
    required String provider,
    required String token,
  }) => guardDio(() async {
    await _dio.post<void>(
      ApiEndpoints.linkIdentity,
      data: {'provider': provider, 'token': token},
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
  });

  String get _platform {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => 'unknown',
    };
  }
}
