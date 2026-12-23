import 'package:flutter/material.dart';

/// Scrollable, centred page body for forms.
///
/// Caps the content width so forms stay readable on tablets and foldables,
/// and scrolls when the keyboard is open instead of overflowing.
class FormPage extends StatelessWidget {
  const FormPage({super.key, required this.children, this.maxWidth = 460});

  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

/// The "ThinkBOT" wordmark used on the opener and auth screens.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Text(
      'ThinkBOT',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w600,
        letterSpacing: 1,
      ),
    );
  }
}
