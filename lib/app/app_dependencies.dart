import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../core/config/app_config.dart';
import '../data/firebase/cloud_function_ai_repository.dart';
import '../data/firebase/firebase_ai_logic_repository.dart';
import '../data/firebase/firebase_auth_repository.dart';
import '../data/firebase/firestore_chat_repository.dart';
import '../data/firebase/worker_ai_repository.dart';
import '../data/local/local_auth_repository.dart';
import '../data/local/local_chat_repository.dart';
import '../data/local/unavailable_ai_repository.dart';
import '../data/repositories/ai_repository.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/chat_repository.dart';

/// Where this build keeps accounts and chats.
enum BackendMode {
  /// Firebase Auth, Firestore and a keyless AI backend.
  firebase,

  /// Device-only storage; used until Firebase is connected.
  local,
}

/// The repositories the whole app shares, chosen once at startup.
class AppDependencies {
  const AppDependencies({
    required this.mode,
    required this.auth,
    required this.chats,
    required this.ai,
  });

  final BackendMode mode;
  final AuthRepository auth;
  final ChatRepository chats;
  final AiRepository ai;

  /// Hive box used by the first version of the app. It held passwords in
  /// plain text, so it is deleted on startup rather than migrated.
  static const String legacyBoxName = 'dataBox';

  /// Initialises storage and picks Firebase when it is configured, falling
  /// back to local mode otherwise so the app always starts.
  static Future<AppDependencies> create() async {
    await Hive.initFlutter();
    await _removeLegacyData();

    if (await _initFirebase()) {
      return AppDependencies(
        mode: BackendMode.firebase,
        auth: FirebaseAuthRepository(),
        chats: FirestoreChatRepository(),
        ai: switch (AppConfig.aiBackend) {
          AiBackend.cloudFunction => CloudFunctionAiRepository(
            region: AppConfig.functionsRegion,
          ),
          AiBackend.firebaseAiLogic => FirebaseAiLogicRepository(),
          AiBackend.worker => WorkerAiRepository(
            endpoint: Uri.parse(AppConfig.aiWorkerUrl),
          ),
        },
      );
    }

    return AppDependencies(
      mode: BackendMode.local,
      auth: await LocalAuthRepository.open(),
      chats: await LocalChatRepository.open(),
      ai: const UnavailableAiRepository(),
    );
  }

  /// Returns `true` when Firebase started. Options come from dart-defines
  /// first, then from the platform config file (google-services.json).
  static Future<bool> _initFirebase() async {
    try {
      final options = AppConfig.firebaseOptions;
      if (options != null) {
        await Firebase.initializeApp(options: options);
      } else if (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS) {
        // Throws when no google-services.json / GoogleService-Info.plist
        // was bundled, which simply means Firebase isn't set up yet.
        await Firebase.initializeApp();
      } else {
        return false;
      }
      await _activateAppCheck();
      return true;
    } catch (error) {
      debugPrint('Firebase not configured, using local mode: $error');
      return false;
    }
  }

  /// Turns on Firebase App Check so Firebase AI Logic and the Cloud Function
  /// only answer requests that carry a token from this app.
  ///
  /// Release builds attest with Play Integrity. Debug builds use the debug
  /// provider: the first run logs a debug token, which must be added under
  /// App Check -> Apps -> Manage debug tokens before AI replies work while
  /// enforcement is on. Failures are logged, never fatal, so sign-in and
  /// chat history keep working even if attestation is unavailable.
  static Future<void> _activateAppCheck() async {
    try {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: kDebugMode
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleDeviceCheckProvider(),
      );
    } catch (error) {
      debugPrint('App Check could not start: $error');
    }
  }

  static Future<void> _removeLegacyData() async {
    try {
      if (await Hive.boxExists(legacyBoxName)) {
        await Hive.deleteBoxFromDisk(legacyBoxName);
      }
    } catch (error) {
      // Never block startup on cleanup; it is retried next launch.
      debugPrint('Could not remove legacy data: $error');
    }
  }
}
