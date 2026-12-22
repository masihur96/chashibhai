import '../repositories/notification_repository.dart';

class SendFcmNotificationUseCase {
  final NotificationRepository repository;

  SendFcmNotificationUseCase(this.repository);

  Future<bool> call({
    required String title,
    required String body,
    String? topic,
    String? fcmToken,
    List<String>? fcmTokens,
    String? userId,
    String? imageUrl,
    Map<String, dynamic>? data,
    String? token,
  }) {
    return repository.sendFcmNotification(
      title: title,
      body: body,
      topic: topic,
      fcmToken: fcmToken,
      fcmTokens: fcmTokens,
      userId: userId,
      imageUrl: imageUrl,
      data: data,
      token: token,
    );
  }
}
