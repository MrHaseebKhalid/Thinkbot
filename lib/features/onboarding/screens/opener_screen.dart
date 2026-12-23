import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/primary_button.dart';
import '../../auth/screens/sign_in_screen.dart';
import '../../auth/screens/sign_up_screen.dart';

/// First screen for signed-out users: what ThinkBOT is, and the way in.
class OpenerScreen extends StatelessWidget {
  const OpenerScreen({super.key});

  static const String illustration = 'assets/images/opener.png';

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Scaffold(
      body: FormPage(
        children: [
          const SizedBox(height: 12),
          const Text(
            'Welcome to',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, color: AppColors.textSecondary),
          ),
          const Wordmark(),
          const SizedBox(height: 8),
          // Scales with the screen so the button stays visible on small
          // phones without scrolling.
          SizedBox(
            height: (height * 0.42).clamp(220, 420),
            child: Image.asset(illustration, fit: BoxFit.contain),
          ),
          const SizedBox(height: 16),
          const Text(
            'From answering questions to helping with daily tasks, '
            'ThinkBOT is designed to assist you.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, height: 1.4),
          ),
          const SizedBox(height: 40),
          PrimaryButton(
            label: 'Get Started',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SignUpScreen()),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SignInScreen()),
            ),
            child: const Text('I already have an account'),
          ),
        ],
      ),
    );
  }
}
