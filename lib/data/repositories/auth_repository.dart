import '../models/app_user.dart';

/// Account operations the UI relies on.
///
/// Implementations throw `AppFailure` with a user-facing message on any
/// error, so callers can show `failure.message` directly.
abstract interface class AuthRepository {
  /// Emits the current user on listen, then on every sign-in or sign-out.
  Stream<AppUser?> authStateChanges();

  AppUser? get currentUser;

  /// Whether this backend sends verification emails. Local accounts don't.
  bool get requiresEmailVerification;

  /// Whether [sendPasswordReset] can email a reset link.
  bool get supportsPasswordReset;

  Future<AppUser> signIn({required String email, required String password});

  Future<AppUser> signUp({
    required String displayName,
    required String email,
    required String password,
  });

  Future<void> sendPasswordReset(String email);

  Future<void> sendEmailVerification();

  /// Re-reads the user from the backend, e.g. after they tap the link in a
  /// verification email. Returns `null` if they were signed out meanwhile.
  Future<AppUser?> reloadUser();

  Future<AppUser> updateDisplayName(String displayName);

  /// Requires the current password so a stolen, unlocked phone can't be
  /// used to take over the account.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// Checks [password] against the signed-in account without changing
  /// anything. Throws `AppFailure` when it is wrong. Used before destructive
  /// steps such as deleting the account and its chats.
  Future<void> confirmPassword(String password);

  Future<void> signOut();

  /// Deletes the account after confirming the password. Chat data is removed
  /// by the caller through `ChatRepository.deleteAll` first.
  Future<void> deleteAccount({required String password});
}
