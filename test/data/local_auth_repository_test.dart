import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:think_bot/core/errors/app_failure.dart';
import 'package:think_bot/data/local/local_auth_repository.dart';
import 'package:think_bot/data/local/password_hasher.dart';

void main() {
  late Directory dir;
  late Box<dynamic> accounts;
  late Box<dynamic> session;

  // Few iterations keep the suite fast; the algorithm itself is covered by
  // the PBKDF2 vector tests.
  LocalAuthRepository build() => LocalAuthRepository(
    accounts: accounts,
    session: session,
    hasher: const PasswordHasher(iterations: 10),
  );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('thinkbot_auth_');
    Hive.init(dir.path);
    accounts = await Hive.openBox<dynamic>('accounts');
    session = await Hive.openBox<dynamic>('session');
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  test('sign up signs the user in and never stores the password', () async {
    final repo = build();
    final user = await repo.signUp(
      displayName: 'Haseeb Khalid',
      email: 'Haseeb@Example.com',
      password: 'supersecret',
    );

    expect(repo.currentUser, user);
    expect(user.firstName, 'Haseeb');
    expect(user.initials, 'HK');
    final stored = accounts.values.single as Map;
    expect(stored.values, isNot(contains('supersecret')));
  });

  test('rejects a second account with the same email', () async {
    final repo = build();
    await repo.signUp(
      displayName: 'A',
      email: 'a@example.com',
      password: 'password1',
    );
    expect(
      () => repo.signUp(
        displayName: 'B',
        email: 'A@EXAMPLE.COM',
        password: 'password2',
      ),
      throwsA(isA<AppFailure>()),
    );
  });

  test('sign in checks the password case-insensitively by email', () async {
    final repo = build();
    await repo.signUp(
      displayName: 'Zoha',
      email: 'zoha@example.com',
      password: 'password1',
    );
    await repo.signOut();
    expect(repo.currentUser, isNull);

    await expectLater(
      repo.signIn(email: 'zoha@example.com', password: 'wrong-pass'),
      throwsA(isA<AppFailure>()),
    );
    final user = await repo.signIn(
      email: 'ZOHA@example.com',
      password: 'password1',
    );
    expect(user.email, 'zoha@example.com');
  });

  test('restores the session after a restart', () async {
    await build().signUp(
      displayName: 'Haseeb',
      email: 'h@example.com',
      password: 'password1',
    );
    final restarted = build();
    expect(restarted.currentUser?.email, 'h@example.com');
  });

  test('change password requires the current password', () async {
    final repo = build();
    await repo.signUp(
      displayName: 'Haseeb',
      email: 'h@example.com',
      password: 'password1',
    );
    await expectLater(
      repo.changePassword(currentPassword: 'nope', newPassword: 'password2'),
      throwsA(isA<AppFailure>()),
    );
    await repo.changePassword(
      currentPassword: 'password1',
      newPassword: 'password2',
    );
    await repo.signOut();
    await repo.signIn(email: 'h@example.com', password: 'password2');
  });

  test('delete account removes it and signs out', () async {
    final repo = build();
    await repo.signUp(
      displayName: 'Haseeb',
      email: 'h@example.com',
      password: 'password1',
    );
    await repo.deleteAccount(password: 'password1');
    expect(repo.currentUser, isNull);
    expect(accounts.isEmpty, isTrue);
  });

  test('emits auth changes to listeners', () async {
    final repo = build();
    final events = <String?>[];
    final sub = repo.authStateChanges().listen((u) => events.add(u?.email));
    await repo.signUp(
      displayName: 'Haseeb',
      email: 'h@example.com',
      password: 'password1',
    );
    await repo.signOut();
    await Future<void>.delayed(Duration.zero);
    expect(events, [null, 'h@example.com', null]);
    await sub.cancel();
  });

  test('confirmPassword accepts only the current password', () async {
    final repo = build();
    await repo.signUp(
      displayName: 'Haseeb',
      email: 'h@example.com',
      password: 'password1',
    );
    await repo.confirmPassword('password1');
    await expectLater(
      repo.confirmPassword('password2'),
      throwsA(isA<AppFailure>()),
    );
  });
}
