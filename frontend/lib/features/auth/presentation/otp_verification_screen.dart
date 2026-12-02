import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../application/auth_session.dart';
import '../data/auth_api_client.dart';
import '../data/auth_models.dart';
import 'auth_page_shell.dart';
import 'auth_validators.dart';
import 'password_reset_screen.dart';

class OtpVerificationScreen extends StatelessWidget {
  const OtpVerificationScreen({
    required this.session,
    required this.challenge,
    super.key,
  });

  final AuthSession session;
  final OtpChallengeResponse challenge;

  @override
  Widget build(BuildContext context) {
    return _OtpChallengeForm(
      title: 'Verify your email',
      description: 'Enter the six-digit sign-in code sent to your email.',
      challenge: challenge,
      onVerify: (code) async {
        await session.verifyLoginOtp(challenge.challengeId, code);
      },
      onResend: () => session.resendOtp(challenge.challengeId),
      onVerified: (context) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      },
    );
  }
}

class PasswordResetOtpScreen extends StatelessWidget {
  const PasswordResetOtpScreen({
    required this.session,
    required this.challenge,
    super.key,
  });

  final AuthSession session;
  final OtpChallengeResponse challenge;

  @override
  Widget build(BuildContext context) {
    PasswordResetVerificationResponse? authorization;
    return _OtpChallengeForm(
      title: 'Verify password recovery',
      description: 'Enter the six-digit recovery code sent to your email.',
      challenge: challenge,
      onVerify: (code) async {
        authorization = await session.verifyPasswordResetOtp(
          challenge.challengeId,
          code,
        );
      },
      onResend: () => session.resendOtp(challenge.challengeId),
      onVerified: (context) {
        final verified = authorization!;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) =>
                PasswordResetScreen(session: session, authorization: verified),
          ),
        );
      },
    );
  }
}

typedef _VerifyOtp = Future<void> Function(String code);
typedef _ResendOtp = Future<OtpChallengeResponse> Function();
typedef _OtpVerified = void Function(BuildContext context);

class _OtpChallengeForm extends StatefulWidget {
  const _OtpChallengeForm({
    required this.title,
    required this.description,
    required this.challenge,
    required this.onVerify,
    required this.onResend,
    required this.onVerified,
  });

  final String title;
  final String description;
  final OtpChallengeResponse challenge;
  final _VerifyOtp onVerify;
  final _ResendOtp onResend;
  final _OtpVerified onVerified;

  @override
  State<_OtpChallengeForm> createState() => _OtpChallengeFormState();
}

class _OtpChallengeFormState extends State<_OtpChallengeForm> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  late DateTime _expiresAt;
  late DateTime _resendAt;
  Timer? _timer;
  bool _isVerifying = false;
  bool _isResending = false;
  String? _errorMessage;
  String? _noticeMessage;

  @override
  void initState() {
    super.initState();
    _updateDeadlines(widget.challenge);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_isVerifying || !_formKey.currentState!.validate()) {
      return;
    }
    if (_secondsUntil(_expiresAt) == 0) {
      setState(() => _errorMessage = 'This code has expired. Start again.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isVerifying = true;
      _errorMessage = null;
      _noticeMessage = null;
    });
    try {
      await widget.onVerify(_codeController.text);
      if (mounted) {
        widget.onVerified(context);
      }
    } on AuthApiException catch (exception) {
      if (mounted) {
        setState(() => _errorMessage = exception.message);
      }
    } finally {
      if (mounted) {
        setState(() => _isVerifying = false);
      }
    }
  }

  Future<void> _resend() async {
    if (_isResending || _secondsUntil(_resendAt) > 0) {
      return;
    }
    setState(() {
      _isResending = true;
      _errorMessage = null;
      _noticeMessage = null;
    });
    try {
      final challenge = await widget.onResend();
      if (mounted) {
        setState(() {
          _updateDeadlines(challenge);
          _codeController.clear();
          _noticeMessage =
              'If this request is valid, a new code has been sent.';
        });
      }
    } on AuthApiException catch (exception) {
      if (mounted) {
        setState(() => _errorMessage = exception.message);
      }
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  void _updateDeadlines(OtpChallengeResponse challenge) {
    final now = DateTime.now();
    _expiresAt = now.add(Duration(seconds: challenge.expiresInSeconds));
    _resendAt = now.add(Duration(seconds: challenge.resendAfterSeconds));
  }

  int _secondsUntil(DateTime deadline) {
    final milliseconds = deadline.difference(DateTime.now()).inMilliseconds;
    return milliseconds <= 0 ? 0 : (milliseconds + 999) ~/ 1000;
  }

  String _formatCountdown(int seconds) {
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final remainingSeconds = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$remainingSeconds';
  }

  @override
  Widget build(BuildContext context) {
    final resendSeconds = _secondsUntil(_resendAt);
    final expiresSeconds = _secondsUntil(_expiresAt);
    return AuthPageShell(
      title: widget.title,
      description: widget.description,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const Key('otp.code'),
              controller: _codeController,
              decoration: const InputDecoration(
                labelText: 'Six-digit code',
                prefixIcon: Icon(Icons.pin_outlined),
                counterText: '',
              ),
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              maxLength: 6,
              validator: AuthValidators.otp,
              onFieldSubmitted: (_) => _verify(),
            ),
            const SizedBox(height: 8),
            Text(
              expiresSeconds == 0
                  ? 'This code has expired. Start again.'
                  : 'Code expires in ${_formatCountdown(expiresSeconds)}.',
              textAlign: TextAlign.center,
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              AuthErrorMessage(message: _errorMessage!),
            ],
            if (_noticeMessage != null) ...[
              const SizedBox(height: 16),
              Text(
                _noticeMessage!,
                key: const Key('otp.notice'),
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('otp.verify'),
              onPressed: _isVerifying || expiresSeconds == 0 ? null : _verify,
              child: _isVerifying
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Verify code'),
            ),
            TextButton(
              key: const Key('otp.resend'),
              onPressed: _isResending || resendSeconds > 0 ? null : _resend,
              child: _isResending
                  ? const Text('Sending...')
                  : Text(
                      resendSeconds > 0
                          ? 'Resend code in ${_formatCountdown(resendSeconds)}'
                          : 'Resend code',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
