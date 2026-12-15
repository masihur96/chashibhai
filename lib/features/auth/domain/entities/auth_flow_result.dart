import 'user_entity.dart';

enum AuthFlowStatus {
  loginSuccess,
  registrationRequired,
  registrationSuccess,
}

class AuthFlowResult {
  final AuthFlowStatus status;
  final bool requiresRegistration;
  final UserEntity? user;
  final String? accessToken;
  final String? refreshToken;
  final String? phone;
  final String? message;

  const AuthFlowResult({
    required this.status,
    required this.requiresRegistration,
    this.user,
    this.accessToken,
    this.refreshToken,
    this.phone,
    this.message,
  });
}
