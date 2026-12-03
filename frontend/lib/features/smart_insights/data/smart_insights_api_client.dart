import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../../../core/network/access_token_provider.dart';
import 'smart_insights_models.dart';

class SmartInsightsApiException implements Exception {
  const SmartInsightsApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class SmartInsightsApiClient {
  SmartInsightsApiClient({
    required this.accessTokenProvider,
    http.Client? client,
    String? baseUrl,
    this.timeout = const Duration(seconds: 20),
    this.onUnauthorized,
  }) : _client = client ?? http.Client(),
       _baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceFirst(
         RegExp(r'/$'),
         '',
       );

  final InMemoryAccessTokenProvider accessTokenProvider;
  final http.Client _client;
  final String _baseUrl;
  final Duration timeout;
  final void Function()? onUnauthorized;

  void close() => _client.close();

  Future<SmartInsightsResponse> getOverview({
    required int farmId,
    required DateTime from,
    required DateTime to,
    required String dataOrigin,
  }) async {
    _validateRequest(farmId, from, to, dataOrigin);
    final response = await _request(
      _uri(farmId: farmId, from: from, to: to, dataOrigin: dataOrigin),
    );
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid SmartInsights response');
      }
      final result = SmartInsightsResponse.fromJson(decoded);
      if (result.farmId != farmId ||
          _dateOnly(result.from) != _dateOnly(from) ||
          _dateOnly(result.to) != _dateOnly(to)) {
        throw const FormatException('SmartInsights response context mismatch');
      }
      return result;
    } on FormatException {
      throw _unexpectedResponse();
    }
  }

  Future<String> exportCsv({
    required int farmId,
    required DateTime from,
    required DateTime to,
    required String dataOrigin,
  }) async {
    _validateRequest(farmId, from, to, dataOrigin);
    final response = await _request(
      _uri(
        farmId: farmId,
        from: from,
        to: to,
        dataOrigin: dataOrigin,
        csv: true,
      ),
      accept: 'text/csv',
    );
    if (!(response.headers['content-type'] ?? '').startsWith('text/csv')) {
      throw _unexpectedResponse();
    }
    try {
      return utf8.decode(response.bodyBytes);
    } on FormatException {
      throw _unexpectedResponse();
    }
  }

  Uri _uri({
    required int farmId,
    required DateTime from,
    required DateTime to,
    required String dataOrigin,
    bool csv = false,
  }) {
    return Uri.parse(
      '$_baseUrl/api/farms/${Uri.encodeComponent('$farmId')}/smart-insights'
      '${csv ? '/report.csv' : ''}',
    ).replace(
      queryParameters: {
        'from': _dateOnly(from),
        'to': _dateOnly(to),
        'dataOrigin': dataOrigin,
      },
    );
  }

  Future<http.Response> _request(
    Uri uri, {
    String accept = 'application/json',
  }) async {
    final accessToken = accessTokenProvider();
    if (accessToken == null || accessToken.trim().isEmpty) {
      onUnauthorized?.call();
      throw const SmartInsightsApiException(
        'Your session has ended. Please sign in again.',
        statusCode: 401,
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .get(
            uri,
            headers: {'Accept': accept, 'Authorization': 'Bearer $accessToken'},
          )
          .timeout(timeout);
    } on http.ClientException {
      throw const SmartInsightsApiException(
        'Unable to reach SmartCollar. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const SmartInsightsApiException(
        'The request timed out. Please try again.',
      );
    }

    if (response.statusCode != 200) {
      if (response.statusCode == 401) {
        onUnauthorized?.call();
      }
      throw SmartInsightsApiException(
        _friendlyMessage(response.statusCode),
        statusCode: response.statusCode,
      );
    }
    return response;
  }

  void _validateRequest(
    int farmId,
    DateTime from,
    DateTime to,
    String dataOrigin,
  ) {
    if (farmId <= 0 ||
        _dateOnly(from).compareTo(_dateOnly(to)) > 0 ||
        !const {'ALL', 'PHYSICAL', 'SIMULATED'}.contains(dataOrigin)) {
      throw const SmartInsightsApiException(
        'Choose a valid farm, reporting period, and data origin.',
        statusCode: 400,
      );
    }
  }

  String _dateOnly(DateTime value) {
    final date = value;
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  SmartInsightsApiException _unexpectedResponse() =>
      const SmartInsightsApiException(
        'The server returned an unexpected response. Please try again.',
      );

  String _friendlyMessage(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Please choose a valid reporting period and data origin.';
      case 401:
        return 'Your session has ended. Please sign in again.';
      case 403:
        return 'You do not have permission to access this farm’s insights.';
      case 404:
        return 'This farm could not be found.';
      default:
        if (statusCode >= 500) {
          return 'SmartCollar is temporarily unavailable. Please try again later.';
        }
        return 'We could not load this report. Please try again.';
    }
  }
}
