import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import 'auth_models.dart';

abstract interface class AuthGateway {
  Future<RegistrationResponse> register(RegistrationRequest request);

  Future<LoginResponse> login(LoginRequest request);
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
  Future<LoginResponse> login(LoginRequest request) async {
    final json = await _post(
      '/api/auth/login',
      request.toJson(),
      expectedStatusCode: 200,
    );
    try {
      return LoginResponse.fromJson(json);
    } on FormatException {
      throw const AuthApiException(
        'The server returned an unexpected response. Please try again.',
      );
    }
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, Object?> payload, {
    required int expectedStatusCode,
  }) async {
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

    if (response.statusCode != expectedStatusCode) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        throw AuthApiException(
          'The server returned an unexpected response. Please try again.',
          statusCode: response.statusCode,
        );
      }
      throw AuthApiException(
        _friendlyMessage(response.statusCode, _decodeResponse(response.body)),
        statusCode: response.statusCode,
      );
    }
    return _decodeResponse(response.body);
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

  String _friendlyMessage(int statusCode, Map<String, dynamic> body) {
    final problem = ApiProblem.fromJson(body);
    if (statusCode == 401) {
      return 'Email or password is incorrect.';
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
    if (statusCode >= 500) {
      return 'SmartCollar is temporarily unavailable. Please try again later.';
    }
    return 'We could not complete that request. Please try again.';
  }
}
