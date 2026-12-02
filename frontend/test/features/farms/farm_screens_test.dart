import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/app/smartcollar_app.dart';
import 'package:smartcollar_frontend/features/auth/data/auth_api_client.dart';

void main() {
  testWidgets('authenticated user can list and open farm details', (
    tester,
  ) async {
    final farmRequests = <String>[];
    final app = _app(
      MockClient((request) async {
        farmRequests.add(request.url.path);
        expect(
          request.headers['authorization'],
          'Bearer synthetic-farm-access-token',
        );
        if (request.url.path == '/api/farms') {
          expect(request.url.queryParameters, {'page': '0', 'size': '20'});
          return http.Response(
            jsonEncode(_farmPage(content: [_farmJson()])),
            200,
          );
        }
        if (request.url.path == '/api/farms/17') {
          return http.Response(
            jsonEncode(
              _farmJson(
                description: 'North grazing block',
                locality: 'Example Town',
              ),
            ),
            200,
          );
        }
        return http.Response('{}', 404);
      }),
    );

    await tester.pumpWidget(app);
    await _signIn(tester);
    await _openFarmList(tester);

    expect(find.text('Your farms'), findsOneWidget);
    expect(find.byKey(const Key('farms.card.17')), findsOneWidget);

    await _tapAndSettle(tester, find.byKey(const Key('farms.card.17')));

    expect(find.text('Example Farm'), findsOneWidget);
    expect(find.text('North grazing block'), findsOneWidget);
    expect(find.text('12 Farm Road'), findsOneWidget);
    expect(find.text('Example Town'), findsOneWidget);
    expect(farmRequests, ['/api/farms', '/api/farms/17']);
  });

  testWidgets('farm list shows loading and an honest empty state', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    final app = _app(MockClient((_) => response.future));

    await tester.pumpWidget(app);
    await _signIn(tester);
    await _openFarmList(tester, settle: false);
    expect(find.byKey(const Key('farms.loading')), findsOneWidget);

    response.complete(http.Response(jsonEncode(_farmPage(content: [])), 200));
    await tester.pumpAndSettle();
    expect(find.text('No farms yet'), findsOneWidget);
    expect(find.text('Register your first farm'), findsOneWidget);
  });

  testWidgets('farm registration validates and sends the exact fields', (
    tester,
  ) async {
    var postCount = 0;
    final app = _app(
      MockClient((request) async {
        if (request.method == 'POST') {
          postCount++;
          expect(request.url.path, '/api/farms');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-farm-access-token',
          );
          expect(jsonDecode(request.body), {
            'name': 'Oak Meadow',
            'description': 'Mixed pasture',
            'addressLine': '12 Farm Road',
            'locality': 'Example Town',
            'region': 'Northern Region',
            'country': 'South Africa',
          });
          return http.Response(
            jsonEncode(
              _farmJson(
                id: 21,
                name: 'Oak Meadow',
                description: 'Mixed pasture',
                addressLine: '12 Farm Road',
                locality: 'Example Town',
                region: 'Northern Region',
                country: 'South Africa',
              ),
            ),
            201,
          );
        }
        return http.Response(jsonEncode(_farmPage(content: [])), 200);
      }),
    );

    await tester.pumpWidget(app);
    await _signIn(tester);
    await _openFarmList(tester);
    await _tapAndSettle(tester, find.byKey(const Key('farms.register.open')));
    await _tapAndSettle(
      tester,
      find.byKey(const Key('farm.registration.submit')),
    );

    expect(find.text('Enter a farm name.'), findsOneWidget);
    expect(postCount, 0);

    await _enterVisible(
      tester,
      find.byKey(const Key('farm.registration.name')),
      'Oak Meadow',
    );
    await _enterVisible(
      tester,
      find.byKey(const Key('farm.registration.description')),
      'Mixed pasture',
    );
    await _enterVisible(
      tester,
      find.byKey(const Key('farm.registration.addressLine')),
      '12 Farm Road',
    );
    await _enterVisible(
      tester,
      find.byKey(const Key('farm.registration.locality')),
      'Example Town',
    );
    await _enterVisible(
      tester,
      find.byKey(const Key('farm.registration.region')),
      'Northern Region',
    );
    await _enterVisible(
      tester,
      find.byKey(const Key('farm.registration.country')),
      'South Africa',
    );
    await _tapAndSettle(
      tester,
      find.byKey(const Key('farm.registration.submit')),
    );

    expect(postCount, 1);
    expect(find.text('Oak Meadow'), findsOneWidget);
    expect(
      find.text('Oak Meadow was registered successfully.'),
      findsOneWidget,
    );
  });

  testWidgets('farm registration prevents duplicate keyboard submissions', (
    tester,
  ) async {
    final postResponse = Completer<http.Response>();
    var postCount = 0;
    final app = _app(
      MockClient((request) async {
        if (request.method == 'POST') {
          postCount++;
          return postResponse.future;
        }
        return http.Response(jsonEncode(_farmPage(content: [])), 200);
      }),
    );

    await tester.pumpWidget(app);
    await _signIn(tester);
    await _openFarmList(tester);
    await _tapAndSettle(tester, find.byKey(const Key('farms.register.open')));
    await _enterVisible(
      tester,
      find.byKey(const Key('farm.registration.name')),
      'Oak Meadow',
    );

    final submit = find.byKey(const Key('farm.registration.submit'));
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pump();
    expect(postCount, 1);

    final countryField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('farm.registration.country')),
        matching: find.byType(TextField),
      ),
    );
    countryField.onSubmitted!('');
    await tester.pump();
    expect(postCount, 1);

    postResponse.complete(
      http.Response(jsonEncode(_farmJson(id: 21, name: 'Oak Meadow')), 201),
    );
    await tester.pumpAndSettle();
    expect(find.text('Oak Meadow'), findsOneWidget);
  });

  testWidgets('expired in-memory token returns navigation to public home', (
    tester,
  ) async {
    final app = _app(
      MockClient(
        (_) async => http.Response(jsonEncode(_farmPage(content: [])), 200),
      ),
      expiresIn: 5,
    );

    await tester.pumpWidget(app);
    await _signIn(tester);
    await _openFarmList(tester);
    expect(find.text('Your farms'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.text('LIVESTOCK CARE, CONNECTED'), findsOneWidget);
    expect(find.text('Your farms'), findsNothing);
  });

  testWidgets('rejected bearer token logs out and removes farm navigation', (
    tester,
  ) async {
    final app = _app(MockClient((_) async => http.Response('{}', 401)));

    await tester.pumpWidget(app);
    await _signIn(tester);
    await _openFarmList(tester);
    await tester.pumpAndSettle();

    expect(find.text('LIVESTOCK CARE, CONNECTED'), findsOneWidget);
    expect(find.text('Your farms'), findsNothing);
    expect(find.byKey(const Key('dashboard.manageFarms')), findsNothing);
  });
}

SmartCollarApp _app(http.Client farmHttpClient, {int expiresIn = 900}) {
  final authApiClient = AuthApiClient(
    baseUrl: 'http://api.test',
    client: MockClient((request) async {
      if (request.url.path == '/api/auth/login') {
        return http.Response(
          jsonEncode({
            'challengeId': 'farm-login-challenge',
            'expiresInSeconds': 300,
            'resendAfterSeconds': 60,
          }),
          200,
        );
      }
      expect(request.url.path, '/api/auth/verify-otp');
      return http.Response(
        jsonEncode({
          'accessToken': 'synthetic-farm-access-token',
          'tokenType': 'Bearer',
          'expiresIn': expiresIn,
          'user': {
            'id': 42,
            'email': 'farmer@example.test',
            'fullName': 'Example Farmer',
            'phoneNumber': null,
          },
        }),
        200,
      );
    }),
  );
  return SmartCollarApp(
    authApiClient: authApiClient,
    farmHttpClient: farmHttpClient,
  );
}

Future<void> _signIn(WidgetTester tester) async {
  await _tapAndSettle(tester, find.text('Sign in').first);
  await _enterVisible(
    tester,
    find.byKey(const Key('login.email')),
    'farmer@example.test',
  );
  await _enterVisible(
    tester,
    find.byKey(const Key('login.password')),
    'test-password',
  );
  await _tapAndSettle(tester, find.byKey(const Key('login.submit')));
  await _enterVisible(tester, find.byKey(const Key('otp.code')), '123456');
  await _tapAndSettle(tester, find.byKey(const Key('otp.verify')));
}

Future<void> _openFarmList(WidgetTester tester, {bool settle = true}) async {
  final manageFarms = find.byKey(const Key('dashboard.manageFarms'));
  await tester.ensureVisible(manageFarms);
  await tester.pumpAndSettle();
  await tester.tap(manageFarms);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
  if (settle) {
    await tester.pumpAndSettle();
  }
}

Future<void> _tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _enterVisible(
  WidgetTester tester,
  Finder finder,
  String value,
) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.enterText(finder, value);
  await tester.pump();
}

Map<String, Object?> _farmJson({
  int id = 17,
  String name = 'Example Farm',
  String? description,
  String? addressLine = '12 Farm Road',
  String? locality,
  String? region,
  String? country,
  String? createdAt,
  String? updatedAt,
}) {
  return {
    'id': id,
    'name': name,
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
