import 'package:numriddle/domain/entities/profile.dart';

abstract class ProfileRepository {
  Future<Profile> getProfile();

  Future<Profile> updateDisplayName(String displayName);

  Future<void> uploadAvatar({
    required List<int> bytes,
    required String contentType,
  });
}
