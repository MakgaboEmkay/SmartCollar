class RegistrationRequest {
  const RegistrationRequest({
    required this.email,
    required this.password,
    required this.fullName,
    this.phoneNumber,
  });

  final String email;
  final String password;
  final String fullName;
  final String? phoneNumber;

  Map<String, Object?> toJson() => {
    'email': email,
    'password': password,
    'fullName': fullName,
    'phoneNumber': phoneNumber,
  };
}

class LoginRequest {
  const LoginRequest({required this.email, required this.password});

  final String email;
  final String password;

  Map<String, Object?> toJson() => {'email': email, 'password': password};
}

class UserProfileResponse {
  const UserProfileResponse({
    required this.id,
    required this.email,
    required this.fullName,
    required this.phoneNumber,
  });

  final int id;
  final String email;
  final String fullName;
  final String? phoneNumber;

  factory UserProfileResponse.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final email = json['email'];
    final fullName = json['fullName'];
    final phoneNumber = json['phoneNumber'];

    if (id is! num ||
        email is! String ||
        fullName is! String ||
        (phoneNumber != null && phoneNumber is! String)) {
      throw const FormatException('Invalid user profile response');
    }

    return UserProfileResponse(
      id: id.toInt(),
      email: email,
      fullName: fullName,
      phoneNumber: phoneNumber as String?,
    );
  }
}

class RegistrationResponse {
  const RegistrationResponse({required this.user});

  final UserProfileResponse user;

  factory RegistrationResponse.fromJson(Map<String, dynamic> json) =>
      RegistrationResponse(user: UserProfileResponse.fromJson(json));
}

class LoginResponse {
  const LoginResponse({
    required this.accessToken,
    required this.tokenType,
    required this.expiresIn,
    required this.user,
  });

  final String accessToken;
  final String tokenType;
  final int expiresIn;
  final UserProfileResponse user;

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    final accessToken = json['accessToken'];
    final tokenType = json['tokenType'];
    final expiresIn = json['expiresIn'];
    final user = json['user'];

    if (accessToken is! String ||
        accessToken.isEmpty ||
        tokenType is! String ||
        tokenType.toLowerCase() != 'bearer' ||
        expiresIn is! num ||
        expiresIn <= 0 ||
        user is! Map<String, dynamic>) {
      throw const FormatException('Invalid login response');
    }

    return LoginResponse(
      accessToken: accessToken,
      tokenType: tokenType,
      expiresIn: expiresIn.toInt(),
      user: UserProfileResponse.fromJson(user),
    );
  }
}

class OtpChallengeResponse {
  const OtpChallengeResponse({
    required this.challengeId,
    required this.expiresInSeconds,
    required this.resendAfterSeconds,
  });

  final String challengeId;
  final int expiresInSeconds;
  final int resendAfterSeconds;

  factory OtpChallengeResponse.fromJson(Map<String, dynamic> json) {
    final challengeId = json['challengeId'];
    final expiresInSeconds = json['expiresInSeconds'];
    final resendAfterSeconds = json['resendAfterSeconds'];
    if (challengeId is! String ||
        challengeId.isEmpty ||
        expiresInSeconds is! num ||
        expiresInSeconds < 0 ||
        resendAfterSeconds is! num ||
        resendAfterSeconds < 0) {
      throw const FormatException('Invalid OTP challenge response');
    }
    return OtpChallengeResponse(
      challengeId: challengeId,
      expiresInSeconds: expiresInSeconds.toInt(),
      resendAfterSeconds: resendAfterSeconds.toInt(),
    );
  }
}

class PasswordResetVerificationResponse {
  const PasswordResetVerificationResponse({
    required this.challengeId,
    required this.resetToken,
    required this.expiresInSeconds,
  });

  final String challengeId;
  final String resetToken;
  final int expiresInSeconds;

  factory PasswordResetVerificationResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    final challengeId = json['challengeId'];
    final resetToken = json['resetToken'];
    final expiresInSeconds = json['expiresInSeconds'];
    if (challengeId is! String ||
        challengeId.isEmpty ||
        resetToken is! String ||
        resetToken.isEmpty ||
        expiresInSeconds is! num ||
        expiresInSeconds <= 0) {
      throw const FormatException('Invalid password reset response');
    }
    return PasswordResetVerificationResponse(
      challengeId: challengeId,
      resetToken: resetToken,
      expiresInSeconds: expiresInSeconds.toInt(),
    );
  }
}

class ApiProblem {
  const ApiProblem({
    required this.type,
    required this.title,
    required this.status,
    required this.detail,
    required this.errors,
  });

  final String? type;
  final String? title;
  final int? status;
  final String? detail;
  final List<String> errors;

  factory ApiProblem.fromJson(Map<String, dynamic> json) {
    final rawErrors = json['errors'];
    return ApiProblem(
      type: json['type'] is String ? json['type'] as String : null,
      title: json['title'] is String ? json['title'] as String : null,
      status: json['status'] is num ? (json['status'] as num).toInt() : null,
      detail: json['detail'] is String ? json['detail'] as String : null,
      errors: rawErrors is List
          ? rawErrors.whereType<String>().toList(growable: false)
          : const [],
    );
  }
}
