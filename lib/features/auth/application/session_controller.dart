import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:numriddle/data/datasources/auth_session_manager.dart';
import 'package:numriddle/data/repositories/auth_repository_impl.dart';
import 'package:numriddle/data/repositories/profile_repository_impl.dart';
import 'package:numriddle/domain/entities/profile.dart';
import 'package:numriddle/domain/entities/session_state.dart';

final sessionControllerProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);

/// The single owner of session state.
///
/// Exposes *granular* operations — persistence of the entry choice happens as
/// part of [signInAsGuest] and [signInWithProvider] (committed only after the
/// sign-in succeeds). The merge-dialog orchestration lives in the screen; the
/// caller passes a callback to [signInWithProvider] that runs after auth
/// succeeds but before commit. Returning `false` from the callback rolls back
/// the new session via [AuthSessionManager.restoreSnapshot].
class SessionController extends Notifier<SessionState> {
  static const _entryChoiceKey = 'numriddle.auth.entry_choice.v1';
  static const _googleLinkedKey = 'numriddle.auth.google_linked.v1';
  static const _googlePictureUrlKey = 'numriddle.profile.google_picture_url.v1';
  static const _googleRecoveryAttemptKey =
      'numriddle.auth.google_recovery_attempt.v1';

  bool _disposed = false;
  bool _googleRecoveryInProgress = false;

  @override
  SessionState build() {
    ref.onDispose(() => _disposed = true);
    _initialize();
    return const SessionState();
  }

  Future<void> _initialize() async {
    final prefs = await SharedPreferences.getInstance();
    var entryChoice = EntryChoice.tryFromString(
      prefs.getString(_entryChoiceKey),
    );
    // Legacy migration: the old app wrote `google` for Google sign-in. Treat
    // it (and any account with google_linked set) as an account entry choice.
    if (entryChoice == null && prefs.getBool(_googleLinkedKey) == true) {
      entryChoice = EntryChoice.account;
      await prefs.setString(_entryChoiceKey, 'account');
    }
    if (_disposed) return;
    state = state.copyWith(
      isInitialized: true,
      entryChoice: entryChoice,
      avatarUrl: prefs.getString(_googlePictureUrlKey),
    );
    if (entryChoice == EntryChoice.account) {
      unawaited(refreshProfile());
    }
  }

  /// Called by the splash screen once its animation completes.
  void markSplashComplete() {
    state = state.copyWith(splashComplete: true);
  }

  // ------------------------------------------------------------ guest
  Future<void> signInAsGuest() async {
    await ref.read(authRepositoryProvider).signInAsGuest();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_entryChoiceKey, 'guest');
    await prefs.setBool(_googleLinkedKey, false);
    await prefs.remove(_googlePictureUrlKey);
    if (_disposed) return;
    state = state.copyWith(
      entryChoice: EntryChoice.guest,
      isAccountVerified: false,
      connectedProviders: const {},
      avatarUrl: null,
    );
  }

  // ------------------------------------------------------------ provider sign-in
  //
  // Full flow. [onBeforeCommit] runs after auth succeeds but before the
  // entry choice is persisted and profile is refreshed. It should return
  // `true` to commit (optionally updating records via RecordsController) or
  // `false` to roll back. Throwing from the callback also rolls back.
  Future<void> signInWithProvider({
    required IdentityProvider provider,
    required String token,
    required Future<bool> Function() onBeforeCommit,
  }) async {
    final manager = ref.read(authSessionManagerProvider);
    final snapshot = await manager.captureSnapshot();
    try {
      final session = await ref
          .read(authRepositoryProvider)
          .signInWithProvider(provider: provider, token: token);
      final shouldCommit = await onBeforeCommit();
      if (!shouldCommit) {
        await manager.restoreSnapshot(snapshot);
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_entryChoiceKey, 'account');
      if (provider == IdentityProvider.google) {
        await prefs.setBool(_googleLinkedKey, true);
        if (session.pictureUrl != null) {
          await prefs.setString(_googlePictureUrlKey, session.pictureUrl!);
        }
      }
      if (_disposed) return;
      state = state.copyWith(
        entryChoice: EntryChoice.account,
        isAccountVerified: false,
      );
      await refreshProfile();
    } on Object {
      await manager.restoreSnapshot(snapshot);
      rethrow;
    }
  }

  // ------------------------------------------------------------ link identity
  Future<void> linkIdentity({
    required IdentityProvider provider,
    required String token,
  }) async {
    await ref
        .read(authRepositoryProvider)
        .linkIdentity(provider: provider, token: token);
    await refreshProfile();
  }

  // ------------------------------------------------------------ profile
  Future<void> refreshProfile() async {
    if (!state.isAccountMode) return;
    try {
      final profile = await ref.read(profileRepositoryProvider).getProfile();
      final prefs = await SharedPreferences.getInstance();
      if (profile.hasGoogle) {
        await prefs.setBool(_googleLinkedKey, true);
      }
      if (profile.isAccount) {
        await ref.read(authSessionManagerProvider).markAsAccount();
      }
      if (_disposed) return;
      state = state.copyWith(
        isAccountVerified: profile.isAccount,
        connectedProviders: profile.connectedProviders,
        avatarUrl: profile.avatarUrl,
      );
    } on Object {
      // 401 or network — try silent Google recovery if we know Google was
      // linked on a previous session. Otherwise stay in unverified state.
      await _trySilentGoogleRecovery();
    }
  }

  // ------------------------------------------------------------ sign out
  Future<void> signOut() async {
    try {
      await ref.read(authRepositoryProvider).signOut();
    } finally {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_entryChoiceKey);
      await prefs.remove(_googleLinkedKey);
      await prefs.remove(_googlePictureUrlKey);
      await prefs.remove(_googleRecoveryAttemptKey);
      if (_disposed) return;
      state = state.copyWith(
        entryChoice: null,
        isAccountVerified: false,
        connectedProviders: const {},
        avatarUrl: null,
      );
    }
  }

  // ------------------------------------------------------------ silent recovery
  Future<void> _trySilentGoogleRecovery({bool force = false}) async {
    if (_googleRecoveryInProgress) return;
    _googleRecoveryInProgress = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_googleLinkedKey) != true) return;

      final now = DateTime.now().toUtc();
      final lastAttempt = DateTime.tryParse(
        prefs.getString(_googleRecoveryAttemptKey) ?? '',
      );
      if (!force &&
          lastAttempt != null &&
          now.difference(lastAttempt).inHours < 24) {
        return;
      }
      await prefs.setString(_googleRecoveryAttemptKey, now.toIso8601String());

      final social = ref.read(authSocialDataSourceProvider);
      final token = await social.tryGoogleIdTokenSilently();
      if (token == null) return;

      final session = await ref
          .read(authRepositoryProvider)
          .signInWithProvider(provider: IdentityProvider.google, token: token);
      final prefs2 = await SharedPreferences.getInstance();
      await prefs2.setString(_entryChoiceKey, 'account');
      await prefs2.setBool(_googleLinkedKey, true);
      if (session.pictureUrl != null) {
        await prefs2.setString(_googlePictureUrlKey, session.pictureUrl!);
      }
      if (_disposed) return;
      state = state.copyWith(
        entryChoice: EntryChoice.account,
        isAccountVerified: false,
      );
      await refreshProfile();
    } on Object {
      // Silent recovery failed — user stays in unverified state and can sign
      // out from Settings to re-authenticate.
    } finally {
      _googleRecoveryInProgress = false;
    }
  }

  // ------------------------------------------------------------ snapshot helpers
  //
  // Exposed for the login/settings screens so the sign-in flow can pre-capture
  // a snapshot and roll back on outer failure (e.g., if the merge dialog
  // throws after `signInWithProvider` returned). The controller's own
  // rollback handles failures inside `signInWithProvider`.
  Future<SessionSnapshot> captureSnapshot() =>
      ref.read(authSessionManagerProvider).captureSnapshot();

  Future<void> restoreSnapshot(SessionSnapshot snapshot) async {
    await ref.read(authSessionManagerProvider).restoreSnapshot(snapshot);
    await _initialize();
  }
}
