import '../repositories/notification_repository.dart';

class UnsubscribeFcmTopicUseCase {
  final NotificationRepository repository;

  UnsubscribeFcmTopicUseCase(this.repository);

  Future<bool> call({
    String? topic,
    String? userId,
    String? fcmToken,
    List<String>? fcmTokens,
    String? token,
  }) {
    return repository.unsubscribeFromFcmTopic(
      topic: topic,
      userId: userId,
      fcmToken: fcmToken,
      fcmTokens: fcmTokens,
      token: token,
    );
  }
}
