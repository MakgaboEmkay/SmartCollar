import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import 'auth_models.dart';

abstract interface class AuthGateway {
  Future<RegistrationResponse> register(RegistrationRequest request);

  Future<OtpChallengeResponse> login(LoginRequest request);

  Future<LoginResponse> verifyLoginOtp(String challengeId, String code);

  Future<OtpChallengeResponse> resendOtp(String challengeId);

  Future<OtpChallengeResponse> forgotPassword(String email);

  Future<PasswordResetVerificationResponse> verifyPasswordResetOtp(
    String challengeId,
    String code,
  );

  Future<void> resetPassword({
    required String challengeId,
    required String resetToken,
    required String newPassword,
  });
}

class AuthApiException implements Exception {
  const AuthApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class AuthApiClient implements AuthGateway {
  AuthApiClient({
    http.Client? client,
    String? baseUrl,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client(),
       _baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceFirst(
         RegExp(r'/$'),
         '',
       );

  final http.Client _client;
  final String _baseUrl;
  final Duration timeout;

  void close() => _client.close();

  @override
  Future<RegistrationResponse> register(RegistrationRequest request) async {
    final json = await _post(
      '/api/auth/register',
      request.toJson(),
      expectedStatusCode: 201,
    );
    try {
      return RegistrationResponse.fromJson(json);
    } on FormatException {
      throw const AuthApiException(
        'The server returned an unexpected response. Please try again.',
      );
    }
  }

  @override
  Future<OtpChallengeResponse> login(LoginRequest request) async {
    final json = await _post(
      '/api/auth/login',
      request.toJson(),
      expectedStatusCode: 200,
    );
    try {
      return OtpChallengeResponse.fromJson(json);
    } on FormatException {
      throw const AuthApiException(
        'The server returned an unexpected response. Please try again.',
      );
    }
  }

  @override
  Future<LoginResponse> verifyLoginOtp(String challengeId, String code) async {
    final json = await _post(
      '/api/auth/verify-otp',
      {'challengeId': challengeId, 'code': code},
      expectedStatusCode: 200,
      unauthorizedMessage: 'That verification code is invalid or expired.',
    );
    try {
      return LoginResponse.fromJson(json);
    } on FormatException {
      throw const AuthApiException(
        'The server returned an unexpected response. Please try again.',
      );
    }
  }

  @override
  Future<OtpChallengeResponse> resendOtp(String challengeId) async {
    final json = await _post(
      '/api/auth/resend-otp',
      {'challengeId': challengeId},
      expectedStatusCode: 200,
      unauthorizedMessage: 'This verification request is no longer available.',
    );
    try {
      return OtpChallengeResponse.fromJson(json);
    } on FormatException {
      throw const AuthApiException(
        'The server returned an unexpected response. Please try again.',
      );
    }
  }

  @override
  Future<OtpChallengeResponse> forgotPassword(String email) async {
    final json = await _post('/api/auth/forgot-password', {
      'email': email,
    }, expectedStatusCode: 202);
    try {
      return OtpChallengeResponse.fromJson(json);
    } on FormatException {
      throw const AuthApiException(
        'The server returned an unexpected response. Please try again.',
      );
    }
  }

  @override
  Future<PasswordResetVerificationResponse> verifyPasswordResetOtp(
    String challengeId,
    String code,
  ) async {
    final json = await _post(
      '/api/auth/verify-password-reset-otp',
      {'challengeId': challengeId, 'code': code},
      expectedStatusCode: 200,
      unauthorizedMessage: 'That verification code is invalid or expired.',
    );
    try {
      return PasswordResetVerificationResponse.fromJson(json);
    } on FormatException {
      throw const AuthApiException(
        'The server returned an unexpected response. Please try again.',
      );
    }
  }

  @override
  Future<void> resetPassword({
    required String challengeId,
    required String resetToken,
    required String newPassword,
  }) async {
    await _postEmpty(
      '/api/auth/reset-password',
      {
        'challengeId': challengeId,
        'resetToken': resetToken,
        'newPassword': newPassword,
      },
      unauthorizedMessage:
          'This password reset authorization is invalid or expired.',
    );
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, Object?> payload, {
    required int expectedStatusCode,
    String? unauthorizedMessage,
  }) async {
    final response = await _sendPost(path, payload);
    if (response.statusCode != expectedStatusCode) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        throw AuthApiException(
          'The server returned an unexpected response. Please try again.',
          statusCode: response.statusCode,
        );
      }
      throw AuthApiException(
        _friendlyMessage(
          response.statusCode,
          _decodeResponse(response.body),
          unauthorizedMessage: unauthorizedMessage,
        ),
        statusCode: response.statusCode,
      );
    }
    return _decodeResponse(response.body);
  }

  Future<void> _postEmpty(
    String path,
    Map<String, Object?> payload, {
    String? unauthorizedMessage,
  }) async {
    final response = await _sendPost(path, payload);
    if (response.statusCode == 204) {
      return;
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      throw AuthApiException(
        'The server returned an unexpected response. Please try again.',
        statusCode: response.statusCode,
      );
    }
    throw AuthApiException(
      _friendlyMessage(
        response.statusCode,
        _decodeResponse(response.body),
        unauthorizedMessage: unauthorizedMessage,
      ),
      statusCode: response.statusCode,
    );
  }

  Future<http.Response> _sendPost(
    String path,
    Map<String, Object?> payload,
  ) async {
    late final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$_baseUrl$path'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(timeout);
    } on http.ClientException {
      throw const AuthApiException(
        'Unable to reach SmartCollar. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const AuthApiException('The request timed out. Please try again.');
    }
    return response;
  }

  Map<String, dynamic> _decodeResponse(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } on FormatException {
      throw const AuthApiException(
        'The server returned an unexpected response. Please try again.',
      );
    }
    throw const AuthApiException(
      'The server returned an unexpected response. Please try again.',
    );
  }

  String _friendlyMessage(
    int statusCode,
    Map<String, dynamic> body, {
    String? unauthorizedMessage,
  }) {
    final problem = ApiProblem.fromJson(body);
    if (statusCode == 401) {
      return unauthorizedMessage ?? 'Email or password is incorrect.';
    }
    if (statusCode == 409) {
      return 'These details conflict with existing information. Please review them and try again.';
    }
    if (statusCode == 400) {
      if (problem.errors.isNotEmpty ||
          problem.detail == 'Request validation failed') {
        return 'Please check the information you entered and try again.';
      }
      return 'Some information is invalid. Please check the form and try again.';
    }
    if (statusCode == 429) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    if (statusCode >= 500) {
      if (problem.detail?.toLowerCase().contains('configure') ?? false) {
        return 'Email verification is not configured on this server. Please contact support.';
      }
      return 'SmartCollar is temporarily unavailable. Please try again later.';
    }
    return 'We could not complete that request. Please try again.';
  }
}
