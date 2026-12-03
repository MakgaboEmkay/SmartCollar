import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smartcollar_frontend/features/auth/application/auth_session.dart';
import 'package:smartcollar_frontend/features/auth/data/auth_api_client.dart';
import 'package:smartcollar_frontend/features/auth/data/auth_models.dart';

void main() {
  test(
    'awaits device revocation before clearing the authenticated session',
    () async {
      final session = AuthSession(_FakeAuthGateway());
      addTearDown(session.dispose);
      await session.verifyLoginOtp('challenge', '123456');
      final revocation = Completer<void>();
      var requestedUserId = 0;
      String? tokenDuringRevocation;
      session.setBeforeLogout((userId) async {
        requestedUserId = userId;
        tokenDuringRevocation = session.accessTokenProvider();
        await revocation.future;
      });

      final logout = session.logout();
      await Future<void>.delayed(Duration.zero);

      expect(session.isAuthenticated, isTrue);
      expect(requestedUserId, 17);
      expect(tokenDuringRevocation, 'session-token');

      revocation.complete();
      await logout;

      expect(session.isAuthenticated, isFalse);
      expect(session.accessTokenProvider(), isNull);
    },
  );

  test('completes logout safely when revocation fails', () async {
    final session = AuthSession(_FakeAuthGateway());
    addTearDown(session.dispose);
    await session.verifyLoginOtp('challenge', '123456');
    session.setBeforeLogout((_) async {
      throw Exception('network failure');
    });

    await expectLater(session.logout(), completes);

    expect(session.isAuthenticated, isFalse);
  });

  test('bounds logout when device revocation never completes', () async {
    final session = AuthSession(_FakeAuthGateway());
    addTearDown(session.dispose);
    await session.verifyLoginOtp('challenge', '123456');
    session.setBeforeLogout((_) => Completer<void>().future);

    await session.logout();

    expect(session.isAuthenticated, isFalse);
  });
}

class _FakeAuthGateway implements AuthGateway {
  @override
  Future<LoginResponse> verifyLoginOtp(String challengeId, String code) async =>
      const LoginResponse(
        accessToken: 'session-token',
        tokenType: 'Bearer',
        expiresIn: 3600,
        user: UserProfileResponse(
          id: 17,
          email: 'user@example.test',
          fullName: 'Test User',
          phoneNumber: null,
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
