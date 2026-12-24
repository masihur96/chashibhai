import '../repositories/notification_repository.dart';

class RegisterFcmTokenUseCase {
  final NotificationRepository repository;

  RegisterFcmTokenUseCase(this.repository);

  Future<bool> call({
    String? fcmToken,
    String? deviceType,
    String? userId,
    List<String>? topics,
    String? token,
  }) {
    return repository.registerFcmToken(
      fcmToken: fcmToken,
      deviceType: deviceType,
      userId: userId,
      topics: topics,
      token: token,
    );
  }
}
