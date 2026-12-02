import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/features/auth/data/auth_api_client.dart';
import 'package:smartcollar_frontend/features/auth/data/auth_models.dart';

void main() {
  group('AuthApiClient', () {
    test(
      'sends exact login contract and parses pending OTP challenge',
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
                'challengeId': 'login-challenge',
                'expiresInSeconds': 300,
                'resendAfterSeconds': 60,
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

        expect(response.challengeId, 'login-challenge');
        expect(response.expiresInSeconds, 300);
        expect(response.resendAfterSeconds, 60);
      },
    );

    test(
      'verifies login OTP and parses the normal authenticated response',
      () async {
        final client = AuthApiClient(
          baseUrl: 'http://api.test',
          client: MockClient((request) async {
            expect(request.url.path, '/api/auth/verify-otp');
            expect(jsonDecode(request.body), {
              'challengeId': 'login-challenge',
              'code': '123456',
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
            );
          }),
        );

        final response = await client.verifyLoginOtp(
          'login-challenge',
          '123456',
        );
        expect(response.accessToken, 'test-access-token');
        expect(response.user.id, 12);
      },
    );

    test(
      'sends recovery requests and reset authorization without storing values',
      () async {
        final requests = <String>[];
        final client = AuthApiClient(
          baseUrl: 'http://api.test',
          client: MockClient((request) async {
            requests.add(request.url.path);
            if (request.url.path == '/api/auth/forgot-password') {
              expect(jsonDecode(request.body), {
                'email': 'farmer@example.test',
              });
              return http.Response(
                jsonEncode({
                  'challengeId': 'recovery-challenge',
                  'expiresInSeconds': 300,
                  'resendAfterSeconds': 60,
                }),
                202,
              );
            }
            if (request.url.path == '/api/auth/verify-password-reset-otp') {
              expect(jsonDecode(request.body), {
                'challengeId': 'recovery-challenge',
                'code': '654321',
              });
              return http.Response(
                jsonEncode({
                  'challengeId': 'recovery-challenge',
                  'resetToken': 'one-time-reset-token',
                  'expiresInSeconds': 600,
                }),
                200,
              );
            }
            expect(request.url.path, '/api/auth/reset-password');
            expect(jsonDecode(request.body), {
              'challengeId': 'recovery-challenge',
              'resetToken': 'one-time-reset-token',
              'newPassword': 'new-password-long',
            });
            return http.Response('', 204);
          }),
        );

        final challenge = await client.forgotPassword('farmer@example.test');
        final authorization = await client.verifyPasswordResetOtp(
          challenge.challengeId,
          '654321',
        );
        await client.resetPassword(
          challengeId: authorization.challengeId,
          resetToken: authorization.resetToken,
          newPassword: 'new-password-long',
        );

        expect(requests, [
          '/api/auth/forgot-password',
          '/api/auth/verify-password-reset-otp',
          '/api/auth/reset-password',
        ]);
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
        'challengeId': 'login-challenge',
        'expiresInSeconds': 300,
        'resendAfterSeconds': 60,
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
