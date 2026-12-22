import '../repositories/notification_repository.dart';

class RegisterFcmTokenUseCase {
  final NotificationRepository repository;

  RegisterFcmTokenUseCase(this.repository);

  Future<bool> call({
    required String fcmToken,
    String? token,
  }) {
    return repository.registerFcmToken(
      fcmToken: fcmToken,
      token: token,
    );
  }
}
