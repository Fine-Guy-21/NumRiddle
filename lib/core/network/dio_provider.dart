import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:numriddle/core/constants/app_env.dart';
import 'package:numriddle/core/network/dio_client.dart';

final dioClientProvider = Provider<Dio>((ref) {
  final dio = buildDio(baseUrl: AppEnv.apiBaseUrl);
  ref.onDispose(() => dio.close(force: true));
  return dio;
});
