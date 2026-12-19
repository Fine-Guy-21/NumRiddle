import 'package:numriddle/domain/entities/profile.dart';
import 'package:numriddle/domain/entities/session.dart';

abstract class AuthRepository {
  /// Signs in (or creates) a guest session for this device.
  Future<Session> signInAsGuest();

  /// Exchanges a provider identity token for an account session.
  Future<Session> signInWithProvider({
    required IdentityProvider provider,
    required String token,
  });

  /// Rotates the current session's tokens.
  Future<Session> refreshSession();

  /// Revokes the current session on the server and clears local state.
  Future<void> signOut();

  /// Reads the locally stored session, if any.
  Future<Session?> currentSession();

  /// Links a provider identity to the current account session.
  Future<void> linkIdentity({
    required IdentityProvider provider,
    required String token,
  });

  /// Marks the current session as an account session (client-side flag used
  /// to prevent refresh from silently creating a guest on session expiry).
  Future<void> markAsAccount();
}
