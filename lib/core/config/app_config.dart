import 'package:firebase_core/firebase_core.dart';

/// Which server-side path the app uses to reach Gemini.
enum AiBackend {
  /// A callable Cloud Function (`functions/`) that reads the Gemini key from
  /// Secret Manager. Needs the Firebase Blaze plan.
  cloudFunction,

  /// Firebase AI Logic: Firebase holds the Gemini key and proxies the call.
  /// Works on the free Spark plan, but Firebase requires App Check for it,
  /// which only verifies apps distributed through Google Play.
  firebaseAiLogic,

  /// ThinkBOT's own gateway on Cloudflare Workers (`worker/`): holds the
  /// Gemini key, checks the Firebase sign-in and applies per-user limits.
  /// Free, and works for APKs installed from GitHub.
  worker,
}

/// Build-time configuration, read from `--dart-define` values.
///
/// Nothing here is secret. Firebase client options identify the project but
/// do not grant access on their own; Firestore rules and Auth do that. The
/// Gemini key is never part of this file or of any client build.
abstract final class AppConfig {
  /// `worker` (default, free), `ai_logic` (free, needs App Check via
  /// Google Play) or `functions` (Blaze plan).
  static const String _aiBackend = String.fromEnvironment(
    'AI_BACKEND',
    defaultValue: 'worker',
  );

  /// Base URL of the AI gateway Worker. Not a secret: the Worker only
  /// answers verified ThinkBOT users.
  static const String aiWorkerUrl = String.fromEnvironment(
    'AI_WORKER_URL',
    defaultValue: 'https://thinkbot-ai.mrhaseebkhalid.workers.dev',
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

  /// Unknown values fall back to the Worker, the one backend that works
  /// for every build, so a typo in a build variable can't switch AI off.
  static AiBackend get aiBackend => switch (_aiBackend) {
    'functions' => AiBackend.cloudFunction,
    'ai_logic' => AiBackend.firebaseAiLogic,
    _ => AiBackend.worker,
  };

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
