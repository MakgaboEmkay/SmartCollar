import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/features/farms/data/farm_api_client.dart';
import 'package:smartcollar_frontend/features/farms/data/farm_models.dart';

void main() {
  group('FarmApiClient', () {
    test('lists farms with bearer token and parses pagination', () async {
      final client = FarmApiClient(
        baseUrl: 'http://api.test/',
        accessTokenProvider: () => 'synthetic-access-token',
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/farms');
          expect(request.url.queryParameters, {'page': '0', 'size': '20'});
          expect(
            request.headers['authorization'],
            'Bearer synthetic-access-token',
          );
          return http.Response(
            jsonEncode(
              _farmPage(
                content: [_farmJson()],
                page: 0,
                size: 20,
                totalElements: 21,
                totalPages: 2,
                first: true,
                last: false,
              ),
            ),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final response = await client.listFarms();

      expect(response.content, hasLength(1));
      expect(response.content.single.id, 17);
      expect(response.content.single.description, isNull);
      expect(response.content.single.addressLine, isNull);
      expect(response.content.single.createdAt, isNull);
      expect(response.page, 0);
      expect(response.size, 20);
      expect(response.totalElements, 21);
      expect(response.totalPages, 2);
      expect(response.first, isTrue);
      expect(response.last, isFalse);
    });

    test(
      'gets farm details and parses optional fields and timestamps',
      () async {
        final client = _clientWith(
          200,
          _farmJson(
            description: 'North grazing block',
            addressLine: '12 Farm Road',
            locality: 'Example Town',
            region: 'Northern Region',
            country: 'South Africa',
            createdAt: '2026-01-02T03:04:05Z',
            updatedAt: '2026-02-03T04:05:06Z',
          ),
        );

        final farm = await client.getFarm(17);

        expect(farm.id, 17);
        expect(farm.name, 'Example Farm');
        expect(farm.description, 'North grazing block');
        expect(farm.addressLine, '12 Farm Road');
        expect(farm.locality, 'Example Town');
        expect(farm.region, 'Northern Region');
        expect(farm.country, 'South Africa');
        expect(farm.createdAt, DateTime.utc(2026, 1, 2, 3, 4, 5));
        expect(farm.updatedAt, DateTime.utc(2026, 2, 3, 4, 5, 6));
      },
    );

    test(
      'creates a farm with the exact request fields and requires 201',
      () async {
        final client = FarmApiClient(
          baseUrl: 'http://api.test',
          accessTokenProvider: () => 'synthetic-access-token',
          client: MockClient((request) async {
            expect(request.method, 'POST');
            expect(request.url.path, '/api/farms');
            expect(
              request.headers['authorization'],
              'Bearer synthetic-access-token',
            );
            expect(request.headers['content-type'], 'application/json');
            expect(jsonDecode(request.body), {
              'name': 'Example Farm',
              'description': null,
              'addressLine': null,
              'locality': 'Example Town',
              'region': null,
              'country': 'South Africa',
            });
            return http.Response(jsonEncode(_farmJson()), 201);
          }),
        );

        final farm = await client.createFarm(
          const FarmRequest(
            name: 'Example Farm',
            locality: 'Example Town',
            country: 'South Africa',
          ),
        );

        expect(farm.id, 17);
        expect(farm.name, 'Example Farm');
      },
    );

    test('rejects requests when the in-memory token is missing', () async {
      var requests = 0;
      var unauthorizedCallbacks = 0;
      final client = FarmApiClient(
        accessTokenProvider: () => null,
        onUnauthorized: () => unauthorizedCallbacks++,
        client: MockClient((_) async {
          requests++;
          return http.Response('{}', 200);
        }),
      );

      await expectLater(
        client.listFarms(),
        throwsA(
          isA<FarmApiException>()
              .having((error) => error.statusCode, 'statusCode', 401)
              .having(
                (error) => error.message,
                'message',
                'Your session has ended. Please sign in again.',
              ),
        ),
      );
      expect(requests, 0);
      expect(unauthorizedCallbacks, 1);
    });

    test('logs out when the backend rejects the bearer token', () async {
      var unauthorizedCallbacks = 0;
      final client = FarmApiClient(
        accessTokenProvider: () => 'synthetic-access-token',
        onUnauthorized: () => unauthorizedCallbacks++,
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'title': 'Unauthorized'}),
            401,
            headers: {'content-type': 'application/problem+json'},
          ),
        ),
      );

      await expectLater(
        client.listFarms(),
        throwsA(
          isA<FarmApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            401,
          ),
        ),
      );
      expect(unauthorizedCallbacks, 1);
    });

    test('maps backend Problem Details statuses to safe messages', () async {
      final cases = {
        400: 'Please check the farm information and try again.',
        401: 'Your session has ended. Please sign in again.',
        403: 'You do not have permission to access this farm.',
        404: 'This farm could not be found.',
        409: 'This request conflicts with existing farm information.',
      };

      for (final entry in cases.entries) {
        final client = _clientWith(entry.key, {
          'type': 'about:blank',
          'title': 'Backend error title',
          'status': entry.key,
          'detail': 'Internal exception text must not be shown.',
          'errors': ['Internal validation message'],
        });

        await expectLater(
          client.listFarms(),
          throwsA(
            isA<FarmApiException>()
                .having((error) => error.statusCode, 'statusCode', entry.key)
                .having((error) => error.message, 'message', entry.value)
                .having(
                  (error) => error.message,
                  'safe message',
                  isNot(contains('Internal')),
                ),
          ),
        );
      }
    });

    test('rejects unexpected successful status codes', () async {
      final listing = _clientWith(201, _farmPage(content: []));
      final details = _clientWith(201, _farmJson());
      final registration = _clientWith(200, _farmJson());

      await expectLater(
        listing.listFarms(),
        throwsA(
          isA<FarmApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            201,
          ),
        ),
      );
      await expectLater(
        details.getFarm(17),
        throwsA(
          isA<FarmApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            201,
          ),
        ),
      );
      await expectLater(
        registration.createFarm(const FarmRequest(name: 'Example Farm')),
        throwsA(
          isA<FarmApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            200,
          ),
        ),
      );
    });

    test('validates pagination bounds locally', () async {
      var requests = 0;
      final client = FarmApiClient(
        accessTokenProvider: () => 'synthetic-access-token',
        client: MockClient((_) async {
          requests++;
          return http.Response('{}', 200);
        }),
      );

      await expectLater(
        client.listFarms(page: -1),
        throwsA(
          isA<FarmApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            400,
          ),
        ),
      );
      await expectLater(
        client.listFarms(size: 101),
        throwsA(isA<FarmApiException>()),
      );
      expect(requests, 0);
    });

    test('maps network and timeout failures to safe messages', () async {
      final networkFailure = FarmApiClient(
        accessTokenProvider: () => 'synthetic-access-token',
        client: MockClient(
          (_) async => throw http.ClientException('private host details'),
        ),
      );
      final timeoutResponse = Completer<http.Response>();
      final timeout = FarmApiClient(
        accessTokenProvider: () => 'synthetic-access-token',
        timeout: const Duration(milliseconds: 1),
        client: MockClient((_) => timeoutResponse.future),
      );

      await expectLater(
        networkFailure.listFarms(),
        throwsA(
          isA<FarmApiException>()
              .having(
                (error) => error.message,
                'message',
                'Unable to reach SmartCollar. Check your connection and try again.',
              )
              .having(
                (error) => error.message,
                'safe message',
                isNot(contains('private host')),
              ),
        ),
      );
      await expectLater(
        timeout.listFarms(),
        throwsA(
          isA<FarmApiException>().having(
            (error) => error.message,
            'message',
            'The request timed out. Please try again.',
          ),
        ),
      );
    });
  });
}

FarmApiClient _clientWith(int statusCode, Map<String, Object?> body) {
  return FarmApiClient(
    baseUrl: 'http://api.test',
    accessTokenProvider: () => 'synthetic-access-token',
    client: MockClient(
      (_) async => http.Response(
        jsonEncode(body),
        statusCode,
        headers: {'content-type': 'application/problem+json'},
      ),
    ),
  );
}

Map<String, Object?> _farmJson({
  String? description,
  String? addressLine,
  String? locality,
  String? region,
  String? country,
  String? createdAt,
  String? updatedAt,
}) {
  return {
    'id': 17,
    'name': 'Example Farm',
    'description': description,
    'addressLine': addressLine,
    'locality': locality,
    'region': region,
    'country': country,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };
}

Map<String, Object?> _farmPage({
  required List<Map<String, Object?>> content,
  int page = 0,
  int size = 20,
  int totalElements = 0,
  int totalPages = 0,
  bool first = true,
  bool last = true,
}) {
  return {
    'content': content,
    'page': page,
    'size': size,
    'totalElements': totalElements,
    'totalPages': totalPages,
    'first': first,
    'last': last,
  };
}
