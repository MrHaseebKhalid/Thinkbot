import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// PBKDF2-HMAC-SHA256 password hashing for local (offline) accounts.
///
/// Local mode exists so the app is usable before Firebase is connected; it
/// still must not store passwords in plain text the way the first version
/// did. Firebase accounts never touch this class: Firebase Auth handles
/// hashing on its servers.
class PasswordHasher {
  const PasswordHasher({this.iterations = 60000});

  /// Work factor. High enough to slow brute force on a stolen device
  /// backup, low enough to stay well under a second on a budget phone.
  final int iterations;

  static const int _saltLength = 16;
  static const int _keyLength = 32;

  /// Returns a fresh random salt, base64 encoded.
  String newSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(_saltLength, (_) => random.nextInt(256));
    return base64Encode(bytes);
  }

  /// Derives the base64 hash of [password] with [salt].
  String hash(String password, String salt) {
    final key = _pbkdf2(
      utf8.encode(password),
      base64Decode(salt),
      iterations,
      _keyLength,
    );
    return base64Encode(key);
  }

  /// Constant-time comparison, so response timing doesn't reveal how many
  /// leading bytes of a guess were right.
  bool verify(String password, String salt, String expectedHash) {
    final actual = base64Decode(hash(password, salt));
    final expected = base64Decode(expectedHash);
    if (actual.length != expected.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual[i] ^ expected[i];
    }
    return diff == 0;
  }

  // RFC 8018 PBKDF2 with HMAC-SHA256 as the PRF. 32 bytes fit in a single
  // SHA-256 block, but the loop handles any length for completeness.
  static Uint8List _pbkdf2(
    List<int> password,
    List<int> salt,
    int iterations,
    int length,
  ) {
    final hmac = Hmac(sha256, password);
    final output = BytesBuilder();
    var block = 1;
    while (output.length < length) {
      final blockIndex = Uint8List(4)..buffer.asByteData().setUint32(0, block);
      var u = hmac.convert([...salt, ...blockIndex]).bytes;
      final t = Uint8List.fromList(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      output.add(t);
      block++;
    }
    return Uint8List.fromList(output.toBytes().sublist(0, length));
  }
}
