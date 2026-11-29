import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/features/auth/data/auth_api_client.dart';
import 'package:smartcollar_frontend/features/auth/data/auth_models.dart';

void main() {
  group('AuthApiClient', () {
    test(
      'sends exact login contract and parses token and safe profile',
      () async {
        final client = AuthApiClient(
          baseUrl: 'http://api.test/',
          client: MockClient((request) async {
            expect(request.method, 'POST');
            expect(request.url.toString(), 'http://api.test/api/auth/login');
            expect(request.headers['content-type'], 'application/json');
            expect(jsonDecode(request.body), {
              'email': 'farmer@example.test',
              'password': 'long-enough-password',
            });
            return http.Response(
              jsonEncode({
                'accessToken': 'test-access-token',
                'tokenType': 'Bearer',
                'expiresIn': 900,
                'user': {
                  'id': 12,
                  'email': 'farmer@example.test',
                  'fullName': 'Example Farmer',
                  'phoneNumber': null,
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        final response = await client.login(
          const LoginRequest(
            email: 'farmer@example.test',
            password: 'long-enough-password',
          ),
        );

        expect(response.accessToken, 'test-access-token');
        expect(response.tokenType, 'Bearer');
        expect(response.expiresIn, 900);
        expect(response.user.id, 12);
        expect(response.user.email, 'farmer@example.test');
        expect(response.user.phoneNumber, isNull);
      },
    );

    test('sends exact registration fields and parses safe profile', () async {
      final client = AuthApiClient(
        baseUrl: 'http://api.test',
        client: MockClient((request) async {
          expect(request.url.path, '/api/auth/register');
          expect(jsonDecode(request.body), {
            'email': 'farmer@example.test',
            'password': 'long-enough-password',
            'fullName': 'Example Farmer',
            'phoneNumber': '555-0101',
          });
          return http.Response(
            jsonEncode({
              'id': 13,
              'email': 'farmer@example.test',
              'fullName': 'Example Farmer',
              'phoneNumber': '555-0101',
            }),
            201,
          );
        }),
      );

      final response = await client.register(
        const RegistrationRequest(
          email: 'farmer@example.test',
          password: 'long-enough-password',
          fullName: 'Example Farmer',
          phoneNumber: '555-0101',
        ),
      );

      expect(response.user.id, 13);
      expect(response.user.fullName, 'Example Farmer');
      expect(response.user.phoneNumber, '555-0101');
    });

    test(
      'maps backend validation errors without exposing raw problem details',
      () async {
        final client = _clientWithResponse(400, {
          'type': 'about:blank',
          'title': 'Bad Request',
          'status': 400,
          'detail': 'Request validation failed',
          'errors': ['email: sensitive internal validation message'],
        });

        await expectLater(
          client.register(_registrationRequest),
          throwsA(
            isA<AuthApiException>()
                .having((error) => error.statusCode, 'statusCode', 400)
                .having(
                  (error) => error.message,
                  'message',
                  'Please check the information you entered and try again.',
                ),
          ),
        );
      },
    );

    test('maps invalid credentials and conflicts safely', () async {
      final invalidCredentials = _clientWithResponse(401, {
        'status': 401,
        'detail': 'Invalid email or password',
      });
      final duplicateEmail = _clientWithResponse(409, {
        'status': 409,
        'detail': 'Request conflicts with existing data',
      });

      await expectLater(
        invalidCredentials.login(_loginRequest),
        throwsA(
          isA<AuthApiException>().having(
            (error) => error.message,
            'message',
            'Email or password is incorrect.',
          ),
        ),
      );
      await expectLater(
        duplicateEmail.register(_registrationRequest),
        throwsA(
          isA<AuthApiException>().having(
            (error) => error.message,
            'message',
            'These details conflict with existing information. Please review them and try again.',
          ),
        ),
      );
    });

    test('rejects unexpected successful status codes', () async {
      final registration = _clientWithResponse(200, {
        'id': 13,
        'email': 'farmer@example.test',
        'fullName': 'Example Farmer',
        'phoneNumber': null,
      });
      final login = _clientWithResponse(201, {
        'accessToken': 'test-access-token',
        'tokenType': 'Bearer',
        'expiresIn': 900,
        'user': {
          'id': 13,
          'email': 'farmer@example.test',
          'fullName': 'Example Farmer',
          'phoneNumber': null,
        },
      });

      await expectLater(
        registration.register(_registrationRequest),
        throwsA(
          isA<AuthApiException>()
              .having((error) => error.statusCode, 'statusCode', 200)
              .having(
                (error) => error.message,
                'message',
                'The server returned an unexpected response. Please try again.',
              ),
        ),
      );
      await expectLater(
        login.login(_loginRequest),
        throwsA(
          isA<AuthApiException>()
              .having((error) => error.statusCode, 'statusCode', 201)
              .having(
                (error) => error.message,
                'message',
                'The server returned an unexpected response. Please try again.',
              ),
        ),
      );
    });

    test('maps server and network failures to safe messages', () async {
      final serverFailure = _clientWithResponse(503, {
        'status': 503,
        'detail': 'database host and stack trace must not reach UI',
      });
      final networkFailure = AuthApiClient(
        baseUrl: 'http://api.test',
        client: MockClient((_) async => throw http.ClientException('internal')),
      );

      await expectLater(
        serverFailure.login(_loginRequest),
        throwsA(
          isA<AuthApiException>().having(
            (error) => error.message,
            'message',
            'SmartCollar is temporarily unavailable. Please try again later.',
          ),
        ),
      );
      await expectLater(
        networkFailure.login(_loginRequest),
        throwsA(
          isA<AuthApiException>()
              .having(
                (error) => error.message,
                'message',
                'Unable to reach SmartCollar. Check your connection and try again.',
              )
              .having(
                (error) => error.toString(),
                'toString',
                isNot('internal'),
              ),
        ),
      );
    });
  });
}

const _loginRequest = LoginRequest(
  email: 'farmer@example.test',
  password: 'long-enough-password',
);

const _registrationRequest = RegistrationRequest(
  email: 'farmer@example.test',
  password: 'long-enough-password',
  fullName: 'Example Farmer',
);

AuthApiClient _clientWithResponse(int statusCode, Map<String, Object?> body) {
  return AuthApiClient(
    baseUrl: 'http://api.test',
    client: MockClient(
      (_) async => http.Response(
        jsonEncode(body),
        statusCode,
        headers: {'content-type': 'application/problem+json'},
      ),
    ),
  );
}
