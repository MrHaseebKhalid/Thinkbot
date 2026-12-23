import 'package:flutter/material.dart';

/// ThinkBOT colour palette.
///
/// The app keeps its original monochrome look (true black surfaces, white
/// text, layered greys) and adds a single ember accent from the
/// "Black & Ember" brand for primary actions and focus states. Keeping the
/// accent to one colour stops the UI from becoming noisy.
abstract final class AppColors {
  // Surfaces, from the deepest layer upward.
  static const Color background = Color(0xFF000000);
  static const Color surface = Color(0xFF121212);
  static const Color surfaceRaised = Color(0xFF1B1B1B);
  static const Color surfaceHigh = Color(0xFF2F2F2F);
  static const Color userBubble = Color(0xFF3D3D3D);

  // Text and icons.
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFB7B7B7);
  static const Color textMuted = Color(0xFF828282);

  // Lines and outlines.
  static const Color border = Color(0xFF2F2F2F);
  static const Color borderStrong = Color(0xFF5C5C5C);

  // Brand accent and status colours.
  static const Color ember = Color(0xFFFF8A3D);
  static const Color danger = Color(0xFFFF4D4D);
  static const Color success = Color(0xFF3DD68C);
}
