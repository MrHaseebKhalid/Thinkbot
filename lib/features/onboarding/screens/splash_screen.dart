import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Boot animation shown while storage and Firebase start up.
///
/// Types a few status lines, then calls [onFinished]. The app only leaves
/// the splash once both this animation and startup are done, so a fast
/// phone still sees the brand moment and a slow one never sees a blank
/// screen.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.onFinished});

  final VoidCallback? onFinished;

  static const List<String> lines = [
    'System Booting…',
    'Loading Neural Modules…',
    'Ready to Think',
  ];

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const Duration _charDelay = Duration(milliseconds: 35);
  static const Duration _linePause = Duration(milliseconds: 350);

  int _line = 0;
  int _chars = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  void _tick() {
    final text = SplashScreen.lines[_line];
    if (_chars < text.length) {
      _timer = Timer(_charDelay, () {
        if (!mounted) return;
        setState(() => _chars++);
        _tick();
      });
    } else if (_line < SplashScreen.lines.length - 1) {
      _timer = Timer(_linePause, () {
        if (!mounted) return;
        setState(() {
          _line++;
          _chars = 0;
        });
        _tick();
      });
    } else {
      _timer = Timer(_linePause, () => widget.onFinished?.call());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = SplashScreen.lines[_line].substring(0, _chars);
    return Scaffold(
      body: Center(
        child: Semantics(
          label: 'ThinkBOT is starting',
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 22,
              color: AppColors.textPrimary,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ),
    );
  }
}
