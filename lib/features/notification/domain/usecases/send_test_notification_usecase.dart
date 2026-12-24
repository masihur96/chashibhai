import '../repositories/notification_repository.dart';

class SendTestNotificationUseCase {
  final NotificationRepository repository;

  SendTestNotificationUseCase(this.repository);

  Future<bool> call({String? token}) {
    return repository.sendTestNotification(token: token);
  }
}
