/// A failure the UI can show to the user as-is.
///
/// Repositories translate SDK-specific exceptions (Firebase, Hive, HTTP)
/// into [AppFailure] so screens never depend on backend error types and
/// never leak raw technical messages.
class AppFailure implements Exception {
  const AppFailure(this.message, {this.code});

  /// Short, human-readable explanation suitable for a snackbar.
  final String message;

  /// Optional machine-readable code, useful for tests and analytics.
  final String? code;

  static const AppFailure unknown = AppFailure(
    'Something went wrong. Please try again.',
    code: 'unknown',
  );

  static const AppFailure network = AppFailure(
    'You appear to be offline. Check your connection and try again.',
    code: 'network',
  );

  @override
  String toString() => 'AppFailure(${code ?? '-'}): $message';
}
