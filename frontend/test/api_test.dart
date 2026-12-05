import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/data/smartcollar_api.dart';

void main() {
  test(
    'history request uses the backend telemetry route and bearer token',
    () async {
      http.Request? captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'content': [],
            'page': 0,
            'size': 100,
            'totalElements': 0,
            'totalPages': 0,
            'first': true,
            'last': true,
          }),
          200,
        );
      });
      final api = DashboardApi(
        baseUrl: 'http://localhost:8080',
        client: client,
        accessTokenProvider: () => 'test-token',
        onUnauthorized: () {},
      );

      await api.getTelemetryHistory(
        farmId: 7,
        collarId: 13,
        from: DateTime.utc(2026, 12, 4),
        to: DateTime.utc(2026, 12, 5),
      );

      expect(captured?.url.path, '/api/farms/7/collars/13/telemetry');
      expect(captured?.url.queryParameters['page'], '0');
      expect(captured?.url.queryParameters['size'], '100');
      expect(captured?.url.queryParameters['from'], isNotEmpty);
      expect(captured?.headers['Authorization'], 'Bearer test-token');
      client.close();
    },
  );

  test(
    'unauthorized response invokes session cleanup and reports expiry',
    () async {
      var signedOut = false;
      final api = DashboardApi(
        baseUrl: 'http://localhost:8080',
        client: MockClient((_) async => http.Response('{}', 401)),
        accessTokenProvider: () => 'expired-token',
        onUnauthorized: () => signedOut = true,
      );

      await expectLater(
        api.getDashboard(7),
        throwsA(
          isA<ApiException>().having(
            (error) => error.statusCode,
            'status code',
            401,
          ),
        ),
      );
      expect(signedOut, isTrue);
    },
  );
}
