import 'package:flutter_test/flutter_test.dart';
import 'package:think_bot/core/utils/validators.dart';

void main() {
  group('Validators.email', () {
    test('rejects empty and malformed addresses', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('   '), isNotNull);
      expect(Validators.email('haseeb'), isNotNull);
      expect(Validators.email('haseeb@mail'), isNotNull);
      expect(Validators.email('has eeb@mail.com'), isNotNull);
    });

    test('accepts a normal address and ignores surrounding spaces', () {
      expect(Validators.email('haseeb@example.com'), isNull);
      expect(Validators.email('  haseeb@example.com  '), isNull);
    });
  });

  group('Validators.password', () {
    test('enforces the minimum length for new passwords', () {
      expect(Validators.password(''), isNotNull);
      expect(Validators.password('short'), isNotNull);
      expect(Validators.password('longenough'), isNull);
    });

    test('sign-in only requires a value', () {
      expect(Validators.requiredPassword(''), isNotNull);
      expect(Validators.requiredPassword('x'), isNull);
    });
  });

  group('Validators.name', () {
    test('checks presence and length', () {
      expect(Validators.name(''), isNotNull);
      expect(Validators.name('H'), isNotNull);
      expect(Validators.name('Haseeb'), isNull);
      expect(Validators.name('x' * 41), isNotNull);
    });

    test('names the field in its message', () {
      expect(Validators.name('', field: 'first name'), contains('first name'));
    });
  });

  test('Validators.matches compares against the live original value', () {
    var original = 'password123';
    final validator = Validators.matches(() => original);
    expect(validator('password123'), isNull);
    original = 'changed';
    expect(validator('password123'), isNotNull);
  });
}
