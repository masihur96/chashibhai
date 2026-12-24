/// Request payload for `POST /api/v1/notifications/fcm-token`.
///
/// If [token] is omitted or empty, the backend updates subscriptions for all
/// existing tokens of the user.
class RegisterFcmTokenRequestModel {
  final String? token;
  final String? deviceType;
  final String? userId;
  final List<String>? topics;

  const RegisterFcmTokenRequestModel({
    this.token,
    this.deviceType,
    this.userId,
    this.topics,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (token != null && token!.trim().isNotEmpty) 'token': token!.trim(),
      if (deviceType != null && deviceType!.trim().isNotEmpty)
        'deviceType': deviceType!.trim(),
      if (userId != null && userId!.trim().isNotEmpty) 'userId': userId!.trim(),
      if (topics != null) 'topics': topics,
    };
  }
}
