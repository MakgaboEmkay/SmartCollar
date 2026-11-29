import 'package:flutter/foundation.dart';

import '../data/auth_api_client.dart';
import '../data/auth_models.dart';

class AuthSession extends ChangeNotifier {
  AuthSession(this._authGateway);

  final AuthGateway _authGateway;
  String? _accessToken;
  UserProfileResponse? _user;

  UserProfileResponse? get user => _user;
  bool get isAuthenticated => _accessToken != null && _user != null;

  Future<RegistrationResponse> register(RegistrationRequest request) async {
    return _authGateway.register(request);
  }

  Future<UserProfileResponse> login(LoginRequest request) async {
    final response = await _authGateway.login(request);
    _accessToken = response.accessToken;
    _user = response.user;
    notifyListeners();
    return response.user;
  }

  void logout() {
    _accessToken = null;
    _user = null;
    notifyListeners();
  }
}
