import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:think_bot/data/local/password_hasher.dart';

String _hex(String base64Value) => base64Decode(
  base64Value,
).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

void main() {
  final salt = base64Encode(utf8.encode('salt'));

  // Published PBKDF2-HMAC-SHA256 test vectors (P="password", S="salt",
  // dkLen=32), which prove the implementation matches the standard.
  test('matches the PBKDF2-HMAC-SHA256 vector for c=1', () {
    const hasher = PasswordHasher(iterations: 1);
    expect(
      _hex(hasher.hash('password', salt)),
      '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b',
    );
  });

  test('matches the PBKDF2-HMAC-SHA256 vector for c=2', () {
    const hasher = PasswordHasher(iterations: 2);
    expect(
      _hex(hasher.hash('password', salt)),
      'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43',
    );
  });

  test('verify accepts the right password and rejects others', () {
    const hasher = PasswordHasher(iterations: 10);
    final userSalt = hasher.newSalt();
    final stored = hasher.hash('correct horse', userSalt);
    expect(hasher.verify('correct horse', userSalt, stored), isTrue);
    expect(hasher.verify('correct horsE', userSalt, stored), isFalse);
  });

  test('new salts are random', () {
    const hasher = PasswordHasher();
    expect(hasher.newSalt(), isNot(hasher.newSalt()));
  });
}
