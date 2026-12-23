import 'package:flutter/material.dart';

import 'app/thinkbot_app.dart';

/// Entry point. Startup work (storage, Firebase, backend choice) happens in
/// [ThinkBotBootstrap] behind the splash animation.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ThinkBotBootstrap());
}
