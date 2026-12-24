import '../../../../core/models/models.dart';
import '../repositories/notification_repository.dart';

class GetNotificationsUseCase {
  final NotificationRepository repository;

  GetNotificationsUseCase(this.repository);

  Future<List<AppNotification>> call({String? token}) {
    return repository.getNotifications(token: token);
  }
}
