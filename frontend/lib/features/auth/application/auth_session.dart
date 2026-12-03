import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/access_token_provider.dart';
import '../data/auth_api_client.dart';
import '../data/auth_models.dart';

class AuthSession extends ChangeNotifier {
  static const _logoutCleanupTimeout = Duration(seconds: 6);

  AuthSession(this._authGateway);

  final AuthGateway _authGateway;
  String? _accessToken;
  UserProfileResponse? _user;
  DateTime? _accessTokenExpiresAt;
  Timer? _accessTokenExpiryTimer;
  Future<void> Function(int userId)? _beforeLogout;
  Future<void>? _logoutOperation;

  void setBeforeLogout(Future<void> Function(int userId)? callback) {
    _beforeLogout = callback;
  }

  UserProfileResponse? get user => _user;
  bool get isAuthenticated {
    final expiresAt = _accessTokenExpiresAt;
    return _accessToken != null &&
        _user != null &&
        expiresAt != null &&
        DateTime.now().isBefore(expiresAt);
  }

  InMemoryAccessTokenProvider get accessTokenProvider =>
      _accessTokenForAuthenticatedRequest;

  Future<RegistrationResponse> register(RegistrationRequest request) async {
    return _authGateway.register(request);
  }

  Future<OtpChallengeResponse> login(LoginRequest request) {
    return _authGateway.login(request);
  }

  Future<UserProfileResponse> verifyLoginOtp(
    String challengeId,
    String code,
  ) async {
    final response = await _authGateway.verifyLoginOtp(challengeId, code);
    _accessTokenExpiryTimer?.cancel();
    _accessToken = response.accessToken;
    _user = response.user;
    _accessTokenExpiresAt = DateTime.now().add(
      Duration(seconds: response.expiresIn),
    );
    _accessTokenExpiryTimer = Timer(
      Duration(seconds: response.expiresIn),
      () => unawaited(logout()),
    );
    notifyListeners();
    return response.user;
  }

  Future<OtpChallengeResponse> resendOtp(String challengeId) {
    return _authGateway.resendOtp(challengeId);
  }

  Future<OtpChallengeResponse> requestPasswordReset(String email) {
    return _authGateway.forgotPassword(email);
  }

  Future<PasswordResetVerificationResponse> verifyPasswordResetOtp(
    String challengeId,
    String code,
  ) {
    return _authGateway.verifyPasswordResetOtp(challengeId, code);
  }

  Future<void> resetPassword({
    required String challengeId,
    required String resetToken,
    required String newPassword,
  }) {
    return _authGateway.resetPassword(
      challengeId: challengeId,
      resetToken: resetToken,
      newPassword: newPassword,
    );
  }

  String? _accessTokenForAuthenticatedRequest() {
    return isAuthenticated ? _accessToken : null;
  }

  Future<void> logout() {
    return _logoutOperation ??= _performLogout();
  }

  Future<void> _performLogout() async {
    final beforeLogout = _beforeLogout;
    final userId = _user?.id;
    try {
      if (beforeLogout != null && userId != null) {
        await beforeLogout(userId).timeout(_logoutCleanupTimeout);
      }
    } on TimeoutException {
      debugPrint('Push-device revocation timed out during sign-out.');
    } on Exception {
      debugPrint('Push-device revocation did not complete during sign-out.');
    } finally {
      _accessTokenExpiryTimer?.cancel();
      _accessTokenExpiryTimer = null;
      _accessToken = null;
      _user = null;
      _accessTokenExpiresAt = null;
      _logoutOperation = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _accessTokenExpiryTimer?.cancel();
    super.dispose();
  }
}
