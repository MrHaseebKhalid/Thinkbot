import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Full-width main action. Shows a spinner and ignores taps while
/// [isLoading], which also prevents duplicate sign-up or send requests.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.textPrimary,
              ),
            )
          : Text(label),
    );
  }
}
