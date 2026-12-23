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
import 'forgot_password_screen.dart';
import 'sign_up_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    try {
      await context.read<AuthController>().signIn(_email.text, _password.text);
      // The auth gate under this route now shows the chat; reveal it.
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } on AppFailure catch (failure) {
      if (mounted) showAppSnackBar(context, failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return Scaffold(
      appBar: AppBar(),
      body: AutofillGroup(
        child: Form(
          key: _formKey,
          child: FormPage(
            children: [
              const Wordmark(),
              const SizedBox(height: 32),
              const Text(
                'Hi, sign in to your\naccount',
                style: TextStyle(fontSize: 24, height: 1.3),
              ),
              const SizedBox(height: 28),
              AppTextField(
                label: 'Email',
                controller: _email,
                hint: 'you@example.com',
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: Validators.email,
              ),
              const SizedBox(height: 20),
              AppTextField(
                label: 'Password',
                controller: _password,
                isPassword: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                validator: Validators.requiredPassword,
                onSubmitted: (_) => _submit(),
              ),
              if (auth.supportsPasswordReset)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ForgotPasswordScreen(initialEmail: _email.text),
                      ),
                    ),
                    child: const Text('Forgot password?'),
                  ),
                )
              else
                const SizedBox(height: 16),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Sign in',
                isLoading: auth.isBusy,
                onPressed: _submit,
              ),
              const SizedBox(height: 16),
              // Wrap, not Row: large accessibility text sizes push the
              // link onto its own line instead of overflowing.
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    "Don't have an account?",
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  TextButton(
                    // Replace rather than push, so back doesn't bounce
                    // between the two forms.
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => const SignUpScreen(),
                      ),
                    ),
                    child: const Text('Sign up'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
