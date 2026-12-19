import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:numriddle/data/repositories/profile_repository_impl.dart';
import 'package:numriddle/features/auth/application/session_controller.dart';
import 'package:numriddle/features/profile/application/records_controller.dart';
import 'package:numriddle/features/profile/application/sync_controller.dart';

/// Immutable snapshot of what the profile screen renders.
class ProfileDisplayState {
  const ProfileDisplayState({
    this.displayName,
    this.avatarUrl,
    this.avatarBytes,
    this.isAccount = false,
  });

  final String? displayName;

  /// Server avatar URL for accounts. `null` for guests or before upload completes.
  final String? avatarUrl;

  /// Locally held avatar bytes. Set for guests (loaded from prefs) and
  /// immediately after an account upload (so the new photo shows before the
  /// URL round-trips).
  final Uint8List? avatarBytes;

  final bool isAccount;

  ProfileDisplayState copyWith({
    Object? displayName = _sentinel,
    Object? avatarUrl = _sentinel,
    Object? avatarBytes = _sentinel,
    bool? isAccount,
  }) => ProfileDisplayState(
    displayName: identical(displayName, _sentinel)
        ? this.displayName
        : displayName as String?,
    avatarUrl: identical(avatarUrl, _sentinel)
        ? this.avatarUrl
        : avatarUrl as String?,
    avatarBytes: identical(avatarBytes, _sentinel)
        ? this.avatarBytes
        : avatarBytes as Uint8List?,
    isAccount: isAccount ?? this.isAccount,
  );
}

class LogoutOutcome {
  const LogoutOutcome({
    required this.historySaved,
    required this.serverLogoutSucceeded,
  });
  final bool historySaved;
  final bool serverLogoutSucceeded;
}

final profileControllerProvider =
    AsyncNotifierProvider<ProfileController, ProfileDisplayState>(
      ProfileController.new,
    );

class ProfileController extends AsyncNotifier<ProfileDisplayState> {
  // Guest-mode prefs. Account mode data lives on the server.
  static const _displayNameKey = 'numriddle.profile.display_name.v1';
  static const _avatarBytesKey = 'numriddle.profile.avatar_bytes.v1';

  @override
  Future<ProfileDisplayState> build() async {
    final isInitialized = ref.watch(
      sessionControllerProvider.select((s) => s.isInitialized),
    );
    final isAccountMode = ref.watch(
      sessionControllerProvider.select((s) => s.isAccountMode),
    );
    if (!isInitialized) return const ProfileDisplayState();

    if (isAccountMode) return _loadAccountProfile();
    return _loadGuestProfile();
  }

  Future<ProfileDisplayState> _loadAccountProfile() async {
    try {
      final profile = await ref.read(profileRepositoryProvider).getProfile();
      return ProfileDisplayState(
        displayName: profile.displayName,
        avatarUrl: profile.avatarUrl,
        isAccount: true,
      );
    } on Object {
      return const ProfileDisplayState(isAccount: true);
    }
  }

  Future<ProfileDisplayState> _loadGuestProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_avatarBytesKey);
    Uint8List? bytes;
    if (raw != null) {
      try {
        bytes = base64Decode(raw);
      } on FormatException {
        await prefs.remove(_avatarBytesKey);
      }
    }
    return ProfileDisplayState(
      displayName: prefs.getString(_displayNameKey),
      avatarBytes: bytes,
    );
  }

  Future<void> updateDisplayName(String name) async {
    final current = state.value;
    if (current == null) return;
    if (current.isAccount) {
      final profile = await ref
          .read(profileRepositoryProvider)
          .updateDisplayName(name);
      state = AsyncData(current.copyWith(displayName: profile.displayName));
    } else {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_displayNameKey, name);
      state = AsyncData(current.copyWith(displayName: name));
    }
  }

  Future<void> uploadAvatar({
    required Uint8List bytes,
    required String contentType,
  }) async {
    final current = state.value;
    if (current == null) return;
    if (current.isAccount) {
      await ref
          .read(profileRepositoryProvider)
          .uploadAvatar(bytes: bytes, contentType: contentType);
      final profile = await ref.read(profileRepositoryProvider).getProfile();
      state = AsyncData(current.copyWith(avatarUrl: profile.avatarUrl));
      // Keep session's avatarUrl in sync for the home screen.
      await ref.read(sessionControllerProvider.notifier).refreshProfile();
    } else {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_avatarBytesKey, base64Encode(bytes));
      state = AsyncData(current.copyWith(avatarBytes: bytes));
    }
  }

  /// Full logout orchestration:
  /// 1. Push remaining local records to the server (best effort).
  /// 2. Sign out (auth repo + session state clear).
  /// 3. Clear local records (memory + prefs).
  /// 4. Clear guest profile prefs.
  Future<LogoutOutcome> logout() async {
    var historySaved = true;
    var serverLogoutSucceeded = true;

    final records = ref.read(recordsControllerProvider).records;
    if (records.isNotEmpty) {
      try {
        await ref.read(syncControllerProvider).push(records);
      } on Object {
        historySaved = false;
      }
    }

    try {
      await ref.read(sessionControllerProvider.notifier).signOut();
    } on Object {
      serverLogoutSucceeded = false;
    }

    await ref.read(recordsControllerProvider.notifier).clear();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_displayNameKey);
    await prefs.remove(_avatarBytesKey);

    ref.invalidateSelf();
    return LogoutOutcome(
      historySaved: historySaved,
      serverLogoutSucceeded: serverLogoutSucceeded,
    );
  }
}

const Object _sentinel = Object();
