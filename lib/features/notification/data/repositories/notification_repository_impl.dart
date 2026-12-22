import '../../../../core/models/models.dart';
import '../../domain/repositories/notification_repository.dart';
import '../datasources/notification_remote_data_source.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  final NotificationRemoteDataSource _remoteDataSource;

  NotificationRepositoryImpl({NotificationRemoteDataSource? remoteDataSource})
      : _remoteDataSource = remoteDataSource ?? NotificationRemoteDataSourceImpl();

  @override
  Future<List<AppNotification>> getNotifications({
    int page = 1,
    int limit = 20,
    bool? isRead,
    String? type,
    String? token,
  }) {
    return _remoteDataSource.getNotifications(
      page: page,
      limit: limit,
      isRead: isRead,
      type: type,
      token: token,
    );
  }

  @override
  Future<int> getUnreadCount({String? token}) {
    return _remoteDataSource.getUnreadCount(token: token);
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
  Future<bool> markAllAsRead({
    String? token,
  }) {
    return _remoteDataSource.markAllAsRead(
      token: token,
    );
  }

  @override
  Future<bool> deleteNotification({
    required String notificationId,
    String? token,
  }) {
    return _remoteDataSource.deleteNotification(
      notificationId: notificationId,
      token: token,
    );
  }

  @override
  Future<bool> registerFcmToken({
    required String fcmToken,
    String? token,
  }) {
    return _remoteDataSource.registerFcmToken(
      fcmToken: fcmToken,
      token: token,
    );
  }

  @override
  Future<bool> subscribeToFcmTopic({
    String? topic,
    String? userId,
    String? fcmToken,
    List<String>? fcmTokens,
    String? token,
  }) {
    return _remoteDataSource.subscribeToFcmTopic(
      topic: topic,
      userId: userId,
      fcmToken: fcmToken,
      fcmTokens: fcmTokens,
      token: token,
    );
  }

  @override
  Future<bool> unsubscribeFromFcmTopic({
    String? topic,
    String? userId,
    String? fcmToken,
    List<String>? fcmTokens,
    String? token,
  }) {
    return _remoteDataSource.unsubscribeFromFcmTopic(
      topic: topic,
      userId: userId,
      fcmToken: fcmToken,
      fcmTokens: fcmTokens,
      token: token,
    );
  }

  @override
  Future<bool> sendFcmNotification({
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
    return _remoteDataSource.sendFcmNotification(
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
