import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/screens/verify_email_screen.dart';
import '../features/chat/chat_controller.dart';
import '../features/chat/screens/chat_screen.dart';
import '../features/onboarding/screens/opener_screen.dart';
import '../features/onboarding/screens/splash_screen.dart';
import 'app_dependencies.dart';

/// Root widget. Shows the boot splash while [AppDependencies.create] runs,
/// then hands over to [ThinkBotApp].
class ThinkBotBootstrap extends StatefulWidget {
  const ThinkBotBootstrap({super.key, this.loadDependencies});

  /// Overridable for tests; defaults to the real startup.
  final Future<AppDependencies> Function()? loadDependencies;

  @override
  State<ThinkBotBootstrap> createState() => _ThinkBotBootstrapState();
}

class _ThinkBotBootstrapState extends State<ThinkBotBootstrap> {
  late final Future<AppDependencies> _dependencies =
      (widget.loadDependencies ?? AppDependencies.create)();
  bool _splashDone = false;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppDependencies>(
      future: _dependencies,
      builder: (context, snapshot) {
        final dependencies = snapshot.data;
        if (dependencies != null && _splashDone) {
          return ThinkBotApp(dependencies: dependencies);
        }
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          home: snapshot.hasError
              ? _StartupError(error: snapshot.error!)
              : SplashScreen(
                  onFinished: () => setState(() => _splashDone = true),
                ),
        );
      },
    );
  }
}

/// The app once storage and backends are ready.
class ThinkBotApp extends StatelessWidget {
  const ThinkBotApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppDependencies>.value(value: dependencies),
        ChangeNotifierProvider(
          create: (_) => AuthController(dependencies.auth),
        ),
        // Chat state follows the signed-in user: switching or signing out
        // swaps or clears the data it shows.
        ChangeNotifierProxyProvider<AuthController, ChatController>(
          create: (_) =>
              ChatController(chats: dependencies.chats, ai: dependencies.ai),
          update: (_, auth, chat) => chat!..attachUser(auth.user?.uid),
        ),
      ],
      child: MaterialApp(
        title: 'ThinkBOT',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        home: const AuthGate(),
      ),
    );
  }
}

/// Picks the first screen from the auth state. Screens pushed on top (sign
/// in, profile) pop back to this route, which then shows the right page.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (!auth.isReady && auth.user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!auth.isSignedIn) return const OpenerScreen();
    if (auth.needsEmailVerification) return const VerifyEmailScreen();
    return const ChatScreen();
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'ThinkBOT could not start. Please close and reopen the app.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
        ),
      ),
    );
  }
}
