import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/models/models.dart';
import '../core/utils/storage_service.dart';
import '../features/notification/data/datasources/notification_remote_data_source.dart';
import '../features/notification/data/repositories/notification_repository_impl.dart';
import '../features/notification/domain/repositories/notification_repository.dart';
import '../firebase_options.dart';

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
  static const String riceBidsTopic = 'rice-bids';
  static const List<String> defaultTopics = <String>[
    marketAlertsTopic,
    riceBidsTopic,
  ];

  static const String pushEnabledStorageKey = 'push_notifications_enabled';
  static const String subscribedTopicsStorageKey = 'fcm_subscribed_topics';

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  NotificationRepository _repository = NotificationRepositoryImpl();

  final StreamController<AppNotification> _foregroundNotificationController =
      StreamController<AppNotification>.broadcast();

  Stream<AppNotification> get onForegroundAppNotification =>
      _foregroundNotificationController.stream;

  final List<AppNotification> _recentNotifications = [];
  List<AppNotification> get notifications =>
      List.unmodifiable(_recentNotifications);
  int get unreadCount => _recentNotifications.where((n) => !n.isRead).length;

  bool _initialized = false;
  bool _notificationsEnabled = true;
  bool get notificationsEnabled => _notificationsEnabled;

  String? _fcmToken;
  String? get fcmToken => _fcmToken;

  String? _activeUserId;
  final Set<String> _subscribedTopics = Set<String>.from(defaultTopics);
  Set<String> get subscribedTopics => Set.unmodifiable(_subscribedTopics);

  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _onMessageSubscription;
  StreamSubscription<RemoteMessage>? _onMessageOpenedAppSubscription;
  Map<String, dynamic>? _pendingTapData;

  /// Optional callback invoked when a foreground FCM message arrives.
  void Function(RemoteMessage message)? onForegroundMessage;

  /// Optional callback invoked when the user taps a notification.
  void Function(Map<String, dynamic> data)? onNotificationTap;

  /// Optional callback invoked when the user logs out so providers can clear state.
  VoidCallback? onSessionCleared;

  @visibleForTesting
  void setRepositoryForTesting(NotificationRepository repository) {
    _repository = repository;
  }

  String get deviceType => NotificationRemoteDataSourceImpl.resolveDeviceType();

  Future<void> initialize() async {
    if (_initialized) return;

    await _loadSavedPreferences();
    try {
      await _initLocalNotifications();
      await _initFirebaseMessaging();
      _initialized = true;
    } catch (e) {
      debugPrint('⚠️ [NotificationService] Initialization warning: $e');
    }
  }

  Future<void> _loadSavedPreferences() async {
    try {
      final enabled =
          await StorageService().getBool(pushEnabledStorageKey);
      if (enabled != null) {
        _notificationsEnabled = enabled;
      }
      final topicsRaw =
          await StorageService().getString(subscribedTopicsStorageKey);
      if (topicsRaw != null && topicsRaw.trim().isNotEmpty) {
        final decoded = jsonDecode(topicsRaw);
        if (decoded is List) {
          _subscribedTopics
            ..clear()
            ..addAll(
              decoded
                  .map((e) => e.toString().trim())
                  .where((e) => e.isNotEmpty),
            );
        }
      }
    } catch (_) {}
  }

  Future<void> _saveSubscribedTopics() async {
    try {
      await StorageService().setString(
        subscribedTopicsStorageKey,
        jsonEncode(_subscribedTopics.toList()),
      );
    } catch (_) {}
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
      initSettings,
      onDidReceiveNotificationResponse: (details) {
        final payload = details.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final decoded = jsonDecode(payload);
          if (decoded is Map) {
            _dispatchTap(Map<String, dynamic>.from(decoded));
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
    if (Firebase.apps.isEmpty) return;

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

    // firebase_messaging 17.x uses getToken()/onTokenRefresh for standard FCM
    // registration tokens unless FID installation-ID mode is explicitly enabled.
    // ignore: deprecated_member_use
    _tokenRefreshSubscription ??= messaging.onTokenRefresh.listen((newToken) {
      if (newToken.isEmpty) return;
      _fcmToken = newToken;
      debugPrint('🔄 [FCM] Token refreshed');
      notifyListeners();
      _syncRefreshedTokenIfAuthenticated(newToken);
    });

    await _refreshFcmTokenFromFirebase();

    _onMessageSubscription ??=
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('📩 [FCM Foreground] ${message.notification?.title ?? message.data['title']}');
      final appNotif = _remoteMessageToAppNotification(message);
      addNotification(appNotif);
      _foregroundNotificationController.add(appNotif);
      if (_notificationsEnabled) {
        _showLocalNotification(message, appNotif);
      }
      onForegroundMessage?.call(message);
    });

    _onMessageOpenedAppSubscription ??=
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('📲 [FCM OpenedApp] ${message.data}');
      _dispatchTap(_extractTapPayload(message));
    });

    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      debugPrint('🚀 [FCM InitialMessage] ${initialMessage.data}');
      _dispatchTap(_extractTapPayload(initialMessage));
    }
  }

  Future<String?> _refreshFcmTokenFromFirebase() async {
    if (Firebase.apps.isEmpty) return _fcmToken;
    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        _fcmToken = token;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('⚠️ [FCM] Failed to get FCM registration token: $e');
    }
    return _fcmToken;
  }

  Map<String, dynamic> _extractTapPayload(RemoteMessage message) {
    final payload = <String, dynamic>{...message.data};
    if (message.messageId != null && !payload.containsKey('notificationId')) {
      payload['notificationId'] = message.messageId;
    }
    return payload;
  }

  void _dispatchTap(Map<String, dynamic> data) {
    if (data.isEmpty) return;
    if (onNotificationTap != null) {
      onNotificationTap!(data);
    } else {
      _pendingTapData = data;
    }
  }

  /// Delivers any pending notification tap captured during app launch once UI navigation is ready.
  void consumePendingNotificationTap() {
    final pending = _pendingTapData;
    if (pending != null && onNotificationTap != null) {
      _pendingTapData = null;
      onNotificationTap!(pending);
    }
  }

  AppNotification _remoteMessageToAppNotification(RemoteMessage message) {
    final data = Map<String, dynamic>.from(message.data);
    final title = message.notification?.title ??
        data['title']?.toString() ??
        'Notification';
    final body = message.notification?.body ??
        data['message']?.toString() ??
        data['body']?.toString() ??
        '';
    final imageUrl = message.notification?.android?.imageUrl ??
        message.notification?.apple?.imageUrl ??
        data['image']?.toString() ??
        data['imageUrl']?.toString();

    return AppNotification.fromJson({
      'id': message.messageId ??
          data['notificationId']?.toString() ??
          'fcm_${DateTime.now().millisecondsSinceEpoch}',
      'title': title,
      'message': body,
      'type': data['type']?.toString() ?? 'alert',
      'isRead': false,
      'metadata': data,
      if (imageUrl != null && imageUrl.isNotEmpty) 'image': imageUrl,
      'createdAt': (message.sentTime ?? DateTime.now()).toIso8601String(),
    });
  }

  Future<void> _showLocalNotification(
    RemoteMessage message,
    AppNotification parsed,
  ) async {
    final title = parsed.title;
    final body = parsed.message;

    if (title.isEmpty && body.isEmpty) {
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

    final tapPayload = _extractTapPayload(message);
    await _localNotifications.show(
      message.hashCode,
      title,
      body,
      const NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      ),
      payload: tapPayload.isNotEmpty ? jsonEncode(tapPayload) : null,
    );
  }

  void addNotification(AppNotification notification) {
    _recentNotifications.removeWhere((n) => n.id == notification.id);
    _recentNotifications.insert(0, notification);
    notifyListeners();
  }

  void markAsRead(String id) {
    final index = _recentNotifications.indexWhere((n) => n.id == id);
    if (index != -1) {
      _recentNotifications[index] =
          _recentNotifications[index].copyWith(isRead: true);
      notifyListeners();
    }
  }

  void markAllAsRead() {
    for (int i = 0; i < _recentNotifications.length; i++) {
      _recentNotifications[i] = _recentNotifications[i].copyWith(isRead: true);
    }
    notifyListeners();
  }

  Future<void> _syncRefreshedTokenIfAuthenticated(String fcmToken) async {
    try {
      final accessToken = await StorageService().getAccessToken();
      if (accessToken == null || accessToken.isEmpty) return;
      await syncFcmWithBackend(
        userId: _activeUserId,
        authToken: accessToken,
      );
    } catch (e) {
      debugPrint('⚠️ [FCM] Auto-sync refreshed token failed: $e');
    }
  }

  bool _isValidFcmTopicName(String topic) =>
      RegExp(r'^[a-zA-Z0-9-_.~%]{1,900}$').hasMatch(topic);

  Future<void> _syncNativeTopics(List<String> topics) async {
    if (kIsWeb || Firebase.apps.isEmpty) return;
    final platform = defaultTargetPlatform;
    if (platform != TargetPlatform.android &&
        platform != TargetPlatform.iOS &&
        platform != TargetPlatform.macOS) {
      return;
    }
    for (final topic in topics) {
      if (!_isValidFcmTopicName(topic)) continue;
      try {
        await FirebaseMessaging.instance.subscribeToTopic(topic);
      } catch (_) {}
    }
  }

  /// Registers the FCM token (if available) and subscribes the user to relevant
  /// topics via `POST /api/v1/notifications/fcm-token`.
  ///
  /// When no FCM token is available on the device, calling the endpoint without
  /// `token` updates topic subscriptions for all existing tokens of the user.
  Future<bool> syncFcmWithBackend({
    String? userId,
    UserRole? role,
    String? district,
    List<String>? extraTopics,
    String? authToken,
  }) async {
    if (userId != null && userId.trim().isNotEmpty) {
      _activeUserId = userId.trim();
    }

    if (_fcmToken == null || _fcmToken!.isEmpty) {
      await _refreshFcmTokenFromFirebase();
    }

    final topicsToSync = _notificationsEnabled
        ? <String>{
            ..._subscribedTopics,
            if (extraTopics != null)
              ...extraTopics.map((t) => t.trim()).where((t) => t.isNotEmpty),
          }.toList()
        : <String>[];

    try {
      if (topicsToSync.isNotEmpty) {
        await _syncNativeTopics(topicsToSync);
      }

      return await _repository.registerFcmToken(
        fcmToken: _fcmToken,
        deviceType: deviceType,
        userId: _activeUserId,
        topics: topicsToSync,
        token: authToken,
      );
    } catch (e) {
      debugPrint('⚠️ [FCM] syncFcmWithBackend failed: $e');
      return false;
    }
  }

  /// Updates push notification opt-in preference and syncs topic subscriptions.
  Future<bool> setNotificationsEnabled(
    bool enabled, {
    String? userId,
    String? authToken,
  }) async {
    _notificationsEnabled = enabled;
    await StorageService().setBool(pushEnabledStorageKey, enabled);
    notifyListeners();

    if (userId != null && userId.trim().isNotEmpty) {
      _activeUserId = userId.trim();
    }
    if (_activeUserId == null || _activeUserId!.isEmpty) {
      return true;
    }
    return syncFcmWithBackend(userId: _activeUserId, authToken: authToken);
  }

  /// Updates subscribed topic preferences and syncs with `POST /api/v1/notifications/fcm-token`.
  Future<bool> updateTopicSubscriptions(
    List<String> topics, {
    String? userId,
    String? authToken,
  }) async {
    _subscribedTopics
      ..clear()
      ..addAll(topics.map((t) => t.trim()).where((t) => t.isNotEmpty));
    await _saveSubscribedTopics();
    notifyListeners();
    return syncFcmWithBackend(userId: userId, authToken: authToken);
  }

  /// Clears active user session state on logout and unsubscribes native topics.
  Future<void> clearFcmOnLogout({
    String? userId,
    String? authToken,
  }) async {
    final targetUserId = userId ?? _activeUserId;
    final groupTopics =
        _subscribedTopics.where((t) => t.startsWith('group_')).toList();

    if (!kIsWeb && Firebase.apps.isNotEmpty) {
      for (final topic in <String>[
        if (targetUserId != null && targetUserId.isNotEmpty) targetUserId,
        ...groupTopics,
      ]) {
        if (_isValidFcmTopicName(topic)) {
          try {
            await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
          } catch (_) {}
        }
      }
    }

    _activeUserId = null;
    _subscribedTopics
      ..clear()
      ..addAll(defaultTopics);
    _recentNotifications.clear();
    await _saveSubscribedTopics();
    notifyListeners();
    onSessionCleared?.call();
  }

  /// Subscribes the current user/device to a topic via `POST /api/v1/notifications/fcm-token`.
  Future<bool> subscribeToTopic({
    required String topic,
    String? userId,
    String? authToken,
  }) async {
    final cleanTopic = topic.trim();
    if (cleanTopic.isEmpty) return false;
    _subscribedTopics.add(cleanTopic);
    await _saveSubscribedTopics();
    notifyListeners();

    if (!kIsWeb &&
        Firebase.apps.isNotEmpty &&
        _isValidFcmTopicName(cleanTopic)) {
      try {
        await FirebaseMessaging.instance.subscribeToTopic(cleanTopic);
      } catch (_) {}
    }

    if ((userId ?? _activeUserId)?.isNotEmpty != true &&
        (_fcmToken == null || _fcmToken!.isEmpty)) {
      return false;
    }

    return syncFcmWithBackend(
      userId: userId ?? _activeUserId,
      authToken: authToken,
    );
  }

  /// Unsubscribes the current user/device from a topic and updates `POST /api/v1/notifications/fcm-token`.
  Future<bool> unsubscribeFromTopic({
    required String topic,
    String? userId,
    String? authToken,
  }) async {
    final cleanTopic = topic.trim();
    if (cleanTopic.isEmpty) return false;
    _subscribedTopics.remove(cleanTopic);
    await _saveSubscribedTopics();
    notifyListeners();

    if (!kIsWeb &&
        Firebase.apps.isEmpty == false &&
        _isValidFcmTopicName(cleanTopic)) {
      try {
        await FirebaseMessaging.instance.unsubscribeFromTopic(cleanTopic);
      } catch (_) {}
    }

    if ((userId ?? _activeUserId)?.isNotEmpty != true &&
        (_fcmToken == null || _fcmToken!.isEmpty)) {
      return false;
    }

    return syncFcmWithBackend(
      userId: userId ?? _activeUserId,
      authToken: authToken,
    );
  }

  /// Dispatches a push notification via `POST /api/v1/notifications/send`.
  Future<bool> sendPushNotification({
    required String title,
    String? body,
    String? message,
    String? receiverUuid,
    String? topic,
    String? userId,
    String? imageUrl,
    Map<String, dynamic>? data,
    Map<String, dynamic>? additionalData,
    String? authToken,
  }) async {
    final target = (receiverUuid ?? topic ?? userId)?.trim();
    if (target == null || target.isEmpty) {
      debugPrint('⚠️ [FCM] sendPushNotification skipped: missing receiver_uuid/topic/userId');
      return false;
    }
    final text = (message ?? body ?? '').trim();
    final mergedData = _enrichAdditionalData(additionalData ?? data);

    try {
      return await _repository.sendNotification(
        receiverUuid: target,
        title: title,
        message: text,
        additionalData: mergedData,
        image: imageUrl,
        token: authToken,
      );
    } catch (e) {
      debugPrint('⚠️ [FCM] sendPushNotification failed: $e');
      return false;
    }
  }

  /// Triggers a public test notification via `POST /api/v1/notifications/send-test`.
  Future<bool> sendTestNotification({String? authToken}) async {
    try {
      return await _repository.sendTestNotification(token: authToken);
    } catch (e) {
      debugPrint('⚠️ [FCM] sendTestNotification failed: $e');
      return false;
    }
  }

  Map<String, dynamic>? _enrichAdditionalData(Map<String, dynamic>? source) {
    if (source == null || source.isEmpty) return null;
    final enriched = Map<String, dynamic>.from(source);
    if (!enriched.containsKey('path')) {
      if (enriched['orderId'] != null) {
        enriched['path'] = '/orders';
        enriched['uuid'] ??= enriched['orderId'];
      } else if (enriched['negotiationId'] != null) {
        enriched['path'] = '/negotiations';
        enriched['uuid'] ??= enriched['negotiationId'];
      } else if (enriched['demandId'] != null) {
        enriched['path'] = '/demands';
        enriched['uuid'] ??= enriched['demandId'];
      } else if (enriched['groupId'] != null) {
        enriched['path'] = '/groups';
        enriched['uuid'] ??= enriched['groupId'];
      } else if (enriched['productId'] != null) {
        enriched['path'] = '/products';
        enriched['uuid'] ??= enriched['productId'];
      } else if (enriched['type'] == 'wallet_recharge') {
        enriched['path'] = '/wallet';
      } else {
        enriched['path'] = '/home';
      }
    }
    return enriched;
  }

  @override
  void dispose() {
    _tokenRefreshSubscription?.cancel();
    _onMessageSubscription?.cancel();
    _onMessageOpenedAppSubscription?.cancel();
    _foregroundNotificationController.close();
    super.dispose();
  }
}
