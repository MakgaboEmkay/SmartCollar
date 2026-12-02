import 'package:flutter_test/flutter_test.dart';
import 'package:smartcollar_frontend/features/auth/presentation/auth_validators.dart';

void main() {
  group('AuthValidators', () {
    test('validates email format and maximum length', () {
      expect(AuthValidators.email('farmer@example.test'), isNull);
      expect(AuthValidators.email(''), isNotNull);
      expect(AuthValidators.email('not-an-email'), isNotNull);
      expect(
        AuthValidators.email('${List.filled(245, 'a').join()}@example.test'),
        isNotNull,
      );
    });

    test('validates password character and UTF-8 byte limits', () {
      expect(AuthValidators.password('long-enough-password'), isNull);
      expect(AuthValidators.password('short'), isNotNull);
      expect(AuthValidators.loginPassword('short'), isNull);
      expect(AuthValidators.password('short'), isNotNull);
      expect(AuthValidators.loginPassword(''), isNotNull);
      expect(
        AuthValidators.loginPassword(List.filled(73, 'a').join()),
        isNotNull,
      );
      expect(AuthValidators.password(List.filled(37, 'é').join()), isNotNull);
      expect(
        AuthValidators.loginPassword(List.filled(25, '😀').join()),
        isNotNull,
      );
    });

    test('validates name and optional phone length', () {
      expect(AuthValidators.fullName('Example Farmer'), isNull);
      expect(AuthValidators.fullName('  '), isNotNull);
      expect(AuthValidators.fullName(List.filled(151, 'a').join()), isNotNull);
      expect(AuthValidators.phoneNumber(null), isNull);
      expect(AuthValidators.phoneNumber(List.filled(32, '1').join()), isNull);
      expect(
        AuthValidators.phoneNumber(List.filled(33, '1').join()),
        isNotNull,
      );
    });

    test('validates six-digit OTP input', () {
      expect(AuthValidators.otp('123456'), isNull);
      expect(AuthValidators.otp('12345'), isNotNull);
      expect(AuthValidators.otp('12a456'), isNotNull);
      expect(AuthValidators.otp(null), isNotNull);
    });
  });
}
