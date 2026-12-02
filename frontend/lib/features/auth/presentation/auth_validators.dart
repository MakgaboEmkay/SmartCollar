import 'dart:convert';

class AuthValidators {
  static String? email(String? value) {
    final input = value?.trim() ?? '';
    if (input.isEmpty) {
      return 'Enter your email address.';
    }
    if (input.length > 254 ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(input)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? password(String? value) {
    final input = value ?? '';
    if (input.trim().isEmpty) {
      return 'Enter your password.';
    }
    if (input.length < 12) {
      return 'Use at least 12 characters.';
    }
    return _passwordLengthError(input);
  }

  static String? loginPassword(String? value) {
    final input = value ?? '';
    if (input.trim().isEmpty) {
      return 'Enter your password.';
    }
    return _passwordLengthError(input);
  }

  static String? otp(String? value) {
    final input = value ?? '';
    if (!RegExp(r'^\d{6}$').hasMatch(input)) {
      return 'Enter the six-digit code.';
    }
    return null;
  }

  static String? _passwordLengthError(String input) {
    if (input.length > 72) {
      return 'Password must be no more than 72 characters.';
    }
    if (utf8.encode(input).length > 72) {
      return 'Password must be no more than 72 UTF-8 bytes.';
    }
    return null;
  }

  static String? fullName(String? value) {
    final input = value?.trim() ?? '';
    if (input.isEmpty) {
      return 'Enter your full name.';
    }
    if (input.length > 150) {
      return 'Full name must be 150 characters or fewer.';
    }
    return null;
  }

  static String? phoneNumber(String? value) {
    if ((value ?? '').length > 32) {
      return 'Phone number must be 32 characters or fewer.';
    }
    return null;
  }
}
