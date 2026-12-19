import 'package:dio/dio.dart';

import 'package:numriddle/core/error/error_handler.dart';
import 'package:numriddle/core/network/api_endpoints.dart';
import 'package:numriddle/data/models/profile_model.dart';

class ProfileRemoteDataSource {
  ProfileRemoteDataSource(this._dio);
  final Dio _dio;

  Future<ProfileModel> getProfile({required String accessToken}) =>
      guardDio(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          ApiEndpoints.profile,
          options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
        );
        return ProfileModel.fromJson(
          Map<String, dynamic>.from(res.data!['user'] as Map),
        );
      });

  Future<ProfileModel> updateDisplayName({
    required String accessToken,
    required String displayName,
  }) => guardDio(() async {
    final res = await _dio.patch<Map<String, dynamic>>(
      ApiEndpoints.profile,
      data: {'displayName': displayName},
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
    return ProfileModel.fromJson(
      Map<String, dynamic>.from(res.data!['user'] as Map),
    );
  });

  Future<void> uploadAvatar({
    required String accessToken,
    required List<int> bytes,
    required String contentType,
  }) => guardDio(() async {
    await _dio.put<void>(
      ApiEndpoints.avatar,
      data: bytes,
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
        contentType: contentType,
      ),
    );
  });
}
