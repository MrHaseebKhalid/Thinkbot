import 'package:firebase_auth/firebase_auth.dart';

import '../../core/errors/app_failure.dart';
import '../models/app_user.dart';
import '../repositories/auth_repository.dart';

/// [AuthRepository] backed by Firebase Authentication (email and password).
///
/// Firebase hashes and stores passwords on its servers; the app never sees
/// them after sign-in.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository([FirebaseAuth? auth])
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  Stream<AppUser?> authStateChanges() => _auth.userChanges().map(_map);

  @override
  AppUser? get currentUser => _map(_auth.currentUser);

  @override
  bool get requiresEmailVerification => true;

  @override
  bool get supportsPasswordReset => true;

  @override
  Future<AppUser> signIn({required String email, required String password}) =>
      _guard(() async {
        final credential = await _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        return _map(credential.user)!;
      });

  @override
  Future<AppUser> signUp({
    required String displayName,
    required String email,
    required String password,
  }) => _guard(() async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user!;
    await user.updateDisplayName(displayName.trim());
    await user.sendEmailVerification();
    await user.reload();
    return _map(_auth.currentUser)!;
  });

  @override
  Future<void> sendPasswordReset(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<void> sendEmailVerification() =>
      _guard(() async => _auth.currentUser?.sendEmailVerification());

  @override
  Future<AppUser?> reloadUser() => _guard(() async {
    await _auth.currentUser?.reload();
    return _map(_auth.currentUser);
  });

  @override
  Future<AppUser> updateDisplayName(String displayName) => _guard(() async {
    final user = _requireUser();
    await user.updateDisplayName(displayName.trim());
    await user.reload();
    return _map(_auth.currentUser)!;
  });

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => _guard(() async {
    final user = await _reauthenticate(currentPassword);
    await user.updatePassword(newPassword);
  });

  @override
  Future<void> confirmPassword(String password) =>
      _guard(() => _reauthenticate(password));

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> deleteAccount({required String password}) => _guard(() async {
    final user = await _reauthenticate(password);
    await user.delete();
  });

  // --- helpers -------------------------------------------------------------

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppFailure('Please sign in again.', code: 'no-session');
    }
    return user;
  }

  /// Sensitive operations need a recent sign-in; asking for the password
  /// right before them satisfies Firebase and protects an unlocked phone.
  Future<User> _reauthenticate(String password) async {
    final user = _requireUser();
    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: password,
    );
    await user.reauthenticateWithCredential(credential);
    return user;
  }

  static AppUser? _map(User? user) {
    if (user == null) return null;
    return AppUser(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName ?? '',
      emailVerified: user.emailVerified,
    );
  }

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (error) {
      throw mapError(error.code);
    }
  }

  /// Translates Firebase error codes into messages a user can act on.
  static AppFailure mapError(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-email':
        // One message for all of these, so the form doesn't reveal which
        // emails have accounts.
        return AppFailure('Incorrect email or password.', code: code);
      case 'email-already-in-use':
        return AppFailure(
          'An account with this email already exists.',
          code: code,
        );
      case 'weak-password':
        return AppFailure('Please choose a stronger password.', code: code);
      case 'user-disabled':
        return AppFailure('This account has been disabled.', code: code);
      case 'too-many-requests':
        return AppFailure(
          'Too many attempts. Please wait a moment and try again.',
          code: code,
        );
      case 'requires-recent-login':
        return AppFailure(
          'For your security, please sign in again first.',
          code: code,
        );
      case 'network-request-failed':
        return AppFailure.network;
      default:
        return AppFailure(AppFailure.unknown.message, code: code);
    }
  }
}
