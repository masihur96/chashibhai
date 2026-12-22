import '../../../../core/models/models.dart';

abstract class NotificationRepository {
  Future<List<AppNotification>> getNotifications({
    int page = 1,
    int limit = 20,
    bool? isRead,
    String? type,
    String? token,
  });

  Future<int> getUnreadCount({
    String? token,
  });

  Future<bool> markAsRead({
    required String notificationId,
    String? token,
  });

  Future<bool> markAllAsRead({
    String? token,
  });

  Future<bool> deleteNotification({
    required String notificationId,
    String? token,
  });

  Future<bool> registerFcmToken({
    required String fcmToken,
    String? token,
  });

  Future<bool> subscribeToFcmTopic({
    String? topic,
    String? userId,
    String? fcmToken,
    List<String>? fcmTokens,
    String? token,
  });

  Future<bool> unsubscribeFromFcmTopic({
    String? topic,
    String? userId,
    String? fcmToken,
    List<String>? fcmTokens,
    String? token,
  });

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
  });
}
