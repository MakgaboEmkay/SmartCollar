import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../../../core/network/access_token_provider.dart';
import '../../monitoring/data/monitoring_models.dart';
import 'herd_guardian_models.dart';

class HerdGuardianApiException implements Exception {
  const HerdGuardianApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class HerdGuardianApiClient {
  HerdGuardianApiClient({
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

  Future<AnimalBaselineResponse> getAnimalBaseline({
    required int farmId,
    required int animalId,
  }) async {
    _validateId(farmId, 'farm');
    _validateId(animalId, 'animal');
    final json = await _getJson(
      '$_baseUrl/api/farms/${_segment(farmId)}/animals/'
      '${_segment(animalId)}/herd-guardian/baseline',
    );
    return _parse(() => AnimalBaselineResponse.fromJson(json));
  }

  Future<HerdGuardianPageResponse<HerdGuardianDetectionResponse>>
  listDetections({
    required int farmId,
    int? animalId,
    int page = 0,
    int size = 20,
  }) async {
    _validateId(farmId, 'farm');
    if (animalId != null) {
      _validateId(animalId, 'animal');
    }
    _validatePagination(page, size);
    final uri =
        Uri.parse(
          '$_baseUrl/api/farms/${_segment(farmId)}/herd-guardian/detections',
        ).replace(
          queryParameters: {
            if (animalId != null) 'animalId': '$animalId',
            'page': '$page',
            'size': '$size',
          },
        );
    final json = await _getJson(uri.toString());
    return _parse(
      () => MonitoringPageResponse<HerdGuardianDetectionResponse>.fromJson(
        json,
        itemFromJson: HerdGuardianDetectionResponse.fromJson,
      ),
    );
  }

  Future<HerdGuardianPageResponse<HerdGuardianAlertResponse>> listActiveAlerts({
    required int farmId,
    int page = 0,
    int size = 20,
  }) async {
    _validateId(farmId, 'farm');
    _validatePagination(page, size);
    final uri = Uri.parse(
      '$_baseUrl/api/farms/${_segment(farmId)}/herd-guardian/alerts',
    ).replace(queryParameters: {'page': '$page', 'size': '$size'});
    final json = await _getJson(uri.toString());
    return _parse(
      () => MonitoringPageResponse<HerdGuardianAlertResponse>.fromJson(
        json,
        itemFromJson: HerdGuardianAlertResponse.fromJson,
      ),
    );
  }

  Future<HerdGuardianPageResponse<HerdGuardianAlertResponse>> listIncidents({
    required int farmId,
    int page = 0,
    int size = 20,
  }) async {
    _validateId(farmId, 'farm');
    _validatePagination(page, size);
    final uri = Uri.parse(
      '$_baseUrl/api/farms/${_segment(farmId)}/herd-guardian/incidents',
    ).replace(queryParameters: {'page': '$page', 'size': '$size'});
    final json = await _getJson(uri.toString());
    return _parse(
      () => MonitoringPageResponse<HerdGuardianAlertResponse>.fromJson(
        json,
        itemFromJson: HerdGuardianAlertResponse.fromJson,
      ),
    );
  }

  Future<HerdGuardianPageResponse<SmartResponseNotificationResponse>>
  listSmartResponseNotifications({
    required int farmId,
    int page = 0,
    int size = 20,
  }) async {
    _validateId(farmId, 'farm');
    _validatePagination(page, size);
    final uri = Uri.parse(
      '$_baseUrl/api/farms/${_segment(farmId)}/smart-response/notifications',
    ).replace(queryParameters: {'page': '$page', 'size': '$size'});
    final json = await _getJson(uri.toString());
    return _parse(
      () => MonitoringPageResponse<SmartResponseNotificationResponse>.fromJson(
        json,
        itemFromJson: SmartResponseNotificationResponse.fromJson,
      ),
    );
  }

  Future<HerdGuardianPageResponse<SmartResponseNotificationResponse>>
  listAlertNotificationHistory({
    required int farmId,
    required int alertId,
    int page = 0,
    int size = 20,
  }) async {
    _validateId(farmId, 'farm');
    _validateId(alertId, 'alert');
    _validatePagination(page, size);
    final uri = Uri.parse(
      '$_baseUrl/api/farms/${_segment(farmId)}/smart-response/'
      'alerts/${_segment(alertId)}/notifications',
    ).replace(queryParameters: {'page': '$page', 'size': '$size'});
    final json = await _getJson(uri.toString());
    return _parse(
      () => MonitoringPageResponse<SmartResponseNotificationResponse>.fromJson(
        json,
        itemFromJson: SmartResponseNotificationResponse.fromJson,
      ),
    );
  }

  Future<SmartResponseNotificationResponse> markSmartResponseNotificationRead({
    required int farmId,
    required int notificationId,
  }) async {
    _validateId(farmId, 'farm');
    _validateId(notificationId, 'notification');
    final json = await _request(
      'POST',
      Uri.parse(
        '$_baseUrl/api/farms/${_segment(farmId)}/smart-response/'
        'notifications/${_segment(notificationId)}/read',
      ),
    );
    return _parse(() => SmartResponseNotificationResponse.fromJson(json));
  }

  Future<HerdGuardianAlertResponse> getAlert({
    required int farmId,
    required int alertId,
  }) async {
    _validateId(farmId, 'farm');
    _validateId(alertId, 'alert');
    final json = await _getJson(
      '$_baseUrl/api/farms/${_segment(farmId)}/herd-guardian/alerts/'
      '${_segment(alertId)}',
    );
    return _parse(() => HerdGuardianAlertResponse.fromJson(json));
  }

  Future<HerdGuardianPageResponse<HerdGuardianDetectionResponse>>
  getAlertEvidence({
    required int farmId,
    required int alertId,
    int page = 0,
    int size = 20,
  }) async {
    _validateId(farmId, 'farm');
    _validateId(alertId, 'alert');
    _validatePagination(page, size);
    final uri = Uri.parse(
      '$_baseUrl/api/farms/${_segment(farmId)}/herd-guardian/alerts/'
      '${_segment(alertId)}/evidence',
    ).replace(queryParameters: {'page': '$page', 'size': '$size'});
    final json = await _getJson(uri.toString());
    return _parse(
      () => MonitoringPageResponse<HerdGuardianDetectionResponse>.fromJson(
        json,
        itemFromJson: HerdGuardianDetectionResponse.fromJson,
      ),
    );
  }

  Future<HerdGuardianMlAssessmentResponse> getMlAssessment({
    required int farmId,
    required int readingId,
  }) async {
    _validateId(farmId, 'farm');
    _validateId(readingId, 'reading');
    final json = await _getJson(
      '$_baseUrl/api/farms/${_segment(farmId)}/herd-guardian/'
      'ml-assessments/${_segment(readingId)}',
    );
    return _parse(() => HerdGuardianMlAssessmentResponse.fromJson(json));
  }

  Future<HerdGuardianPageResponse<HerdGuardianMlAssessmentResponse>>
  listMlAssessments({
    required int farmId,
    int? animalId,
    String? status,
    DateTime? from,
    DateTime? to,
    int page = 0,
    int size = 20,
  }) async {
    _validateId(farmId, 'farm');
    if (animalId != null) {
      _validateId(animalId, 'animal');
    }
    _validatePagination(page, size);
    if (from != null && to != null && from.isAfter(to)) {
      throw const HerdGuardianApiException(
        'The start date must not be after the end date.',
        statusCode: 400,
      );
    }
    final normalizedStatus = status?.trim();
    final uri =
        Uri.parse(
          '$_baseUrl/api/farms/${_segment(farmId)}/herd-guardian/ml-assessments',
        ).replace(
          queryParameters: {
            if (animalId != null) 'animalId': '$animalId',
            if (normalizedStatus != null && normalizedStatus.isNotEmpty)
              'status': normalizedStatus,
            if (from != null) 'from': from.toUtc().toIso8601String(),
            if (to != null) 'to': to.toUtc().toIso8601String(),
            'page': '$page',
            'size': '$size',
          },
        );
    final json = await _getJson(uri.toString());
    return _parse(
      () => MonitoringPageResponse<HerdGuardianMlAssessmentResponse>.fromJson(
        json,
        itemFromJson: HerdGuardianMlAssessmentResponse.fromJson,
      ),
    );
  }

  Future<HerdGuardianAlertResponse> acknowledgeAlert({
    required int farmId,
    required int alertId,
    String? note,
  }) => _actOnAlert(
    farmId: farmId,
    alertId: alertId,
    action: 'acknowledge',
    note: note,
  );

  Future<HerdGuardianAlertResponse> resolveAlert({
    required int farmId,
    required int alertId,
    String? note,
  }) => _actOnAlert(
    farmId: farmId,
    alertId: alertId,
    action: 'resolve',
    note: note,
  );

  Future<HerdGuardianAlertResponse> _actOnAlert({
    required int farmId,
    required int alertId,
    required String action,
    String? note,
  }) async {
    _validateId(farmId, 'farm');
    _validateId(alertId, 'alert');
    final normalizedNote = note?.trim();
    final json = await _request(
      'POST',
      Uri.parse(
        '$_baseUrl/api/farms/${_segment(farmId)}/herd-guardian/alerts/'
        '${_segment(alertId)}/$action',
      ),
      body: normalizedNote == null || normalizedNote.isEmpty
          ? null
          : {'note': normalizedNote},
    );
    return _parse(() => HerdGuardianAlertResponse.fromJson(json));
  }

  Future<Map<String, dynamic>> _getJson(String uri) =>
      _request('GET', Uri.parse(uri));

  Future<Map<String, dynamic>> _request(
    String method,
    Uri uri, {
    Map<String, Object?>? body,
  }) async {
    final accessToken = accessTokenProvider();
    if (accessToken == null || accessToken.trim().isEmpty) {
      onUnauthorized?.call();
      throw const HerdGuardianApiException(
        'Your session has ended. Please sign in again.',
        statusCode: 401,
      );
    }

    final headers = <String, String>{
      'Accept': 'application/json, application/problem+json',
      'Authorization': 'Bearer $accessToken',
      if (body != null) 'Content-Type': 'application/json',
    };
    late final http.Response response;
    try {
      if (method == 'GET') {
        response = await _client.get(uri, headers: headers).timeout(timeout);
      } else {
        response = await _client
            .post(
              uri,
              headers: headers,
              body: body == null ? null : jsonEncode(body),
            )
            .timeout(timeout);
      }
    } on http.ClientException {
      throw const HerdGuardianApiException(
        'Unable to reach SmartCollar. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const HerdGuardianApiException(
        'The request timed out. Please try again.',
      );
    }

    if (response.statusCode != 200) {
      if (response.statusCode == 401) {
        onUnauthorized?.call();
      }
      throw HerdGuardianApiException(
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

  T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException {
      throw _unexpectedResponse();
    }
  }

  void _validateId(int id, String label) {
    if (id <= 0) {
      throw HerdGuardianApiException(
        'The $label could not be found.',
        statusCode: 400,
      );
    }
  }

  void _validatePagination(int page, int size) {
    if (page < 0 || size < 1 || size > 100) {
      throw const HerdGuardianApiException(
        'Choose a valid page and page size.',
        statusCode: 400,
      );
    }
  }

  String _segment(int value) => Uri.encodeComponent('$value');

  HerdGuardianApiException _unexpectedResponse() =>
      const HerdGuardianApiException(
        'The server returned an unexpected response. Please try again.',
      );

  String _friendlyMessage(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Please check the request and try again.';
      case 401:
        return 'Your session has ended. Please sign in again.';
      case 403:
        return 'You do not have permission to access this farm’s Herd Guardian data.';
      case 404:
        return 'The requested baseline, alert, or evidence could not be found.';
      case 409:
        return 'This alert has already changed. Refresh and try again.';
      default:
        if (statusCode >= 500) {
          return 'SmartCollar is temporarily unavailable. Please try again later.';
        }
        return 'We could not complete that request. Please try again.';
    }
  }
}
