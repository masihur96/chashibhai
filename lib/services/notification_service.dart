import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

const String _kAndroidChannelId = 'chashibhai_high_importance_channel';
const String _kAndroidChannelName = 'ChashiBhai Notifications';
const String _kAndroidChannelDesc =
    'Auction bids, negotiations, orders, and wallet alerts';

/// Top-level background message handler required by Firebase Messaging.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  debugPrint('📩 [FCM Background] Message ID: ${message.messageId}');

  // When a `notification` block is present, Android/iOS display it in the
  // system tray automatically. Only synthesize a local notification for
  // data-only pushes that still carry displayable title/body fields.
  if (message.notification != null || message.data.isEmpty) {
    return;
  }

  final title = message.data['title']?.toString().trim() ?? '';
  final body = (message.data['message'] ?? message.data['body'])
          ?.toString()
          .trim() ??
      '';
  if (title.isEmpty && body.isEmpty) {
    return;
  }

  try {
    final localNotifications = FlutterLocalNotificationsPlugin();
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/launcher_icon'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      macOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await localNotifications.initialize(initSettings);

    final androidPlugin = localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          _kAndroidChannelId,
          _kAndroidChannelName,
          description: _kAndroidChannelDesc,
          importance: Importance.high,
        ),
      );
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _kAndroidChannelId,
        _kAndroidChannelName,
        channelDescription: _kAndroidChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/launcher_icon',
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    final payload = <String, dynamic>{
      ...message.data,
      if (message.messageId != null &&
          !message.data.containsKey('notificationId'))
        'notificationId': message.messageId,
    };

    final notifId =
        (message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch) &
            0x7fffffff;

    await localNotifications.show(
      notifId,
      title,
      body,
      details,
      payload: payload.isNotEmpty ? jsonEncode(payload) : null,
    );
  } catch (e) {
    debugPrint('⚠️ [FCM Background] Data-only notification display error: $e');
  }
}

class NotificationService extends ChangeNotifier {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static const String _androidChannelId = _kAndroidChannelId;
  static const String _androidChannelName = _kAndroidChannelName;
  static const String _androidChannelDesc = _kAndroidChannelDesc;

  static const String allUsersTopic = 'all';
  static const String testTopic = 'test';
  static const String marketAlertsTopic = 'market-alerts';
  static const String riceBidsTopic = 'rice-bids';
  static const List<String> defaultTopics = <String>[
    marketAlertsTopic,
    riceBidsTopic,
  ];

  static const String pushEnabledStorageKey = 'push_notifications_enabled';
  static const String subscribedTopicsStorageKey = 'fcm_subscribed_topics';
  static final RegExp _validFcmTopicRegex = RegExp(r'^[a-zA-Z0-9-_.~%]{1,900}$');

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
  String? _activeRoleTopic;
  String? _activeDistrictTopic;
  bool _testTopicRequested = false;

  final Set<String> _subscribedTopics = Set<String>.from(defaultTopics);
  Set<String> get subscribedTopics => Set.unmodifiable(_subscribedTopics);

  final Set<String> _confirmedNativeTopics = <String>{};
  Future<void> _nativeSyncTail = Future<void>.value();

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
  Future<void> Function(String topic)? nativeSubscribeOverride;

  @visibleForTesting
  Future<void> Function(String topic)? nativeUnsubscribeOverride;

  @visibleForTesting
  void setRepositoryForTesting(NotificationRepository repository) {
    _repository = repository;
  }

  @visibleForTesting
  Set<String> get effectiveNativeTopics =>
      Set.unmodifiable(_buildEffectiveNativeTopics());

  @visibleForTesting
  void resetStateForTesting() {
    _initialized = false;
    _notificationsEnabled = true;
    _fcmToken = null;
    _activeUserId = null;
    _activeRoleTopic = null;
    _activeDistrictTopic = null;
    _testTopicRequested = false;
    _subscribedTopics
      ..clear()
      ..addAll(defaultTopics);
    _confirmedNativeTopics.clear();
    _recentNotifications.clear();
    _pendingTapData = null;
    nativeSubscribeOverride = null;
    nativeUnsubscribeOverride = null;
  }

  String get deviceType => NotificationRemoteDataSourceImpl.resolveDeviceType();

  /// Normalizes a role or district segment to match backend FCM topic naming.
  static String formatTopicSegment(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\-_.~%]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  bool get _canUseNativeMessaging {
    if (nativeSubscribeOverride != null || nativeUnsubscribeOverride != null) {
      return true;
    }
    if (kIsWeb || Firebase.apps.isEmpty) return false;
    final platform = defaultTargetPlatform;
    return platform == TargetPlatform.android ||
        platform == TargetPlatform.iOS ||
        platform == TargetPlatform.macOS;
  }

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
      final enabled = await StorageService().getBool(pushEnabledStorageKey);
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
      if (Firebase.apps.isEmpty) {
        await androidPlugin.requestNotificationsPermission();
      }
    }
  }

  Future<void> _initFirebaseMessaging() async {
    if (Firebase.apps.isEmpty) return;

    final messaging = FirebaseMessaging.instance;

    try {
      await messaging.setAutoInitEnabled(true);
    } catch (_) {}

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
      _confirmedNativeTopics.clear();
      debugPrint('🔄 [FCM] Token refreshed');
      notifyListeners();
      _syncNativeTopicSet(_buildEffectiveNativeTopics()).ignore();
      _syncRefreshedTokenIfAuthenticated(newToken);
    });

    _refreshFcmTokenFromFirebase().then((_) {
      return _syncNativeTopicSet(_buildEffectiveNativeTopics());
    }).ignore();

    _onMessageSubscription ??=
        FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      debugPrint(
        '📩 [FCM Foreground] ${message.notification?.title ?? message.data['title']}',
      );
      final appNotif = _remoteMessageToAppNotification(message);
      addNotification(appNotif);
      _foregroundNotificationController.add(appNotif);
      if (_notificationsEnabled) {
        await _showLocalNotification(message, appNotif);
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
      final token = await FirebaseMessaging.instance
          // ignore: deprecated_member_use
          .getToken()
          .timeout(const Duration(seconds: 15));
      if (token != null && token.isNotEmpty) {
        _fcmToken = token;
        final preview = token.length > 12 ? '${token.substring(0, 12)}...' : token;
        debugPrint('🔑 [FCM] Token acquired ($preview)');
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

  Future<Uint8List?> _tryDownloadImageBytes(String? imageUrl) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    final trimmed = imageUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final request = await client.getUrl(uri).timeout(const Duration(seconds: 3));
      final response = await request.close().timeout(const Duration(seconds: 3));
      if (response.statusCode != HttpStatus.ok) return null;

      final contentType = response.headers.contentType?.mimeType.toLowerCase();
      if (contentType != null && !contentType.startsWith('image/')) {
        return null;
      }

      const maxBytes = 5 * 1024 * 1024;
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 3))) {
        if (builder.length + chunk.length > maxBytes) {
          return null;
        }
        builder.add(chunk);
      }
      final bytes = builder.takeBytes();
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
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

    try {
      final imageBytes = await _tryDownloadImageBytes(parsed.imageUrl);
      final bigPictureStyle = imageBytes != null
          ? BigPictureStyleInformation(
              ByteArrayAndroidBitmap(imageBytes),
              contentTitle: title,
              summaryText: body,
            )
          : null;

      final androidDetails = AndroidNotificationDetails(
        _androidChannelId,
        _androidChannelName,
        channelDescription: _androidChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/launcher_icon',
        styleInformation: bigPictureStyle,
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      final tapPayload = _extractTapPayload(message);
      final notifId =
          (message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch) &
              0x7fffffff;

      await _localNotifications.show(
        notifId,
        title,
        body,
        NotificationDetails(
          android: androidDetails,
          iOS: darwinDetails,
          macOS: darwinDetails,
        ),
        payload: tapPayload.isNotEmpty ? jsonEncode(tapPayload) : null,
      );
    } catch (e) {
      debugPrint('⚠️ [FCM] Failed to show local foreground notification: $e');
    }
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
      _validFcmTopicRegex.hasMatch(topic);

  Set<String> _buildEffectiveNativeTopics({List<String>? extraTopics}) {
    if (!_notificationsEnabled) return <String>{};
    return <String>{
      allUsersTopic,
      if (_activeUserId != null && _activeUserId!.isNotEmpty) _activeUserId!,
      if (_activeRoleTopic != null && _activeRoleTopic!.isNotEmpty)
        _activeRoleTopic!,
      if (_activeDistrictTopic != null && _activeDistrictTopic!.isNotEmpty)
        _activeDistrictTopic!,
      if (_testTopicRequested) testTopic,
      ..._subscribedTopics,
      if (extraTopics != null)
        ...extraTopics.map((t) => t.trim()).where((t) => t.isNotEmpty),
    };
  }

  Future<void> _subscribeNativeTopic(String topic) async {
    if (!_canUseNativeMessaging || !_isValidFcmTopicName(topic)) return;
    try {
      if (nativeSubscribeOverride != null) {
        await nativeSubscribeOverride!(topic);
      } else {
        await FirebaseMessaging.instance
            .subscribeToTopic(topic)
            .timeout(const Duration(seconds: 15));
      }
      _confirmedNativeTopics.add(topic);
      debugPrint('🔔 [FCM] Subscribed natively to topic: $topic');
    } catch (e) {
      debugPrint('⚠️ [FCM] Native subscribeToTopic($topic) failed: $e');
    }
  }

  Future<void> _unsubscribeNativeTopic(String topic) async {
    if (!_canUseNativeMessaging || !_isValidFcmTopicName(topic)) return;
    try {
      if (nativeUnsubscribeOverride != null) {
        await nativeUnsubscribeOverride!(topic);
      } else {
        await FirebaseMessaging.instance
            .unsubscribeFromTopic(topic)
            .timeout(const Duration(seconds: 15));
      }
      _confirmedNativeTopics.remove(topic);
      debugPrint('🔕 [FCM] Unsubscribed natively from topic: $topic');
    } catch (e) {
      debugPrint('⚠️ [FCM] Native unsubscribeFromTopic($topic) failed: $e');
    }
  }

  Future<void> _syncNativeTopicSet(
    Set<String> targetTopics, {
    Iterable<String> extraTopicsToUnsubscribe = const [],
  }) {
    if (!_canUseNativeMessaging) return Future<void>.value();

    final snapshotTargets = Set<String>.from(targetTopics);
    final snapshotExtraUnsub = List<String>.from(extraTopicsToUnsubscribe);

    final next = _nativeSyncTail.then((_) async {
      final toUnsubscribe = <String>{
        ..._confirmedNativeTopics.where((t) => !snapshotTargets.contains(t)),
        ...snapshotExtraUnsub.where((t) => !snapshotTargets.contains(t)),
      };
      if (toUnsubscribe.isNotEmpty) {
        await Future.wait(toUnsubscribe.map(_unsubscribeNativeTopic));
      }

      final toSubscribe = snapshotTargets
          .where((t) => !_confirmedNativeTopics.contains(t))
          .toList();
      if (toSubscribe.isNotEmpty) {
        await Future.wait(toSubscribe.map(_subscribeNativeTopic));
      }
    });
    _nativeSyncTail = next.catchError((_) {});
    return next;
  }

  /// Retries any native FCM topic subscriptions not yet confirmed in this session.
  Future<void> ensureNativeTopicsSynced() async {
    if (!_initialized && Firebase.apps.isNotEmpty) {
      await initialize();
    }
    if (_fcmToken == null || _fcmToken!.isEmpty) {
      await _refreshFcmTokenFromFirebase();
    }
    await _syncNativeTopicSet(_buildEffectiveNativeTopics());
  }

  /// Registers the FCM token (if available) and subscribes the user to relevant
  /// topics via `POST /api/v1/notifications/fcm-token`.
  ///
  /// Also ensures native FCM SDK topic subscriptions stay synced for `all`,
  /// `userId`, `role`, `district_<slug>`, and custom/group topics so push
  /// notifications arrive reliably regardless of server-side IAM constraints.
  Future<bool> syncFcmWithBackend({
    String? userId,
    UserRole? role,
    String? district,
    List<String>? extraTopics,
    String? authToken,
  }) async {
    if (!_initialized && Firebase.apps.isNotEmpty) {
      await initialize();
    }

    final cleanUserId = userId?.trim();
    final userChanged = cleanUserId != null &&
        cleanUserId.isNotEmpty &&
        cleanUserId != _activeUserId;
    if (cleanUserId != null && cleanUserId.isNotEmpty) {
      if (userChanged) {
        if (role == null) _activeRoleTopic = null;
        if (district == null) _activeDistrictTopic = null;
      }
      _activeUserId = cleanUserId;
    }

    if (role != null) {
      final roleTopic = formatTopicSegment(role.name);
      _activeRoleTopic = roleTopic.isNotEmpty ? roleTopic : null;
    }

    if (district != null) {
      final districtSegment = formatTopicSegment(district);
      _activeDistrictTopic =
          districtSegment.isNotEmpty ? 'district_$districtSegment' : null;
    }

    if (_fcmToken == null || _fcmToken!.isEmpty) {
      await _refreshFcmTokenFromFirebase();
    }

    final backendCustomTopics = _notificationsEnabled
        ? <String>{
            ..._subscribedTopics,
            if (extraTopics != null)
              ...extraTopics.map((t) => t.trim()).where((t) => t.isNotEmpty),
          }.toList()
        : <String>[];

    final effectiveNative = _buildEffectiveNativeTopics(extraTopics: extraTopics);

    try {
      await _syncNativeTopicSet(effectiveNative);

      return await _repository.registerFcmToken(
        fcmToken: _fcmToken,
        deviceType: deviceType,
        userId: _activeUserId,
        topics: backendCustomTopics,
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
    final previousCandidates = _notificationsEnabled
        ? _buildEffectiveNativeTopics()
        : const <String>{};

    _notificationsEnabled = enabled;
    await StorageService().setBool(pushEnabledStorageKey, enabled);
    notifyListeners();

    if (userId != null && userId.trim().isNotEmpty) {
      _activeUserId = userId.trim();
    }

    if (_activeUserId == null || _activeUserId!.isEmpty) {
      await _syncNativeTopicSet(
        _buildEffectiveNativeTopics(),
        extraTopicsToUnsubscribe: enabled ? const [] : previousCandidates,
      );
      return true;
    }

    if (!enabled) {
      await _syncNativeTopicSet(
        const <String>{},
        extraTopicsToUnsubscribe: previousCandidates,
      );
    }
    return syncFcmWithBackend(userId: _activeUserId, authToken: authToken);
  }

  /// Updates subscribed topic preferences and syncs with `POST /api/v1/notifications/fcm-token`.
  Future<bool> updateTopicSubscriptions(
    List<String> topics, {
    String? userId,
    String? authToken,
  }) async {
    final previousTopics = Set<String>.from(_subscribedTopics);
    _subscribedTopics
      ..clear()
      ..addAll(topics.map((t) => t.trim()).where((t) => t.isNotEmpty));
    final removedTopics = previousTopics.difference(_subscribedTopics);
    await _saveSubscribedTopics();
    notifyListeners();

    await _syncNativeTopicSet(
      _buildEffectiveNativeTopics(),
      extraTopicsToUnsubscribe: removedTopics,
    );

    if ((userId ?? _activeUserId)?.isNotEmpty != true &&
        (authToken == null || authToken.isEmpty)) {
      return true;
    }
    return syncFcmWithBackend(userId: userId, authToken: authToken);
  }

  /// Clears active user session state on logout and unsubscribes native topics.
  Future<void> clearFcmOnLogout({
    String? userId,
    String? authToken,
  }) async {
    final targetUserId = userId?.trim().isNotEmpty == true
        ? userId!.trim()
        : _activeUserId;
    final groupTopics =
        _subscribedTopics.where((t) => t.startsWith('group_')).toList();

    final topicsToUnsubscribe = <String>{
      if (targetUserId != null && targetUserId.isNotEmpty) targetUserId,
      if (_activeRoleTopic != null && _activeRoleTopic!.isNotEmpty)
        _activeRoleTopic!,
      if (_activeDistrictTopic != null && _activeDistrictTopic!.isNotEmpty)
        _activeDistrictTopic!,
      if (_testTopicRequested) testTopic,
      ...groupTopics,
    };

    for (final topic in topicsToUnsubscribe) {
      await _unsubscribeNativeTopic(topic);
    }

    _activeUserId = null;
    _activeRoleTopic = null;
    _activeDistrictTopic = null;
    _testTopicRequested = false;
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

    if (_notificationsEnabled) {
      await _subscribeNativeTopic(cleanTopic);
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

    await _unsubscribeNativeTopic(cleanTopic);

    if ((userId ?? _activeUserId)?.isNotEmpty != true &&
        (_fcmToken == null || _fcmToken!.isEmpty)) {
      return false;
    }

    return syncFcmWithBackend(
      userId: userId ?? _activeUserId,
      authToken: authToken,
    );
  }

  /// Returns true if [error] represents an insufficient wallet balance failure.
  static bool isInsufficientBalanceError(Object error) {
    final lowerMsg = error.toString().toLowerCase();
    if (lowerMsg.contains('insufficient') ||
        lowerMsg.contains('not enough balance') ||
        lowerMsg.contains('not enough fund') ||
        lowerMsg.contains('low balance')) {
      return true;
    }
    if (lowerMsg.contains('timeout') ||
        lowerMsg.contains('socket') ||
        lowerMsg.contains('connection')) {
      return false;
    }
    return lowerMsg.contains('balance') ||
        lowerMsg.contains('wallet') ||
        lowerMsg.contains('fund');
  }

  /// Sends a wallet recharge push alert to [receiverUserId] when balance is insufficient.
  Future<bool> notifyInsufficientWalletBalance({
    required String receiverUserId,
    required String contextLabel,
    double? requiredAmount,
    String? negotiationId,
    String? productId,
    String? demandId,
    String? orderId,
    String? authToken,
  }) {
    final cleanReceiver = receiverUserId.trim();
    if (cleanReceiver.isEmpty) {
      return Future<bool>.value(false);
    }

    final amountHint = (requiredAmount != null && requiredAmount > 0)
        ? ' (৳${requiredAmount.toStringAsFixed(requiredAmount % 1 == 0 ? 0 : 2)} needed)'
        : '';
    final label =
        contextLabel.trim().isNotEmpty ? contextLabel.trim() : 'your deal';

    return sendPushNotification(
      title: 'Insufficient Wallet Balance ⚠️',
      body:
          'Please add funds to your wallet$amountHint so $label can be confirmed.',
      userId: cleanReceiver,
      data: {
        'type': 'wallet_recharge',
        'path': '/wallet',
        'insufficientBalance': true,
        if (negotiationId != null && negotiationId.isNotEmpty)
          'negotiationId': negotiationId,
        if (productId != null && productId.isNotEmpty) 'productId': productId,
        if (demandId != null && demandId.isNotEmpty) 'demandId': demandId,
        if (orderId != null && orderId.isNotEmpty) 'orderId': orderId,
        if (requiredAmount != null && requiredAmount > 0)
          'requiredAmount': requiredAmount,
      },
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
      debugPrint(
        '⚠️ [FCM] sendPushNotification skipped: missing receiver_uuid/topic/userId',
      );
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
    _testTopicRequested = true;
    if (_notificationsEnabled && !_confirmedNativeTopics.contains(testTopic)) {
      await _subscribeNativeTopic(testTopic);
    }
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
      final rawType = enriched['type']?.toString().toLowerCase() ?? '';
      if (rawType == 'wallet_recharge' || rawType.contains('wallet')) {
        enriched['path'] = '/wallet';
      } else if (enriched['orderId'] != null) {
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
