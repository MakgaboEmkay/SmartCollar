import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../../../core/network/access_token_provider.dart';
import 'monitoring_models.dart';

class MonitoringApiException implements Exception {
  const MonitoringApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class MonitoringApiClient {
  MonitoringApiClient({
    required this.accessTokenProvider,
    http.Client? client,
    String? baseUrl,
    this.timeout = const Duration(seconds: 15),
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

  Future<MonitoringPageResponse<CollarResponse>> listCollars({
    required int farmId,
    int page = 0,
    int size = 20,
  }) async {
    _validateId(farmId, 'farm');
    _validatePagination(page, size);
    final json = await _getJson(
      _farmCollectionUri(farmId, 'collars', page: page, size: size),
    );
    if (json == null) {
      throw _unexpectedResponse();
    }
    return _parse(
      () => MonitoringPageResponse<CollarResponse>.fromJson(
        json,
        itemFromJson: CollarResponse.fromJson,
      ),
    );
  }

  Future<MonitoringPageResponse<AnimalResponse>> listAnimals({
    required int farmId,
    int page = 0,
    int size = 20,
  }) async {
    _validateId(farmId, 'farm');
    _validatePagination(page, size);
    final json = await _getJson(
      _farmCollectionUri(farmId, 'animals', page: page, size: size),
    );
    if (json == null) {
      throw _unexpectedResponse();
    }
    return _parse(
      () => MonitoringPageResponse<AnimalResponse>.fromJson(
        json,
        itemFromJson: AnimalResponse.fromJson,
      ),
    );
  }

  Future<TelemetryReadingResponse?> getLatestTelemetry({
    required int farmId,
    required int collarId,
  }) async {
    _validateId(farmId, 'farm');
    _validateId(collarId, 'collar');
    final uri = Uri.parse(
      '$_baseUrl/api/farms/${Uri.encodeComponent('$farmId')}/collars/'
      '${Uri.encodeComponent('$collarId')}/telemetry/latest',
    );
    final json = await _getJson(uri, notFoundIsEmpty: true);
    if (json == null) {
      return null;
    }
    return _parse(() => TelemetryReadingResponse.fromJson(json));
  }

  Future<SimulatorGatewayHealthResponse?> getSimulatorGatewayHealth({
    required int farmId,
    required int collarId,
  }) async {
    _validateId(farmId, 'farm');
    _validateId(collarId, 'collar');
    final uri = Uri.parse(
      '$_baseUrl/api/farms/${Uri.encodeComponent('$farmId')}/collars/'
      '${Uri.encodeComponent('$collarId')}/simulator/health',
    );
    final json = await _getJson(uri, notFoundIsEmpty: true);
    if (json == null) {
      return null;
    }
    return _parse(() => SimulatorGatewayHealthResponse.fromJson(json));
  }

  Future<SimulatorRetryCommandResponse> requestRejectedReadingRetry({
    required int farmId,
    required String gatewayId,
    required int collarId,
    required String eventUuid,
  }) async {
    _validateId(farmId, 'farm');
    _validateId(collarId, 'collar');
    if (!RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        ).hasMatch(gatewayId) ||
        !RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        ).hasMatch(eventUuid)) {
      throw const MonitoringApiException(
        'The gateway or event identifier is invalid.',
        statusCode: 400,
      );
    }

    final uri = Uri.parse(
      '$_baseUrl/api/farms/${Uri.encodeComponent('$farmId')}/simulated-gateways/'
      '${Uri.encodeComponent(gatewayId)}/collars/${Uri.encodeComponent('$collarId')}/'
      'rejected-events/${Uri.encodeComponent(eventUuid)}/retry',
    );
    final json = await _postJson(
      uri,
      forbiddenMessage: 'Your farm role does not allow this retry request.',
    );
    return _parse(() => SimulatorRetryCommandResponse.fromJson(json));
  }

  Future<TelemetryHistoryResponse> getTelemetryHistory({
    required int farmId,
    required int collarId,
    DateTime? from,
    DateTime? to,
    int page = 0,
    int size = 20,
  }) async {
    _validateId(farmId, 'farm');
    _validateId(collarId, 'collar');
    _validatePagination(page, size);
    if (from != null && to != null && from.isAfter(to)) {
      throw const MonitoringApiException(
        'The start time must not be after the end time.',
        statusCode: 400,
      );
    }

    final queryParameters = <String, String>{
      'page': '$page',
      'size': '$size',
      if (from != null) 'from': from.toUtc().toIso8601String(),
      if (to != null) 'to': to.toUtc().toIso8601String(),
    };
    final uri = Uri.parse(
      '$_baseUrl/api/farms/${Uri.encodeComponent('$farmId')}/collars/'
      '${Uri.encodeComponent('$collarId')}/telemetry',
    ).replace(queryParameters: queryParameters);
    final json = await _getJson(uri);
    if (json == null) {
      throw _unexpectedResponse();
    }
    return _parse(
      () => TelemetryHistoryResponse.fromJson(
        json,
        itemFromJson: TelemetryReadingResponse.fromJson,
      ),
    );
  }

  Uri _farmCollectionUri(
    int farmId,
    String collection, {
    required int page,
    required int size,
  }) {
    return Uri.parse(
      '$_baseUrl/api/farms/${Uri.encodeComponent('$farmId')}/$collection',
    ).replace(queryParameters: {'page': '$page', 'size': '$size'});
  }

  Future<Map<String, dynamic>?> _getJson(
    Uri uri, {
    bool notFoundIsEmpty = false,
  }) async {
    final accessToken = accessTokenProvider();
    if (accessToken == null || accessToken.trim().isEmpty) {
      onUnauthorized?.call();
      throw const MonitoringApiException(
        'Your session has ended. Please sign in again.',
        statusCode: 401,
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json, application/problem+json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(timeout);
    } on http.ClientException {
      throw const MonitoringApiException(
        'Unable to reach SmartCollar. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const MonitoringApiException(
        'The request timed out. Please try again.',
      );
    }

    if (notFoundIsEmpty && response.statusCode == 404) {
      return null;
    }
    if (response.statusCode != 200) {
      if (response.statusCode == 401) {
        onUnauthorized?.call();
      }
      throw MonitoringApiException(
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

  Future<Map<String, dynamic>> _postJson(
    Uri uri, {
    String? forbiddenMessage,
  }) async {
    final accessToken = accessTokenProvider();
    if (accessToken == null || accessToken.trim().isEmpty) {
      onUnauthorized?.call();
      throw const MonitoringApiException(
        'Your session has ended. Please sign in again.',
        statusCode: 401,
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Accept': 'application/json, application/problem+json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(timeout);
    } on http.ClientException {
      throw const MonitoringApiException(
        'Unable to reach SmartCollar. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const MonitoringApiException(
        'The request timed out. Please try again.',
      );
    }

    if (response.statusCode != 202 && response.statusCode != 200) {
      if (response.statusCode == 401) {
        onUnauthorized?.call();
      }
      throw MonitoringApiException(
        response.statusCode == 403 && forbiddenMessage != null
            ? forbiddenMessage
            : _friendlyMessage(response.statusCode),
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

  T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException {
      throw _unexpectedResponse();
    }
  }

  void _validateId(int id, String name) {
    if (id <= 0) {
      throw MonitoringApiException(
        'The $name could not be found.',
        statusCode: 400,
      );
    }
  }

  void _validatePagination(int page, int size) {
    if (page < 0 || size < 1 || size > 100) {
      throw const MonitoringApiException(
        'Choose a valid page and page size.',
        statusCode: 400,
      );
    }
  }

  MonitoringApiException _unexpectedResponse() => const MonitoringApiException(
    'The server returned an unexpected response. Please try again.',
  );

  String _friendlyMessage(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Please check the request and try again.';
      case 401:
        return 'Your session has ended. Please sign in again.';
      case 403:
        return 'You do not have permission to access this farm’s monitoring data.';
      case 404:
        return 'The requested farm, collar, or telemetry history could not be found.';
      default:
        if (statusCode >= 500) {
          return 'SmartCollar is temporarily unavailable. Please try again later.';
        }
        return 'We could not complete that request. Please try again.';
    }
  }
}
