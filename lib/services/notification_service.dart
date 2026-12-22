import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/utils/storage_service.dart';
import '../features/notification/data/repositories/notification_repository_impl.dart';
import '../features/notification/domain/repositories/notification_repository.dart';
import '../firebase_options.dart';
import '../models/notification_model.dart';

/// Top-level background message handler required by Firebase Messaging.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  debugPrint('📩 [FCM Background] Message ID: ${message.messageId}');
}

class NotificationService extends ChangeNotifier {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static const String _androidChannelId = 'chashibhai_high_importance_channel';
  static const String _androidChannelName = 'ChashiBhai Notifications';
  static const String _androidChannelDesc =
      'Auction bids, negotiations, orders, and wallet alerts';

  static const String marketAlertsTopic = 'market-alerts';

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final NotificationRepository _repository = NotificationRepositoryImpl();

  final List<NotificationModel> _notifications = [];
  List<NotificationModel> get notifications => List.unmodifiable(_notifications);
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  bool _initialized = false;
  String? _fcmToken;
  String? get fcmToken => _fcmToken;
  String? _activeUserId;

  /// Optional callback invoked when a foreground FCM message arrives.
  void Function(RemoteMessage message)? onForegroundMessage;

  /// Optional callback invoked when the user taps a notification.
  void Function(Map<String, dynamic> data)? onNotificationTap;

  Future<void> initialize() async {
    if (_initialized) return;

    try {
      await _initLocalNotifications();
      await _initFirebaseMessaging();
      _initialized = true;
    } catch (e) {
      debugPrint('⚠️ [NotificationService] Initialization warning: $e');
    }
  }

  Future<void> _initLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/launcher_icon',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (details) {
        final payload = details.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final decoded = jsonDecode(payload);
          if (decoded is Map<String, dynamic>) {
            onNotificationTap?.call(decoded);
          }
        } catch (_) {}
      },
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          _androidChannelId,
          _androidChannelName,
          description: _androidChannelDesc,
          importance: Importance.high,
        ),
      );
      await androidPlugin.requestNotificationsPermission();
    }
  }

  Future<void> _initFirebaseMessaging() async {
    final messaging = FirebaseMessaging.instance;

    final settings = await messaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );
    debugPrint('🔔 [FCM] Permission status: ${settings.authorizationStatus}');

    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    messaging.onRegistered.listen((newToken) {
      _fcmToken = newToken;
      debugPrint('🔄 [FCM] Token registered/refreshed: $newToken');
      notifyListeners();
      _syncRefreshedTokenIfAuthenticated(newToken);
    });

    try {
      await messaging.register();
    } catch (e) {
      debugPrint('⚠️ [FCM] Failed to register token: $e');
    }

    // Foreground messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('📩 [FCM Foreground] ${message.notification?.title}');
      _recordRemoteMessage(message);
      _showLocalNotification(message);
      onForegroundMessage?.call(message);
    });

    // App opened from background via notification tap
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('📲 [FCM OpenedApp] ${message.data}');
      onNotificationTap?.call(message.data);
    });

    // App opened from terminated state via notification tap
    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      debugPrint('🚀 [FCM InitialMessage] ${initialMessage.data}');
      onNotificationTap?.call(initialMessage.data);
    }
  }

  void _recordRemoteMessage(RemoteMessage message) {
    final notification = NotificationModel(
      id: message.messageId ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: message.notification?.title ??
          message.data['title']?.toString() ??
          'Notification',
      body: message.notification?.body ??
          message.data['body']?.toString() ??
          '',
      timestamp: message.sentTime ?? DateTime.now(),
      isRead: false,
      type: message.data['type']?.toString(),
      data: message.data.isNotEmpty ? message.data : null,
    );
    addNotification(notification);
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    final title =
        message.notification?.title ?? message.data['title']?.toString();
    final body =
        message.notification?.body ?? message.data['body']?.toString();

    if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) {
      return;
    }

    const androidDetails = AndroidNotificationDetails(
      _androidChannelId,
      _androidChannelName,
      channelDescription: _androidChannelDesc,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/launcher_icon',
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    await _localNotifications.show(
      id: message.hashCode,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      ),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  void addNotification(NotificationModel notification) {
    _notifications.insert(0, notification);
    notifyListeners();
  }

  void markAsRead(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1) {
      _notifications[index] = _notifications[index].copyWith(isRead: true);
      notifyListeners();
    }
  }

  void markAllAsRead() {
    for (int i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
    notifyListeners();
  }

  Future<void> _syncRefreshedTokenIfAuthenticated(String token) async {
    try {
      final accessToken = await StorageService().getAccessToken();
      if (accessToken == null || accessToken.isEmpty) return;
      await _repository.registerFcmToken(fcmToken: token, token: accessToken);
      if (_activeUserId != null && _activeUserId!.isNotEmpty) {
        await _repository.subscribeToFcmTopic(
          topic: _activeUserId,
          userId: _activeUserId,
          fcmToken: token,
          token: accessToken,
        );
      }
      await _repository.subscribeToFcmTopic(
        topic: marketAlertsTopic,
        userId: _activeUserId,
        fcmToken: token,
        token: accessToken,
      );
    } catch (e) {
      debugPrint('⚠️ [FCM] Auto-sync refreshed token failed: $e');
    }
  }

  /// Registers the current FCM device token with the backend and subscribes
  /// to the user's personal topic (`userId`) and `market-alerts`.
  Future<void> syncFcmWithBackend({
    String? userId,
    String? authToken,
  }) async {
    if (userId != null && userId.isNotEmpty) {
      _activeUserId = userId;
    }
    try {
      if (_fcmToken == null || _fcmToken!.isEmpty) {
        try {
          await FirebaseMessaging.instance.register();
        } catch (e) {
          debugPrint('⚠️ [FCM] Could not fetch token during sync: $e');
        }
      }
      final token = _fcmToken;
      if (token != null && token.isNotEmpty) {
        await _repository.registerFcmToken(
          fcmToken: token,
          token: authToken,
        );
      }
      if (userId != null && userId.isNotEmpty) {
        await _repository.subscribeToFcmTopic(
          topic: userId,
          userId: userId,
          fcmToken: token,
          token: authToken,
        );
      }
      await _repository.subscribeToFcmTopic(
        topic: marketAlertsTopic,
        userId: userId,
        fcmToken: token,
        token: authToken,
      );
    } catch (e) {
      debugPrint('⚠️ [FCM] syncFcmWithBackend failed: $e');
    }
  }

  /// Unsubscribes the device from the user's personal topic on logout.
  Future<void> clearFcmOnLogout({
    String? userId,
    String? authToken,
  }) async {
    final targetUserId = userId ?? _activeUserId;
    _activeUserId = null;
    if (targetUserId == null || targetUserId.isEmpty) return;
    try {
      await _repository.unsubscribeFromFcmTopic(
        topic: targetUserId,
        userId: targetUserId,
        fcmToken: _fcmToken,
        token: authToken,
      );
    } catch (e) {
      debugPrint('⚠️ [FCM] clearFcmOnLogout failed: $e');
    }
  }

  /// Subscribes the current user/device to a Firebase topic (e.g. `group_<id>`).
  Future<bool> subscribeToTopic({
    required String topic,
    String? userId,
    String? authToken,
  }) async {
    try {
      return await _repository.subscribeToFcmTopic(
        topic: topic,
        userId: userId ?? _activeUserId,
        fcmToken: _fcmToken,
        token: authToken,
      );
    } catch (e) {
      debugPrint('⚠️ [FCM] subscribeToTopic($topic) failed: $e');
      return false;
    }
  }

  /// Unsubscribes the current user/device from a Firebase topic.
  Future<bool> unsubscribeFromTopic({
    required String topic,
    String? userId,
    String? authToken,
  }) async {
    try {
      return await _repository.unsubscribeFromFcmTopic(
        topic: topic,
        userId: userId ?? _activeUserId,
        fcmToken: _fcmToken,
        token: authToken,
      );
    } catch (e) {
      debugPrint('⚠️ [FCM] unsubscribeFromTopic($topic) failed: $e');
      return false;
    }
  }

  /// Fire-and-forget helper to dispatch a push notification via backend FCM send API.
  Future<bool> sendPushNotification({
    required String title,
    required String body,
    String? topic,
    String? fcmToken,
    List<String>? fcmTokens,
    String? userId,
    String? imageUrl,
    Map<String, dynamic>? data,
    String? authToken,
  }) async {
    try {
      return await _repository.sendFcmNotification(
        title: title,
        body: body,
        topic: topic,
        fcmToken: fcmToken,
        fcmTokens: fcmTokens,
        userId: userId,
        imageUrl: imageUrl,
        data: data,
        token: authToken,
      );
    } catch (e) {
      debugPrint('⚠️ [FCM] sendPushNotification failed: $e');
      return false;
    }
  }
}
