import '../../../../core/models/models.dart';

abstract class NotificationRepository {
  Future<List<AppNotification>> getNotifications({String? token});

  Future<bool> markAsRead({
    required String notificationId,
    String? token,
  });

  Future<bool> registerFcmToken({
    String? fcmToken,
    String? deviceType,
    String? userId,
    List<String>? topics,
    String? token,
  });

  Future<bool> sendNotification({
    required String receiverUuid,
    required String title,
    required String message,
    Map<String, dynamic>? additionalData,
    String? image,
    String? token,
  });

  Future<bool> sendTestNotification({String? token});
}
