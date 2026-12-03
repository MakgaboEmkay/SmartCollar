import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../../../core/network/access_token_provider.dart';
import 'smartcare_models.dart';

class SmartCareApiException implements Exception {
  const SmartCareApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class SmartCareApiClient {
  SmartCareApiClient({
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

  Future<SmartCareHealthProfile?> getProfile({
    required int farmId,
    required int animalId,
  }) async {
    final response = await _request(
      'GET',
      _animalUri(farmId, animalId, '/profile'),
      expectedStatusCode: 200,
      notFoundIsNull: true,
    );
    if (response == null) {
      return null;
    }
    if (response is! Map<String, dynamic>) {
      throw _unexpectedResponse();
    }
    return _parse(() => SmartCareHealthProfile.fromJson(response));
  }

  Future<SmartCareHealthProfile> updateProfile({
    required int farmId,
    required int animalId,
    required SmartCareHealthProfileRequest request,
  }) async {
    final response = await _requiredResponse(
      'PUT',
      _animalUri(farmId, animalId, '/profile'),
      body: request.toJson(),
      expectedStatusCode: 200,
    );
    return _parse(() => SmartCareHealthProfile.fromJson(response));
  }

  Future<SmartCarePage<SmartCareHealthRecord>> listHealthRecords({
    required int farmId,
    required int animalId,
    int page = 0,
    int size = 20,
  }) => _list(
    farmId,
    animalId,
    '/records',
    page,
    size,
    SmartCareHealthRecord.fromJson,
  );

  Future<SmartCareHealthRecord> getHealthRecord({
    required int farmId,
    required int animalId,
    required int recordId,
  }) async {
    final response = await _requiredResponse(
      'GET',
      _animalUri(farmId, animalId, '/records/$recordId'),
      expectedStatusCode: 200,
    );
    return _parse(() => SmartCareHealthRecord.fromJson(response));
  }

  Future<SmartCareHealthRecord> createHealthRecord({
    required int farmId,
    required int animalId,
    required SmartCareHealthRecordRequest request,
  }) async {
    final response = await _requiredResponse(
      'POST',
      _animalUri(farmId, animalId, '/records'),
      body: request.toJson(),
      expectedStatusCode: 201,
    );
    return _parse(() => SmartCareHealthRecord.fromJson(response));
  }

  Future<List<SmartCareHealthAlertLink>> listAlertLinks({
    required int farmId,
    required int animalId,
    required int recordId,
  }) async {
    final response = await _request(
      'GET',
      _animalUri(farmId, animalId, '/records/$recordId/herd-guardian-links'),
      expectedStatusCode: 200,
    );
    final rawLinks = response;
    if (rawLinks is! List) {
      throw _unexpectedResponse();
    }
    return _parse(() {
      return rawLinks
          .map((item) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException('Invalid linked evidence response');
            }
            return SmartCareHealthAlertLink.fromJson(item);
          })
          .toList(growable: false);
    });
  }

  Future<SmartCareHealthAlertLink> createAlertLink({
    required int farmId,
    required int animalId,
    required int recordId,
    required SmartCareHealthAlertLinkRequest request,
  }) async {
    final response = await _requiredResponse(
      'POST',
      _animalUri(farmId, animalId, '/records/$recordId/herd-guardian-links'),
      body: request.toJson(),
      expectedStatusCode: 201,
    );
    return _parse(() => SmartCareHealthAlertLink.fromJson(response));
  }

  Future<SmartCarePage<SmartCareVaccination>> listVaccinations({
    required int farmId,
    required int animalId,
    int page = 0,
    int size = 20,
  }) => _list(
    farmId,
    animalId,
    '/vaccinations',
    page,
    size,
    SmartCareVaccination.fromJson,
  );

  Future<SmartCareVaccination> createVaccination({
    required int farmId,
    required int animalId,
    required SmartCareVaccinationRequest request,
  }) async {
    final response = await _requiredResponse(
      'POST',
      _animalUri(farmId, animalId, '/vaccinations'),
      body: request.toJson(),
      expectedStatusCode: 201,
    );
    return _parse(() => SmartCareVaccination.fromJson(response));
  }

  Future<SmartCarePage<SmartCareTreatment>> listTreatments({
    required int farmId,
    required int animalId,
    int page = 0,
    int size = 20,
  }) => _list(
    farmId,
    animalId,
    '/treatments',
    page,
    size,
    SmartCareTreatment.fromJson,
  );

  Future<SmartCareTreatment> createTreatment({
    required int farmId,
    required int animalId,
    required SmartCareTreatmentRequest request,
  }) async {
    final response = await _requiredResponse(
      'POST',
      _animalUri(farmId, animalId, '/treatments'),
      body: request.toJson(),
      expectedStatusCode: 201,
    );
    return _parse(() => SmartCareTreatment.fromJson(response));
  }

  Future<SmartCareTreatment> updateTreatment({
    required int farmId,
    required int animalId,
    required int recordId,
    required SmartCareTreatmentRequest request,
  }) async {
    final response = await _requiredResponse(
      'PUT',
      _animalUri(farmId, animalId, '/treatments/$recordId'),
      body: request.toJson(),
      expectedStatusCode: 200,
    );
    return _parse(() => SmartCareTreatment.fromJson(response));
  }

  Future<SmartCarePage<SmartCareTreatmentRevision>> listTreatmentRevisions({
    required int farmId,
    required int animalId,
    required int recordId,
    int page = 0,
    int size = 20,
  }) => _list(
    farmId,
    animalId,
    '/treatments/$recordId/revisions',
    page,
    size,
    SmartCareTreatmentRevision.fromJson,
  );

  Future<SmartCarePage<SmartCareVeterinaryVisit>> listVeterinaryVisits({
    required int farmId,
    required int animalId,
    int page = 0,
    int size = 20,
  }) => _list(
    farmId,
    animalId,
    '/veterinary-visits',
    page,
    size,
    SmartCareVeterinaryVisit.fromJson,
  );

  Future<SmartCareVeterinaryVisit> createVeterinaryVisit({
    required int farmId,
    required int animalId,
    required SmartCareVeterinaryVisitRequest request,
  }) async {
    final response = await _requiredResponse(
      'POST',
      _animalUri(farmId, animalId, '/veterinary-visits'),
      body: request.toJson(),
      expectedStatusCode: 201,
    );
    return _parse(() => SmartCareVeterinaryVisit.fromJson(response));
  }

  Future<SmartCarePage<SmartCareReminder>> listReminders({
    required int farmId,
    required int animalId,
    String? reminderType,
    String? status,
    int page = 0,
    int size = 20,
  }) async {
    _validatePagination(page, size);
    final uri = _animalUri(farmId, animalId, '/reminders').replace(
      queryParameters: {
        if (reminderType != null && reminderType.isNotEmpty)
          'reminderType': reminderType,
        if (status != null && status.isNotEmpty) 'status': status,
        'page': '$page',
        'size': '$size',
      },
    );
    return _requestPage(uri, SmartCareReminder.fromJson);
  }

  Future<SmartCareReminder> createReminder({
    required int farmId,
    required int animalId,
    required SmartCareReminderRequest request,
  }) async {
    final response = await _requiredResponse(
      'POST',
      _animalUri(farmId, animalId, '/reminders'),
      body: request.toJson(),
      expectedStatusCode: 201,
    );
    return _parse(() => SmartCareReminder.fromJson(response));
  }

  Future<SmartCareReminder> updateReminder({
    required int farmId,
    required int animalId,
    required int reminderId,
    required SmartCareReminderUpdateRequest request,
  }) async {
    final response = await _requiredResponse(
      'PUT',
      _animalUri(farmId, animalId, '/reminders/$reminderId'),
      body: request.toJson(),
      expectedStatusCode: 200,
    );
    return _parse(() => SmartCareReminder.fromJson(response));
  }

  Future<SmartCareReminder> completeReminder({
    required int farmId,
    required int animalId,
    required int reminderId,
  }) => _changeReminderStatus(farmId, animalId, reminderId, 'complete');

  Future<SmartCareReminder> cancelReminder({
    required int farmId,
    required int animalId,
    required int reminderId,
  }) => _changeReminderStatus(farmId, animalId, reminderId, 'cancel');

  Future<SmartCareReminder> _changeReminderStatus(
    int farmId,
    int animalId,
    int reminderId,
    String action,
  ) async {
    final response = await _requiredResponse(
      'POST',
      _animalUri(farmId, animalId, '/reminders/$reminderId/$action'),
      expectedStatusCode: 200,
    );
    return _parse(() => SmartCareReminder.fromJson(response));
  }

  Future<SmartCarePage<T>> _list<T>(
    int farmId,
    int animalId,
    String path,
    int page,
    int size,
    T Function(Map<String, dynamic>) itemFromJson,
  ) async {
    _validatePagination(page, size);
    final uri = _animalUri(
      farmId,
      animalId,
      path,
    ).replace(queryParameters: {'page': '$page', 'size': '$size'});
    return _requestPage(uri, itemFromJson);
  }

  Future<SmartCarePage<T>> _requestPage<T>(
    Uri uri,
    T Function(Map<String, dynamic>) itemFromJson,
  ) async {
    final response = await _requiredResponse(
      'GET',
      uri,
      expectedStatusCode: 200,
    );
    return _parse(
      () => SmartCarePage<T>.fromJson(response, itemFromJson: itemFromJson),
    );
  }

  Uri _animalUri(int farmId, int animalId, String suffix) {
    _validateId(farmId, 'farm');
    _validateId(animalId, 'animal');
    return Uri.parse(
      '$_baseUrl/api/farms/${_segment(farmId)}/animals/'
      '${_segment(animalId)}/health$suffix',
    );
  }

  String _segment(int value) => Uri.encodeComponent('$value');

  Future<Object?> _request(
    String method,
    Uri uri, {
    Map<String, Object?>? body,
    required int expectedStatusCode,
    bool notFoundIsNull = false,
  }) async {
    final token = accessTokenProvider();
    if (token == null || token.trim().isEmpty) {
      onUnauthorized?.call();
      throw const SmartCareApiException(
        'Your session has ended. Please sign in again.',
        statusCode: 401,
      );
    }

    final headers = <String, String>{
      'Accept': 'application/json, application/problem+json',
      'Authorization': 'Bearer $token',
      if (body != null) 'Content-Type': 'application/json',
    };
    late final http.Response response;
    try {
      final encodedBody = body == null ? null : jsonEncode(body);
      switch (method) {
        case 'GET':
          response = await _client.get(uri, headers: headers).timeout(timeout);
        case 'POST':
          response = await _client
              .post(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
        case 'PUT':
          response = await _client
              .put(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
        default:
          throw StateError('Unsupported SmartCare API method');
      }
    } on http.ClientException {
      throw const SmartCareApiException(
        'Unable to reach SmartCollar. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const SmartCareApiException(
        'The request timed out. Please try again.',
      );
    }

    if (notFoundIsNull && response.statusCode == 404) {
      return null;
    }
    if (response.statusCode != expectedStatusCode) {
      if (response.statusCode == 401) {
        onUnauthorized?.call();
      }
      throw SmartCareApiException(
        _friendlyMessage(response.statusCode),
        statusCode: response.statusCode,
      );
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> || decoded is List) {
        return decoded;
      }
    } on FormatException {
      throw _unexpectedResponse();
    }
    throw _unexpectedResponse();
  }

  Future<Map<String, dynamic>> _requiredResponse(
    String method,
    Uri uri, {
    Map<String, Object?>? body,
    required int expectedStatusCode,
  }) async {
    final response = await _request(
      method,
      uri,
      body: body,
      expectedStatusCode: expectedStatusCode,
    );
    if (response is! Map<String, dynamic>) {
      throw _unexpectedResponse();
    }
    return response;
  }

  T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException {
      throw _unexpectedResponse();
    }
  }

  SmartCareApiException _unexpectedResponse() => const SmartCareApiException(
    'The server returned an unexpected response. Please try again.',
  );

  String _friendlyMessage(int statusCode) => switch (statusCode) {
    400 => 'Please check the information and try again.',
    401 => 'Your session has ended. Please sign in again.',
    403 => 'You do not have permission to access this SmartCare information.',
    404 => 'This SmartCare record could not be found.',
    409 => 'This SmartCare record has changed. Refresh and try again.',
    >= 500 => 'SmartCare is temporarily unavailable. Please try again later.',
    _ => 'SmartCare could not complete the request. Please try again.',
  };

  void _validateId(int id, String label) {
    if (id <= 0) {
      throw SmartCareApiException('Choose a valid $label.', statusCode: 400);
    }
  }

  void _validatePagination(int page, int size) {
    if (page < 0 || size < 1 || size > 100) {
      throw const SmartCareApiException(
        'Choose a valid page and page size.',
        statusCode: 400,
      );
    }
  }
}
