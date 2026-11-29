import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:numriddle/core/network/debug_http_log_interceptor.dart';

Dio buildDio({required String baseUrl}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 8),
      sendTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: const {'Accept': 'application/json'},
    ),
  );
  if (kDebugMode) dio.interceptors.add(DebugHttpLogInterceptor());
  return dio;
}
