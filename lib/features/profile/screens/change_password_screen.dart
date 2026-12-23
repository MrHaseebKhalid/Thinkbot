import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/primary_button.dart';
import '../../auth/auth_controller.dart';

/// Changes the password of the signed-in account.
///
/// Asks for the current password first, so someone holding an unlocked
/// phone can't lock the owner out.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    try {
      await context.read<AuthController>().changePassword(
        currentPassword: _current.text,
        newPassword: _next.text,
      );
      if (!mounted) return;
      showAppSnackBar(context, 'Password changed');
      Navigator.of(context).pop();
    } on AppFailure catch (failure) {
      if (mounted) showAppSnackBar(context, failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<AuthController>().isBusy;
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: Form(
        key: _formKey,
        child: FormPage(
          children: [
            const SizedBox(height: 8),
            AppTextField(
              label: 'Current password',
              controller: _current,
              isPassword: true,
              autofillHints: const [AutofillHints.password],
              validator: Validators.requiredPassword,
            ),
            const SizedBox(height: 20),
            AppTextField(
              label: 'New password',
              controller: _next,
              isPassword: true,
              hint: 'At least ${Validators.minPasswordLength} characters',
              autofillHints: const [AutofillHints.newPassword],
              validator: (value) {
                final error = Validators.password(value);
                if (error != null) return error;
                if (value == _current.text) {
                  return 'Choose a password you have not used here';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            AppTextField(
              label: 'Confirm new password',
              controller: _confirm,
              isPassword: true,
              textInputAction: TextInputAction.done,
              validator: Validators.matches(() => _next.text),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 32),
            PrimaryButton(
              label: 'Update password',
              isLoading: busy,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
