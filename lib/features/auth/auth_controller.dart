import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/app_failure.dart';
import '../../data/models/app_user.dart';
import '../../data/repositories/auth_repository.dart';

/// Session state for the whole app.
///
/// Screens call the action methods and read [user] and [isBusy]; errors
/// come back as [AppFailure] for the screen to show, so this class holds
/// no UI code.
class AuthController extends ChangeNotifier {
  AuthController(this._repository) {
    _user = _repository.currentUser;
    _subscription = _repository.authStateChanges().listen((user) {
      _user = user;
      _ready = true;
      notifyListeners();
    });
  }

  final AuthRepository _repository;
  late final StreamSubscription<AppUser?> _subscription;

  AppUser? _user;
  bool _ready = false;
  bool _busy = false;

  AppUser? get user => _user;
  bool get isSignedIn => _user != null;

  /// `false` until the backend has reported the first auth state, so the
  /// app doesn't flash the sign-in screen for a user who is signed in.
  bool get isReady => _ready;

  /// `true` while a request is in flight; buttons disable themselves.
  bool get isBusy => _busy;

  bool get requiresEmailVerification => _repository.requiresEmailVerification;

  bool get supportsPasswordReset => _repository.supportsPasswordReset;

  /// Signed in but still waiting for the user to confirm their email.
  bool get needsEmailVerification =>
      requiresEmailVerification && _user != null && !_user!.emailVerified;

  Future<void> signIn(String email, String password) =>
      _run(() => _repository.signIn(email: email, password: password));

  Future<void> signUp({
    required String displayName,
    required String email,
    required String password,
  }) => _run(
    () => _repository.signUp(
      displayName: displayName,
      email: email,
      password: password,
    ),
  );

  Future<void> sendPasswordReset(String email) =>
      _run(() => _repository.sendPasswordReset(email));

  Future<void> resendVerificationEmail() =>
      _run(_repository.sendEmailVerification);

  /// Re-reads the user after they tap the verification link.
  Future<bool> refreshVerification() async {
    await _run(() async {
      _user = await _repository.reloadUser();
    });
    notifyListeners();
    return _user?.emailVerified ?? false;
  }

  Future<void> updateDisplayName(String name) => _run(() async {
    _user = await _repository.updateDisplayName(name);
  });

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => _run(
    () => _repository.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    ),
  );

  Future<void> signOut() => _run(_repository.signOut);

  /// Deletes the account and, through [deleteUserData], everything stored
  /// for it. The password is checked first, so a wrong password never
  /// removes any data.
  Future<void> deleteAccount({
    required String password,
    required Future<void> Function(String uid) deleteUserData,
  }) => _run(() async {
    final uid = _user?.uid;
    if (uid == null) return;
    await _repository.confirmPassword(password);
    await deleteUserData(uid);
    await _repository.deleteAccount(password: password);
  });

  /// Runs [action] with the busy flag set and normalises errors.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    notifyListeners();
    try {
      await action();
    } on AppFailure {
      rethrow;
    } catch (error) {
      debugPrint('Auth action failed: $error');
      throw AppFailure.unknown;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
