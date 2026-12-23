import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/primary_button.dart';
import '../auth_controller.dart';

/// Sends a password reset link. Replaces the old fake OTP flow: Firebase
/// emails a secure link, and the new password is set on its hosted page.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    try {
      await context.read<AuthController>().sendPasswordReset(_email.text);
      if (mounted) setState(() => _sent = true);
    } on AppFailure catch (failure) {
      if (mounted) showAppSnackBar(context, failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<AuthController>().isBusy;
    return Scaffold(
      appBar: AppBar(title: const Text('Reset password')),
      body: Form(
        key: _formKey,
        child: FormPage(children: _sent ? _sentView(context) : _formView(busy)),
      ),
    );
  }

  List<Widget> _formView(bool busy) => [
    const SizedBox(height: 16),
    const Text(
      'Enter the email you signed up with and we will send you a link to '
      'choose a new password.',
      style: TextStyle(fontSize: 16, height: 1.4),
    ),
    const SizedBox(height: 28),
    AppTextField(
      label: 'Email',
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.email],
      validator: Validators.email,
      onSubmitted: (_) => _submit(),
    ),
    const SizedBox(height: 32),
    PrimaryButton(
      label: 'Send reset link',
      isLoading: busy,
      onPressed: _submit,
    ),
  ];

  List<Widget> _sentView(BuildContext context) => [
    const SizedBox(height: 48),
    const Icon(
      Icons.mark_email_read_outlined,
      size: 72,
      color: AppColors.ember,
    ),
    const SizedBox(height: 24),
    const Text(
      'Check your inbox',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 12),
    Text(
      // Worded so it doesn't confirm whether the address has an account.
      'If an account exists for ${_email.text.trim()}, a reset link is on '
      'its way. It can take a minute, and may land in spam.',
      textAlign: TextAlign.center,
      style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
    ),
    const SizedBox(height: 40),
    PrimaryButton(
      label: 'Back to sign in',
      onPressed: () => Navigator.of(context).pop(),
    ),
  ];
}
