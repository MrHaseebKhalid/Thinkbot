import 'dart:async';
import 'dart:math';

import 'package:hive/hive.dart';

import '../../core/errors/app_failure.dart';
import '../models/app_user.dart';
import '../repositories/auth_repository.dart';
import 'password_hasher.dart';

/// Device-only accounts stored in Hive.
///
/// Used when Firebase isn't configured, and in tests. Accounts never leave
/// the phone, so there is no email verification or reset email; the UI hides
/// those options through [requiresEmailVerification] and
/// [supportsPasswordReset].
class LocalAuthRepository implements AuthRepository {
  LocalAuthRepository({
    required Box<dynamic> accounts,
    required Box<dynamic> session,
    PasswordHasher hasher = const PasswordHasher(),
  }) : _accounts = accounts,
       _session = session,
       _hasher = hasher {
    _current = _restoreSession();
  }

  static const String accountsBoxName = 'local_accounts';
  static const String sessionBoxName = 'local_session';
  static const String _sessionKey = 'currentEmail';

  // Accounts are keyed by lower-cased email so lookups are case-insensitive.
  final Box<dynamic> _accounts;
  final Box<dynamic> _session;
  final PasswordHasher _hasher;

  final StreamController<AppUser?> _changes =
      StreamController<AppUser?>.broadcast();
  AppUser? _current;

  /// Opens the Hive boxes this repository needs.
  static Future<LocalAuthRepository> open() async {
    return LocalAuthRepository(
      accounts: await Hive.openBox<dynamic>(accountsBoxName),
      session: await Hive.openBox<dynamic>(sessionBoxName),
    );
  }

  @override
  AppUser? get currentUser => _current;

  @override
  bool get requiresEmailVerification => false;

  /// Local accounts have no email channel to send a reset link through.
  @override
  bool get supportsPasswordReset => false;

  @override
  Stream<AppUser?> authStateChanges() {
    // Same contract as FirebaseAuth: the current user first, then changes.
    // Listening to the broadcast stream before emitting avoids a gap where a
    // change could slip past a new listener.
    StreamSubscription<AppUser?>? subscription;
    late final StreamController<AppUser?> controller;
    controller = StreamController<AppUser?>(
      onListen: () {
        subscription = _changes.stream.listen(controller.add);
        controller.add(_current);
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final record = _record(email);
    // Same message for "no account" and "wrong password", so the screen
    // doesn't reveal which emails are registered.
    if (record == null ||
        !_hasher.verify(
          password,
          record['salt'] as String,
          record['hash'] as String,
        )) {
      throw const AppFailure(
        'Incorrect email or password.',
        code: 'invalid-credentials',
      );
    }
    return _startSession(record);
  }

  @override
  Future<AppUser> signUp({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final key = _key(email);
    if (_accounts.containsKey(key)) {
      throw const AppFailure(
        'An account with this email already exists.',
        code: 'email-in-use',
      );
    }
    final salt = _hasher.newSalt();
    final record = <String, dynamic>{
      'uid': _newUid(),
      'email': email.trim(),
      'displayName': displayName.trim(),
      'salt': salt,
      'hash': _hasher.hash(password, salt),
    };
    await _accounts.put(key, record);
    return _startSession(record);
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    throw const AppFailure(
      'Password reset needs an online account. Connect Firebase to enable it.',
      code: 'unsupported',
    );
  }

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<AppUser?> reloadUser() async => _current;

  @override
  Future<AppUser> updateDisplayName(String displayName) async {
    final record = _requireCurrentRecord();
    record['displayName'] = displayName.trim();
    await _accounts.put(_key(record['email'] as String), record);
    return _emit(_toUser(record))!;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final record = _requireCurrentRecord();
    _confirmPassword(record, currentPassword);
    final salt = _hasher.newSalt();
    record
      ..['salt'] = salt
      ..['hash'] = _hasher.hash(newPassword, salt);
    await _accounts.put(_key(record['email'] as String), record);
  }

  @override
  Future<void> confirmPassword(String password) async =>
      _confirmPassword(_requireCurrentRecord(), password);

  @override
  Future<void> signOut() async {
    await _session.delete(_sessionKey);
    _emit(null);
  }

  @override
  Future<void> deleteAccount({required String password}) async {
    final record = _requireCurrentRecord();
    _confirmPassword(record, password);
    await _accounts.delete(_key(record['email'] as String));
    await signOut();
  }

  /// Closes the change stream; call when the repository is discarded.
  Future<void> dispose() => _changes.close();

  // --- helpers -------------------------------------------------------------

  String _key(String email) => email.trim().toLowerCase();

  Map<String, dynamic>? _record(String email) {
    final raw = _accounts.get(_key(email));
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  Map<String, dynamic> _requireCurrentRecord() {
    final user = _current;
    final record = user == null ? null : _record(user.email);
    if (record == null) {
      throw const AppFailure('Please sign in again.', code: 'no-session');
    }
    return record;
  }

  void _confirmPassword(Map<String, dynamic> record, String password) {
    final ok = _hasher.verify(
      password,
      record['salt'] as String,
      record['hash'] as String,
    );
    if (!ok) {
      throw const AppFailure(
        'Your current password is incorrect.',
        code: 'wrong-password',
      );
    }
  }

  AppUser? _restoreSession() {
    final email = _session.get(_sessionKey);
    if (email is! String) return null;
    final record = _record(email);
    return record == null ? null : _toUser(record);
  }

  Future<AppUser> _startSession(Map<String, dynamic> record) async {
    await _session.put(_sessionKey, record['email']);
    return _emit(_toUser(record))!;
  }

  AppUser? _emit(AppUser? user) {
    _current = user;
    _changes.add(user);
    return user;
  }

  AppUser _toUser(Map<String, dynamic> record) => AppUser(
    uid: record['uid'] as String,
    email: record['email'] as String,
    displayName: record['displayName'] as String? ?? '',
  );

  String _newUid() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }
}
