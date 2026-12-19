import 'package:dio/dio.dart';

import 'package:numriddle/core/error/error_handler.dart';
import 'package:numriddle/core/network/api_endpoints.dart';

class SyncRemoteDataSource {
  SyncRemoteDataSource(this._dio);
  final Dio _dio;

  Future<Map<String, dynamic>> pushRecords({
    required String accessToken,
    required String deviceId,
    required List<Map<String, dynamic>> records,
  }) => guardDio(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.syncPush,
      data: {'deviceId': deviceId, 'records': records},
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
    return Map<String, dynamic>.from(res.data!);
  });

  Future<Map<String, dynamic>> pullRecords({
    required String accessToken,
    required String cursor,
  }) => guardDio(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.syncPull,
      queryParameters: {'cursor': cursor},
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
    return Map<String, dynamic>.from(res.data!);
  });
}
