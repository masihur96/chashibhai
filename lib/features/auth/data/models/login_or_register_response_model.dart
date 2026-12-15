import '../../domain/entities/auth_flow_result.dart';
import 'user_model.dart';

class LoginOrRegisterResponseModel extends AuthFlowResult {
  const LoginOrRegisterResponseModel({
    required super.status,
    required super.requiresRegistration,
    super.user,
    super.accessToken,
    super.refreshToken,
    super.phone,
    super.message,
  });

  factory LoginOrRegisterResponseModel.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> dataMap =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;

    final rawStatus = (dataMap['status'] ?? json['status'] ?? '')
        .toString()
        .trim()
        .toUpperCase();
    final requiresRegFlag =
        dataMap['requiresRegistration'] == true ||
        json['requiresRegistration'] == true;

    if (rawStatus == 'REGISTRATION_REQUIRED' || requiresRegFlag) {
      return LoginOrRegisterResponseModel(
        status: AuthFlowStatus.registrationRequired,
        requiresRegistration: true,
        phone: (dataMap['phone'] ?? json['phone'])?.toString(),
        message: (dataMap['message'] ?? json['message'])?.toString(),
      );
    }

    final parsedUser = UserModel.fromJson(json);
    final isRegSuccess = rawStatus == 'REGISTRATION_SUCCESS';

    return LoginOrRegisterResponseModel(
      status: isRegSuccess
          ? AuthFlowStatus.registrationSuccess
          : AuthFlowStatus.loginSuccess,
      requiresRegistration: false,
      user: parsedUser,
      accessToken: parsedUser.token,
      refreshToken: parsedUser.refreshToken,
      phone: parsedUser.phone,
      message: (dataMap['message'] ?? json['message'])?.toString(),
    );
  }
}
