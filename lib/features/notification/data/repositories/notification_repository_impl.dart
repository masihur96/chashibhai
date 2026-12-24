import '../../../../core/models/models.dart';
import '../../domain/repositories/notification_repository.dart';
import '../datasources/notification_remote_data_source.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  final NotificationRemoteDataSource _remoteDataSource;

  NotificationRepositoryImpl({NotificationRemoteDataSource? remoteDataSource})
      : _remoteDataSource =
            remoteDataSource ?? NotificationRemoteDataSourceImpl();

  @override
  Future<List<AppNotification>> getNotifications({String? token}) {
    return _remoteDataSource.getNotifications(token: token);
  }

  @override
  Future<bool> markAsRead({
    required String notificationId,
    String? token,
  }) {
    return _remoteDataSource.markAsRead(
      notificationId: notificationId,
      token: token,
    );
  }

  @override
  Future<bool> registerFcmToken({
    String? fcmToken,
    String? deviceType,
    String? userId,
    List<String>? topics,
    String? token,
  }) {
    return _remoteDataSource.registerFcmToken(
      fcmToken: fcmToken,
      deviceType: deviceType,
      userId: userId,
      topics: topics,
      token: token,
    );
  }

  @override
  Future<bool> sendNotification({
    required String receiverUuid,
    required String title,
    required String message,
    Map<String, dynamic>? additionalData,
    String? image,
    String? token,
  }) {
    return _remoteDataSource.sendNotification(
      receiverUuid: receiverUuid,
      title: title,
      message: message,
      additionalData: additionalData,
      image: image,
      token: token,
    );
  }

  @override
  Future<bool> sendTestNotification({String? token}) {
    return _remoteDataSource.sendTestNotification(token: token);
  }
}
