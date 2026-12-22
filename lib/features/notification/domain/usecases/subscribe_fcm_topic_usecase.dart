import '../repositories/notification_repository.dart';

class SubscribeFcmTopicUseCase {
  final NotificationRepository repository;

  SubscribeFcmTopicUseCase(this.repository);

  Future<bool> call({
    String? topic,
    String? userId,
    String? fcmToken,
    List<String>? fcmTokens,
    String? token,
  }) {
    return repository.subscribeToFcmTopic(
      topic: topic,
      userId: userId,
      fcmToken: fcmToken,
      fcmTokens: fcmTokens,
      token: token,
    );
  }
}
