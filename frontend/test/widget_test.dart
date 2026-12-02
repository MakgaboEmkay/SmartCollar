import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/app/smartcollar_app.dart';
import 'package:smartcollar_frontend/features/auth/data/auth_api_client.dart';

void main() {
  testWidgets('application starts with SmartCollar identity', (tester) async {
    final apiClient = _apiClient((_) async => http.Response('{}', 500));

    await tester.pumpWidget(SmartCollarApp(authApiClient: apiClient));

    expect(find.text('SmartCollar'), findsOneWidget);
    expect(find.text('LIVESTOCK CARE, CONNECTED'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('successful registration navigates to login without signing in', (
    tester,
  ) async {
    final apiClient = _apiClient((request) async {
      expect(request.url.path, '/api/auth/register');
      expect(jsonDecode(request.body), {
        'email': 'farmer@example.test',
        'password': 'long-enough-password',
        'fullName': 'Example Farmer',
        'phoneNumber': null,
      });
      return http.Response(
        jsonEncode({
          'id': 42,
          'email': 'farmer@example.test',
          'fullName': 'Example Farmer',
          'phoneNumber': null,
        }),
        201,
        headers: {'content-type': 'application/json'},
      );
    });

    await tester.pumpWidget(SmartCollarApp(authApiClient: apiClient));
    await _tapVisible(tester, find.text('Create an account'));
    await tester.pumpAndSettle();

    await _enterTextVisible(
      tester,
      find.byKey(const Key('register.fullName')),
      'Example Farmer',
    );
    await _enterTextVisible(
      tester,
      find.byKey(const Key('register.email')),
      'farmer@example.test',
    );
    await _enterTextVisible(
      tester,
      find.byKey(const Key('register.password')),
      'long-enough-password',
    );
    await _tapVisible(tester, find.byKey(const Key('register.submit')));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(
      find.text('Account created. Sign in with your new credentials.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('dashboard.welcome')), findsNothing);
  });

  testWidgets('dashboard stays protected until OTP verification succeeds', (
    tester,
  ) async {
    var loginRequests = 0;
    var verifyRequests = 0;
    final apiClient = _apiClient((request) async {
      expect(request.headers['authorization'], isNull);
      if (request.url.path == '/api/auth/login') {
        loginRequests++;
        return http.Response(
          jsonEncode({
            'challengeId': 'login-challenge',
            'expiresInSeconds': 300,
            'resendAfterSeconds': 60,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      expect(request.url.path, '/api/auth/verify-otp');
      expect(jsonDecode(request.body), {
        'challengeId': 'login-challenge',
        'code': '123456',
      });
      verifyRequests++;
      return http.Response(
        jsonEncode({
          'accessToken': 'test-token-never-rendered',
          'tokenType': 'Bearer',
          'expiresIn': 900,
          'user': {
            'id': 42,
            'email': 'farmer@example.test',
            'fullName': 'Example Farmer',
            'phoneNumber': '555-0101',
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    await tester.pumpWidget(SmartCollarApp(authApiClient: apiClient));
    await _tapVisible(tester, find.text('Sign in').first);
    await tester.pumpAndSettle();
    await _enterTextVisible(
      tester,
      find.byKey(const Key('login.email')),
      'farmer@example.test',
    );
    await _enterTextVisible(
      tester,
      find.byKey(const Key('login.password')),
      'long-enough-password',
    );
    await _tapVisible(tester, find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();

    expect(loginRequests, 1);
    expect(find.text('Verify your email'), findsOneWidget);
    expect(find.byKey(const Key('dashboard.welcome')), findsNothing);
    await _enterTextVisible(
      tester,
      find.byKey(const Key('otp.code')),
      '123456',
    );
    await _tapVisible(tester, find.byKey(const Key('otp.verify')));
    await tester.pumpAndSettle();

    expect(verifyRequests, 1);
    expect(find.text('Welcome, Example Farmer'), findsOneWidget);
    expect(find.text('farmer@example.test'), findsOneWidget);
    expect(find.text('555-0101'), findsOneWidget);
    expect(find.text('test-token-never-rendered'), findsNothing);

    await _tapVisible(tester, find.byKey(const Key('dashboard.logout')));
    await tester.pumpAndSettle();

    expect(find.text('LIVESTOCK CARE, CONNECTED'), findsOneWidget);
    expect(find.text('Welcome, Example Farmer'), findsNothing);
  });

  testWidgets('login ignores keyboard submit while a request is in progress', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    var requests = 0;
    final apiClient = _apiClient((_) {
      requests++;
      return response.future;
    });

    await tester.pumpWidget(SmartCollarApp(authApiClient: apiClient));
    await _tapVisible(tester, find.text('Sign in').first);
    await _enterTextVisible(
      tester,
      find.byKey(const Key('login.email')),
      'farmer@example.test',
    );
    await _enterTextVisible(
      tester,
      find.byKey(const Key('login.password')),
      'short',
    );

    final submit = find.byKey(const Key('login.submit'));
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pump();
    expect(requests, 1);

    final passwordField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('login.password')),
        matching: find.byType(TextField),
      ),
    );
    passwordField.onSubmitted!('short');
    await tester.pump();
    expect(requests, 1);

    response.complete(
      http.Response(
        jsonEncode({
          'challengeId': 'pending-challenge',
          'expiresInSeconds': 300,
          'resendAfterSeconds': 60,
        }),
        200,
      ),
    );
    await tester.pumpAndSettle();
  });

  testWidgets(
    'registration ignores keyboard submit while a request is in progress',
    (tester) async {
      final response = Completer<http.Response>();
      var requests = 0;
      final apiClient = _apiClient((_) {
        requests++;
        return response.future;
      });

      await tester.pumpWidget(SmartCollarApp(authApiClient: apiClient));
      await _tapVisible(tester, find.text('Create an account'));
      await _enterTextVisible(
        tester,
        find.byKey(const Key('register.fullName')),
        'Example Farmer',
      );
      await _enterTextVisible(
        tester,
        find.byKey(const Key('register.email')),
        'farmer@example.test',
      );
      await _enterTextVisible(
        tester,
        find.byKey(const Key('register.password')),
        'long-enough-password',
      );

      final submit = find.byKey(const Key('register.submit'));
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pump();
      expect(requests, 1);

      final phoneField = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const Key('register.phoneNumber')),
          matching: find.byType(TextField),
        ),
      );
      phoneField.onSubmitted!('');
      await tester.pump();
      expect(requests, 1);

      response.complete(
        http.Response(
          jsonEncode({
            'id': 42,
            'email': 'farmer@example.test',
            'fullName': 'Example Farmer',
            'phoneNumber': null,
          }),
          201,
        ),
      );
      await tester.pumpAndSettle();
    },
  );

  testWidgets('login validation prevents an invalid request', (tester) async {
    var requests = 0;
    final apiClient = _apiClient((_) async {
      requests++;
      return http.Response('{}', 200);
    });

    await tester.pumpWidget(SmartCollarApp(authApiClient: apiClient));
    await _tapVisible(tester, find.text('Sign in').first);
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(requests, 0);
  });

  testWidgets('invalid OTP input cannot reach the verification endpoint', (
    tester,
  ) async {
    var verificationRequests = 0;
    final apiClient = _apiClient((request) async {
      if (request.url.path == '/api/auth/login') {
        return http.Response(
          jsonEncode({
            'challengeId': 'login-challenge',
            'expiresInSeconds': 300,
            'resendAfterSeconds': 60,
          }),
          200,
        );
      }
      verificationRequests++;
      return http.Response('{}', 200);
    });

    await tester.pumpWidget(SmartCollarApp(authApiClient: apiClient));
    await _tapVisible(tester, find.text('Sign in').first);
    await _enterTextVisible(
      tester,
      find.byKey(const Key('login.email')),
      'farmer@example.test',
    );
    await _enterTextVisible(
      tester,
      find.byKey(const Key('login.password')),
      'long-enough-password',
    );
    await _tapVisible(tester, find.byKey(const Key('login.submit')));
    await _enterTextVisible(tester, find.byKey(const Key('otp.code')), '12345');
    await _tapVisible(tester, find.byKey(const Key('otp.verify')));

    expect(find.text('Enter the six-digit code.'), findsOneWidget);
    expect(verificationRequests, 0);
    expect(find.byKey(const Key('dashboard.welcome')), findsNothing);
  });

  testWidgets('password recovery requires OTP verification before reset', (
    tester,
  ) async {
    final paths = <String>[];
    final apiClient = _apiClient((request) async {
      paths.add(request.url.path);
      switch (request.url.path) {
        case '/api/auth/forgot-password':
          return http.Response(
            jsonEncode({
              'challengeId': 'recovery-challenge',
              'expiresInSeconds': 300,
              'resendAfterSeconds': 60,
            }),
            202,
          );
        case '/api/auth/verify-password-reset-otp':
          return http.Response(
            jsonEncode({
              'challengeId': 'recovery-challenge',
              'resetToken': 'one-time-reset-token',
              'expiresInSeconds': 600,
            }),
            200,
          );
        case '/api/auth/reset-password':
          return http.Response('', 204);
        default:
          fail('Unexpected API request: ${request.url.path}');
      }
    });

    await tester.pumpWidget(SmartCollarApp(authApiClient: apiClient));
    await _tapVisible(tester, find.text('Sign in').first);
    await _tapVisible(tester, find.byKey(const Key('login.forgotPassword')));
    await _enterTextVisible(
      tester,
      find.byKey(const Key('recovery.email')),
      'farmer@example.test',
    );
    await _tapVisible(tester, find.byKey(const Key('recovery.submit')));

    expect(
      find.text('Enter the six-digit recovery code sent to your email.'),
      findsOneWidget,
    );
    expect(find.text('Resend code in 01:00'), findsOneWidget);
    await _enterTextVisible(
      tester,
      find.byKey(const Key('otp.code')),
      '654321',
    );
    await _tapVisible(tester, find.byKey(const Key('otp.verify')));

    expect(find.text('Create a new password'), findsOneWidget);
    await _enterTextVisible(
      tester,
      find.byKey(const Key('reset.password')),
      'new-password-long',
    );
    await _enterTextVisible(
      tester,
      find.byKey(const Key('reset.confirmPassword')),
      'new-password-long',
    );
    await _tapVisible(tester, find.byKey(const Key('reset.submit')));

    expect(
      find.text(
        'Your password has been updated. Sign in with your new password.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('dashboard.welcome')), findsNothing);
    expect(paths, [
      '/api/auth/forgot-password',
      '/api/auth/verify-password-reset-otp',
      '/api/auth/reset-password',
    ]);
  });

  testWidgets('invalid credentials are shown as a safe friendly error', (
    tester,
  ) async {
    final apiClient = _apiClient(
      (_) async => http.Response(
        jsonEncode({
          'type': 'about:blank',
          'title': 'Unauthorized',
          'status': 401,
          'detail': 'Invalid email or password',
        }),
        401,
        headers: {'content-type': 'application/problem+json'},
      ),
    );

    await tester.pumpWidget(SmartCollarApp(authApiClient: apiClient));
    await _tapVisible(tester, find.text('Sign in').first);
    await tester.pumpAndSettle();
    await _enterTextVisible(
      tester,
      find.byKey(const Key('login.email')),
      'farmer@example.test',
    );
    await _enterTextVisible(
      tester,
      find.byKey(const Key('login.password')),
      'long-enough-password',
    );
    await _tapVisible(tester, find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();

    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(find.text('Invalid email or password'), findsNothing);
  });
}

AuthApiClient _apiClient(
  Future<http.Response> Function(http.Request request) handler,
) {
  return AuthApiClient(baseUrl: 'http://api.test', client: MockClient(handler));
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _enterTextVisible(
  WidgetTester tester,
  Finder finder,
  String text,
) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.enterText(finder, text);
  await tester.pump();
}
