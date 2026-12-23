import 'package:firebase_core/firebase_core.dart';

/// Which server-side path the app uses to reach Gemini.
enum AiBackend {
  /// A callable Cloud Function (`functions/`) that reads the Gemini key from
  /// Secret Manager. Needs the Firebase Blaze plan.
  cloudFunction,

  /// Firebase AI Logic: Firebase holds the Gemini key and proxies the call.
  /// Works on the free Spark plan.
  firebaseAiLogic,
}

/// Build-time configuration, read from `--dart-define` values.
///
/// Nothing here is secret. Firebase client options identify the project but
/// do not grant access on their own; Firestore rules and Auth do that. The
/// Gemini key is never part of this file or of any client build.
abstract final class AppConfig {
  /// `ai_logic` (default, free Spark plan) or `functions` (Blaze plan).
  static const String _aiBackend = String.fromEnvironment(
    'AI_BACKEND',
    defaultValue: 'ai_logic',
  );

  /// Region the `chat` Cloud Function is deployed to.
  static const String functionsRegion = String.fromEnvironment(
    'FUNCTIONS_REGION',
    defaultValue: 'us-central1',
  );

  // Firebase client options. Leave empty to rely on google-services.json
  // (Android) or to run in local mode when Firebase isn't set up yet.
  static const String _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String _senderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const String _projectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const String _storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );

  /// Anything other than `functions` falls back to AI Logic, so a typo in a
  /// build variable never points the app at a function that isn't deployed.
  static AiBackend get aiBackend => _aiBackend == 'functions'
      ? AiBackend.cloudFunction
      : AiBackend.firebaseAiLogic;

  /// Explicit Firebase options when every required value was supplied at
  /// build time, otherwise `null`.
  static FirebaseOptions? get firebaseOptions {
    if (_apiKey.isEmpty ||
        _appId.isEmpty ||
        _senderId.isEmpty ||
        _projectId.isEmpty) {
      return null;
    }
    return FirebaseOptions(
      apiKey: _apiKey,
      appId: _appId,
      messagingSenderId: _senderId,
      projectId: _projectId,
      storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
    );
  }
}
