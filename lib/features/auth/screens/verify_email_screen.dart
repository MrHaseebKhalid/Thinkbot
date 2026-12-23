import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/primary_button.dart';
import '../auth_controller.dart';

/// Shown after sign-up until the user taps the link Firebase emailed them.
///
/// Replaces the old screen that asked for a code which was never sent.
/// Checks automatically every few seconds, so most people never need to
/// tap anything after verifying.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  static const Duration _pollEvery = Duration(seconds: 5);
  static const int _resendCooldownSeconds = 30;

  Timer? _poll;
  Timer? _cooldownTimer;
  int _cooldown = _resendCooldownSeconds;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(_pollEvery, (_) => _check(silent: true));
    _startCooldown();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldown = _resendCooldownSeconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _cooldown--);
      if (_cooldown <= 0) timer.cancel();
    });
  }

  Future<void> _check({bool silent = false}) async {
    final auth = context.read<AuthController>();
    if (auth.isBusy) return;
    try {
      final verified = await auth.refreshVerification();
      if (!verified && !silent && mounted) {
        showAppSnackBar(
          context,
          'Not verified yet. Tap the link in the email.',
        );
      }
    } on AppFailure catch (failure) {
      if (!silent && mounted) showAppSnackBar(context, failure.message);
    }
  }

  Future<void> _resend() async {
    try {
      await context.read<AuthController>().resendVerificationEmail();
      if (!mounted) return;
      _startCooldown();
      showAppSnackBar(context, 'Verification email sent.');
    } on AppFailure catch (failure) {
      if (mounted) showAppSnackBar(context, failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final email = auth.user?.email ?? 'your email';
    return Scaffold(
      body: FormPage(
        children: [
          const SizedBox(height: 48),
          const Icon(
            Icons.mark_email_unread_outlined,
            size: 72,
            color: AppColors.ember,
          ),
          const SizedBox(height: 24),
          const Text(
            "Verify it's you",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Text(
            'We sent a verification link to $email. Open it on this phone '
            'and you will be signed in automatically.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 40),
          PrimaryButton(
            label: "I've verified my email",
            isLoading: auth.isBusy,
            onPressed: _check,
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _cooldown > 0 || auth.isBusy ? null : _resend,
            child: Text(
              _cooldown > 0 ? 'Resend email in ${_cooldown}s' : 'Resend email',
            ),
          ),
          TextButton(
            onPressed: auth.isBusy ? null : auth.signOut,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
            ),
            child: const Text('Use a different account'),
          ),
        ],
      ),
    );
  }
}
