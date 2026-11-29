import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class DebugHttpLogInterceptor extends Interceptor {
  static void logSocket(String direction, String endpoint, Object? payload) {
    if (!kDebugMode) return;
    final uri = Uri.tryParse(endpoint);
    final safeEndpoint = uri == null
        ? endpoint
        : '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}${uri.path}';
    debugPrint('[WS] $direction $safeEndpoint');
    debugPrint('[WS] payload: ${DebugHttpLogInterceptor()._format(payload)}');
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    debugPrint('[HTTP] --> ${options.method} ${options.uri.path}');
    debugPrint('[HTTP] request payload: ${_format(options.data)}');
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final request = response.requestOptions;
    debugPrint(
      '[HTTP] <-- ${response.statusCode} ${request.method} ${request.uri.path}',
    );
    debugPrint('[HTTP] response payload: ${_format(response.data)}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final request = err.requestOptions;
    debugPrint(
      '[HTTP] <-- ${err.response?.statusCode ?? err.type.name} '
      '${request.method} ${request.uri.path}',
    );
    if (err.response != null) {
      debugPrint('[HTTP] response payload: ${_format(err.response?.data)}');
    }
    handler.next(err);
  }

  String _format(Object? value) {
    if (value == null) return '<empty>';
    if (value is FormData) return '<multipart payload omitted>';
    if (value is List<int>) return '<binary payload omitted>';
    if (value is String) {
      try {
        return const JsonEncoder.withIndent('  ')
            .convert(_redact(jsonDecode(value)));
      } on FormatException {
        return '<text payload omitted>';
      }
    }
    try {
      return const JsonEncoder.withIndent('  ').convert(_redact(value));
    } on Object {
      return '<${value.runtimeType} payload omitted>';
    }
  }

  Object? _redact(Object? value) {
    if (value is Map) {
      return {
        for (final entry in value.entries)
          entry.key.toString(): _isSensitive(entry.key.toString())
              ? '[REDACTED]'
              : _redact(entry.value),
      };
    }
    if (value is List) return value.map(_redact).toList();
    if (value == null || value is String || value is num || value is bool) {
      return value;
    }
    return '<${value.runtimeType} omitted>';
  }

  bool _isSensitive(String key) {
    final normalized = key.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
    return normalized.contains('token') ||
        normalized.contains('secret') ||
        normalized.contains('password') ||
        normalized.contains('credential') ||
        normalized.contains('cookie') ||
        normalized == 'guess' ||
        normalized == 'authorization' ||
        normalized == 'subprotocols';
  }
}
