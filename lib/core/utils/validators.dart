/// Form validators shared by the auth and profile screens.
///
/// Each returns `null` when the value is valid, or a short, user-facing
/// message when it is not, matching Flutter's [FormField.validator] contract.
abstract final class Validators {
  // Deliberately simple: the server is the real authority on whether an
  // address exists. This only catches obvious typos before a round trip.
  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static const int minPasswordLength = 8;
  static const int maxNameLength = 40;

  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Please enter your email';
    if (!_email.hasMatch(text)) return 'Please enter a valid email';
    return null;
  }

  static String? password(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'Please enter your password';
    if (text.length < minPasswordLength) {
      return 'Use at least $minPasswordLength characters';
    }
    return null;
  }

  /// Sign-in only checks presence: an older account may predate the
  /// current length rule, and the server decides if it is correct.
  static String? requiredPassword(String? value) {
    if ((value ?? '').isEmpty) return 'Please enter your password';
    return null;
  }

  static String? name(String? value, {String field = 'name'}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Please enter your $field';
    if (text.length < 2) return 'Your $field looks too short';
    if (text.length > maxNameLength) return 'Your $field looks too long';
    return null;
  }

  /// Builds a validator that checks a confirmation field against [original].
  static String? Function(String?) matches(
    String Function() original, {
    String message = 'Passwords do not match',
  }) {
    return (value) => value == original() ? null : message;
  }
}
