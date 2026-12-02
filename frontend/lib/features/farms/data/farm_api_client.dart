import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../../../core/network/access_token_provider.dart';
import 'farm_models.dart';

class FarmApiException implements Exception {
  const FarmApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class FarmApiClient {
  FarmApiClient({
    required this._accessTokenProvider,
    http.Client? client,
    String? baseUrl,
    this.timeout = const Duration(seconds: 15),
    this.onUnauthorized,
  }) : _client = client ?? http.Client(),
       _baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceFirst(
         RegExp(r'/$'),
         '',
       );

  final InMemoryAccessTokenProvider _accessTokenProvider;
  final http.Client _client;
  final String _baseUrl;
  final Duration timeout;
  final void Function()? onUnauthorized;

  void close() => _client.close();

  Future<FarmPageResponse> listFarms({int page = 0, int size = 20}) async {
    if (page < 0 || size < 1 || size > 100) {
      throw const FarmApiException(
        'Choose a valid farm page and page size.',
        statusCode: 400,
      );
    }
    final json = await _request(
      'GET',
      Uri.parse('$_baseUrl/api/farms')
          .replace(queryParameters: {'page': '$page', 'size': '$size'}),
      expectedStatusCode: 200,
    );
    try {
      return FarmPageResponse.fromJson(json);
    } on FormatException {
      throw _unexpectedResponse();
    }
  }

  Future<FarmResponse> getFarm(int farmId) async {
    if (farmId <= 0) {
      throw const FarmApiException('The farm could not be found.');
    }
    final json = await _request(
      'GET',
      Uri.parse('$_baseUrl/api/farms/${Uri.encodeComponent('$farmId')}'),
      expectedStatusCode: 200,
    );
    return _parseFarm(json);
  }

  Future<FarmMemberResponse> getMember({
    required int farmId,
    required int memberUserId,
  }) async {
    if (farmId <= 0 || memberUserId <= 0) {
      throw const FarmApiException('The farm member could not be found.');
    }
    final json = await _request(
      'GET',
      Uri.parse(
        '$_baseUrl/api/farms/${Uri.encodeComponent('$farmId')}/members/'
        '${Uri.encodeComponent('$memberUserId')}',
      ),
      expectedStatusCode: 200,
    );
    try {
      final member = FarmMemberResponse.fromJson(json);
      if (member.farmId != farmId || member.userId != memberUserId) {
        throw _unexpectedResponse();
      }
      return member;
    } on FormatException {
      throw _unexpectedResponse();
    }
  }

  Future<FarmResponse> createFarm(FarmRequest request) async {
    final json = await _request(
      'POST',
      Uri.parse('$_baseUrl/api/farms'),
      body: request.toJson(),
      expectedStatusCode: 201,
    );
    return _parseFarm(json);
  }

  FarmResponse _parseFarm(Map<String, dynamic> json) {
    try {
      return FarmResponse.fromJson(json);
    } on FormatException {
      throw _unexpectedResponse();
    }
  }

  Future<Map<String, dynamic>> _request(
    String method,
    Uri uri, {
    Map<String, Object?>? body,
    required int expectedStatusCode,
  }) async {
    final accessToken = _accessTokenProvider();
    if (accessToken == null || accessToken.trim().isEmpty) {
      onUnauthorized?.call();
      throw const FarmApiException(
        'Your session has ended. Please sign in again.',
        statusCode: 401,
      );
    }

    final headers = <String, String>{
      'Accept': 'application/json, application/problem+json',
      'Authorization': 'Bearer $accessToken',
    };
    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }

    late final http.Response response;
    try {
      final requestBody = body == null ? null : jsonEncode(body);
      switch (method) {
        case 'GET':
          response = await _client.get(uri, headers: headers).timeout(timeout);
        case 'POST':
          response = await _client
              .post(uri, headers: headers, body: requestBody)
              .timeout(timeout);
        default:
          throw StateError('Unsupported farm API method');
      }
    } on http.ClientException {
      throw const FarmApiException(
        'Unable to reach SmartCollar. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const FarmApiException('The request timed out. Please try again.');
    }

    if (response.statusCode != expectedStatusCode) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        throw FarmApiException(
          'The server returned an unexpected response. Please try again.',
          statusCode: response.statusCode,
        );
      }
      if (response.statusCode == 401) {
        onUnauthorized?.call();
      }
      throw FarmApiException(
        _friendlyMessage(response.statusCode),
        statusCode: response.statusCode,
      );
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } on FormatException {
      throw _unexpectedResponse();
    }
    throw _unexpectedResponse();
  }

  FarmApiException _unexpectedResponse() => const FarmApiException(
    'The server returned an unexpected response. Please try again.',
  );

  String _friendlyMessage(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Please check the farm information and try again.';
      case 401:
        return 'Your session has ended. Please sign in again.';
      case 403:
        return 'You do not have permission to access this farm.';
      case 404:
        return 'This farm could not be found.';
      case 409:
        return 'This request conflicts with existing farm information.';
      default:
        if (statusCode >= 500) {
          return 'SmartCollar is temporarily unavailable. Please try again later.';
        }
        return 'We could not complete that request. Please try again.';
    }
  }
}
