import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:numriddle/core/network/dio_client.dart';
import 'package:numriddle/data/datasources/auth_session_manager.dart';
import 'package:numriddle/data/datasources/profile_remote_datasource.dart';
import 'package:numriddle/data/repositories/auth_repository_impl.dart';
import 'package:numriddle/domain/entities/profile.dart';
import 'package:numriddle/domain/repositories/profile_repository.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._remote, this._sessionManager);
  final ProfileRemoteDataSource _remote;
  final AuthSessionManager _sessionManager;

  @override
  Future<Profile> getProfile() async {
    final model = await _sessionManager.authorized(
      (token) => _remote.getProfile(accessToken: token),
    );
    return model.toEntity();
  }

  @override
  Future<Profile> updateDisplayName(String displayName) async {
    final model = await _sessionManager.authorized(
      (token) => _remote.updateDisplayName(
        accessToken: token,
        displayName: displayName,
      ),
    );
    return model.toEntity();
  }

  @override
  Future<void> uploadAvatar({
    required List<int> bytes,
    required String contentType,
  }) async {
    await _sessionManager.authorized(
      (token) => _remote.uploadAvatar(
        accessToken: token,
        bytes: bytes,
        contentType: contentType,
      ),
    );
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepositoryImpl(
    ProfileRemoteDataSource(ref.watch(dioProvider)),
    ref.watch(authSessionManagerProvider),
  );
});
