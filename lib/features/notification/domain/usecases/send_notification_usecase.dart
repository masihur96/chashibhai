import '../repositories/notification_repository.dart';

class SendNotificationUseCase {
  final NotificationRepository repository;

  SendNotificationUseCase(this.repository);

  Future<bool> call({
    required String receiverUuid,
    required String title,
    required String message,
    Map<String, dynamic>? additionalData,
    String? image,
    String? token,
  }) {
    return repository.sendNotification(
      receiverUuid: receiverUuid,
      title: title,
      message: message,
      additionalData: additionalData,
      image: image,
      token: token,
    );
  }
}
