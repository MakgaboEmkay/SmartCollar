import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../../../core/network/access_token_provider.dart';

class FcmDeviceApiException implements Exception {
  const FcmDeviceApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class FcmDeviceApiClient {
  FcmDeviceApiClient({
    required this.accessTokenProvider,
    http.Client? client,
    String? baseUrl,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client(),
       _baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceFirst(
         RegExp(r'/$'),
         '',
       );

  final InMemoryAccessTokenProvider accessTokenProvider;
  final http.Client _client;
  final String _baseUrl;
  final Duration timeout;

  void close() => _client.close();

  Future<int> register({
    required String installationId,
    required String platform,
    required String fid,
  }) async {
    final response = await _send(
      'POST',
      Uri.parse('$_baseUrl/api/users/me/notification-devices'),
      body: {
        'installationId': installationId,
        'platform': platform,
        'fid': fid,
      },
    );
    if (response.statusCode != 201) {
      throw _error(response.statusCode);
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> &&
          decoded['deviceId'] is num &&
          (decoded['deviceId'] as num) > 0) {
        return (decoded['deviceId'] as num).toInt();
      }
    } on FormatException {
      throw const FcmDeviceApiException(
        'The server returned an unexpected push registration response.',
      );
    }
    throw const FcmDeviceApiException(
      'The server returned an unexpected push registration response.',
    );
  }

  Future<void> deactivate(int deviceId) async {
    _validateId(deviceId);
    final response = await _send(
      'DELETE',
      Uri.parse('$_baseUrl/api/users/me/notification-devices/$deviceId'),
    );
    if (response.statusCode != 204) {
      throw _error(response.statusCode);
    }
  }

  Future<void> recordReceipt({
    required int deviceId,
    required int notificationId,
    required String event,
  }) async {
    _validateId(deviceId);
    _validateId(notificationId);
    if (event != 'RECEIVED' && event != 'OPENED') {
      throw ArgumentError.value(event, 'event');
    }
    final response = await _send(
      'POST',
      Uri.parse(
        '$_baseUrl/api/users/me/notification-devices/$deviceId/receipts',
      ),
      body: {'notificationId': notificationId, 'event': event},
    );
    if (response.statusCode != 204) {
      throw _error(response.statusCode);
    }
  }

  Future<http.Response> _send(
    String method,
    Uri uri, {
    Map<String, Object?>? body,
  }) async {
    final accessToken = accessTokenProvider();
    if (accessToken == null || accessToken.trim().isEmpty) {
      throw const FcmDeviceApiException(
        'Sign in to manage push notifications.',
      );
    }
    final headers = <String, String>{
      'Accept': 'application/json, application/problem+json',
      'Authorization': 'Bearer $accessToken',
      if (body != null) 'Content-Type': 'application/json',
    };
    try {
      if (method == 'DELETE') {
        return await _client.delete(uri, headers: headers).timeout(timeout);
      }
      return await _client
          .post(
            uri,
            headers: headers,
            body: body == null ? null : jsonEncode(body),
          )
          .timeout(timeout);
    } on http.ClientException {
      throw const FcmDeviceApiException(
        'Unable to reach SmartCollar. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const FcmDeviceApiException(
        'The request timed out. Please try again.',
      );
    }
  }

  FcmDeviceApiException _error(int statusCode) {
    final message = switch (statusCode) {
      401 =>
        'Your session has ended. Sign in again to manage push notifications.',
      403 => 'You are not authorized to manage this notification device.',
      404 => 'The notification device or alert was not found.',
      409 => 'This push registration conflicts with an existing device.',
      >= 500 =>
        'SmartCollar is temporarily unavailable. Please try again later.',
      _ => 'We could not complete that push notification request.',
    };
    return FcmDeviceApiException(message, statusCode: statusCode);
  }

  void _validateId(int id) {
    if (id <= 0) {
      throw ArgumentError.value(id, 'id');
    }
  }
}
