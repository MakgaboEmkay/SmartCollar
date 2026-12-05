import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => message;
}

class AuthChallenge {
  const AuthChallenge(this.id);

  final String id;
}

class AuthenticatedUser {
  const AuthenticatedUser({required this.token, this.name});

  final String token;
  final String? name;
}

class AuthApi {
  AuthApi({required this.baseUrl, required this.client});

  final String baseUrl;
  final http.Client client;

  Future<AuthChallenge> requestLoginCode(String email, String password) async {
    final response = await client.post(
      _uri('/api/auth/login'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    final map = _readResponse(response);
    return AuthChallenge(map['challengeId'] as String);
  }

  Future<AuthenticatedUser> verifyLoginCode(
    String challengeId,
    String code,
  ) async {
    final response = await client.post(
      _uri('/api/auth/verify-otp'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'challengeId': challengeId, 'code': code}),
    );
    final map = _readResponse(response);
    final user = map['user'] == null ? null : jsonMap(map['user'], 'user');
    return AuthenticatedUser(
      token: map['accessToken'] as String,
      name: optionalString(user?['fullName']),
    );
  }

  Uri _uri(String path) => Uri.parse(baseUrl).resolve(path);
}

abstract interface class DashboardSource {
  Future<List<Farm>> getFarms();
  Future<FarmDashboard> getDashboard(int farmId);
  Future<List<MlAssessment>> getMlAssessments(int farmId, {int? animalId});
  Future<TelemetryPage> getTelemetryHistory({
    required int farmId,
    required int collarId,
    required DateTime from,
    required DateTime to,
  });
  Future<AlertDetail> getAlertDetail(int farmId, int alertId);
  Future<List<SmartResponseNotification>> getAlertNotifications(
    int farmId,
    int alertId,
  );
}

class DashboardApi implements DashboardSource {
  DashboardApi({
    required this.baseUrl,
    required this.client,
    required this.accessTokenProvider,
    required this.onUnauthorized,
  });

  final String baseUrl;
  final http.Client client;
  final String? Function() accessTokenProvider;
  final void Function() onUnauthorized;

  @override
  Future<List<Farm>> getFarms() async {
    final map = await _get(
      '/api/farms',
      query: const {'page': '0', 'size': '50'},
    );
    return jsonList(
      map['content'],
      'farms',
    ).map(Farm.fromJson).toList(growable: false);
  }

  @override
  Future<FarmDashboard> getDashboard(int farmId) async {
    final map = await _get('/api/farms/$farmId/dashboard');
    return FarmDashboard.fromJson(map);
  }

  @override
  Future<List<MlAssessment>> getMlAssessments(
    int farmId, {
    int? animalId,
  }) async {
    final map = await _get(
      '/api/farms/$farmId/herd-guardian/ml-assessments',
      query: {
        if (animalId != null) 'animalId': '$animalId',
        'page': '0',
        'size': '50',
      },
    );
    return jsonList(
      map['content'],
      'ML assessments',
    ).map(MlAssessment.fromJson).toList(growable: false);
  }

  @override
  Future<TelemetryPage> getTelemetryHistory({
    required int farmId,
    required int collarId,
    required DateTime from,
    required DateTime to,
  }) async {
    final map = await _get(
      '/api/farms/$farmId/collars/$collarId/telemetry',
      query: {
        'page': '0',
        'size': '100',
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
      },
    );
    return TelemetryPage.fromJson(map);
  }

  @override
  Future<AlertDetail> getAlertDetail(int farmId, int alertId) async {
    final map = await _get('/api/farms/$farmId/herd-guardian/alerts/$alertId');
    return AlertDetail.fromJson(map);
  }

  @override
  Future<List<SmartResponseNotification>> getAlertNotifications(
    int farmId,
    int alertId,
  ) async {
    final map = await _get(
      '/api/farms/$farmId/smart-response/alerts/$alertId/notifications',
      query: const {'page': '0', 'size': '20'},
    );
    return jsonList(
      map['content'],
      'notifications',
    ).map(SmartResponseNotification.fromJson).toList(growable: false);
  }

  Future<JsonMap> _get(String path, {Map<String, String>? query}) async {
    final uri =
        Uri.parse(baseUrl).resolve(path).replace(queryParameters: query);
    final token = accessTokenProvider();
    if (token == null || token.isEmpty) {
      onUnauthorized();
      throw const ApiException(401, 'Your session has expired. Sign in again.');
    }
    final response = await client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );
    return _readResponse(response, onUnauthorized: onUnauthorized);
  }
}

JsonMap _readResponse(
  http.Response response, {
  void Function()? onUnauthorized,
}) {
  if (response.statusCode < 200 || response.statusCode >= 300) {
    if (response.statusCode == 401) onUnauthorized?.call();
    final message = switch (response.statusCode) {
      401 => 'Your session has expired. Sign in again.',
      403 => 'You do not have permission to view this information.',
      >= 500 => 'The SmartCollar service is unavailable. Try again shortly.',
      _ => 'The request could not be completed (${response.statusCode}).',
    };
    throw ApiException(response.statusCode, message);
  }
  if (response.body.isEmpty) return <String, dynamic>{};
  final decoded = jsonDecode(response.body);
  return jsonMap(decoded, 'response');
}
