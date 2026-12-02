import 'package:flutter/material.dart';

import '../application/auth_session.dart';
import '../data/auth_api_client.dart';
import '../data/auth_models.dart';
import 'auth_page_shell.dart';
import 'auth_validators.dart';
import 'login_screen.dart';

class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({
    required this.session,
    required this.authorization,
    super.key,
  });

  final AuthSession session;
  final PasswordResetVerificationResponse authorization;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _isPasswordVisible = false;
  String? _errorMessage;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isLoading || !_formKey.currentState!.validate()) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      await widget.session.resetPassword(
        challengeId: widget.authorization.challengeId,
        resetToken: widget.authorization.resetToken,
        newPassword: _passwordController.text,
      );
      if (mounted) {
        final navigator = Navigator.of(context);
        navigator.popUntil((route) => route.isFirst);
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => LoginScreen(
              session: widget.session,
              successMessage: 'Your password has been updated. Sign in with your new password.',
            ),
          ),
        );
      }
    } on AuthApiException catch (exception) {
      if (mounted) {
        setState(() => _errorMessage = exception.message);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPageShell(
      title: 'Create a new password',
      description: 'Choose a new password for your SmartCollar account.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const Key('reset.password'),
              controller: _passwordController,
              decoration: InputDecoration(
                labelText: 'New password',
                helperText: 'At least 12 characters',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _isPasswordVisible
                      ? 'Hide password'
                      : 'Show password',
                  onPressed: () =>
                      setState(() => _isPasswordVisible = !_isPasswordVisible),
                  icon: Icon(
                    _isPasswordVisible
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
              obscureText: !_isPasswordVisible,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              validator: AuthValidators.password,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('reset.confirmPassword'),
              controller: _confirmPasswordController,
              decoration: const InputDecoration(
                labelText: 'Confirm new password',
                prefixIcon: Icon(Icons.lock_reset_outlined),
              ),
              obscureText: !_isPasswordVisible,
              textInputAction: TextInputAction.done,
              validator: (value) {
                if (value != _passwordController.text) {
                  return 'Passwords do not match.';
                }
                return AuthValidators.password(value);
              },
              onFieldSubmitted: (_) => _submit(),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              AuthErrorMessage(message: _errorMessage!),
            ],
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('reset.submit'),
              onPressed: _isLoading ? null : _submit,
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Update password'),
            ),
          ],
        ),
      ),
    );
  }
}
