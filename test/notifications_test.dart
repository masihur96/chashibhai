import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/features/account/presentation/state/app_state_provider.dart';
import 'package:chashibhai/features/admin/data/datasources/admin_remote_data_source.dart';
import 'package:chashibhai/features/admin/data/models/admin_wallet_model.dart';
import 'package:chashibhai/features/admin/presentation/providers/admin_user_provider.dart';
import 'package:chashibhai/features/admin/presentation/providers/admin_wallet_provider.dart';
import 'package:chashibhai/features/auth/presentation/state/auth_provider.dart';
import 'package:chashibhai/features/buyer/data/models/create_bid_request_model.dart';
import 'package:chashibhai/features/buyer/domain/repositories/buyer_repository.dart';
import 'package:chashibhai/features/buyer/presentation/state/demand_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/negotiation_provider.dart';
import 'package:chashibhai/features/notification/data/datasources/notification_remote_data_source.dart';
import 'package:chashibhai/features/notification/data/models/register_fcm_token_request_model.dart';
import 'package:chashibhai/features/notification/data/models/send_notification_request_model.dart';
import 'package:chashibhai/features/notification/data/repositories/notification_repository_impl.dart';
import 'package:chashibhai/features/notification/domain/repositories/notification_repository.dart';
import 'package:chashibhai/features/notification/domain/usecases/get_notifications_usecase.dart';
import 'package:chashibhai/features/notification/domain/usecases/mark_notification_as_read_usecase.dart';
import 'package:chashibhai/features/notification/presentation/state/notification_provider.dart';
import 'package:chashibhai/features/notification/presentation/views/notification_screen.dart';
import 'package:chashibhai/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:chashibhai/features/wallet/presentation/state/order_provider.dart';
import 'package:chashibhai/services/notification_service.dart';

// ─── Fake HttpClient for testing NotificationRemoteDataSourceImpl ───────────

class _RecordedHttpRequest {
  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final dynamic body;

  const _RecordedHttpRequest({
    required this.method,
    required this.uri,
    required this.headers,
    this.body,
  });
}

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, String> values = {};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name.toLowerCase()] = value.toString();
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    values.forEach((k, v) => action(k, [v]));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpResponse implements HttpClientResponse {
  @override
  final int statusCode;
  final String responseBody;

  _FakeHttpResponse(this.statusCode, this.responseBody);

  @override
  Stream<S> transform<S>(StreamTransformer<List<int>, S> streamTransformer) =>
      Stream<List<int>>.value(utf8.encode(responseBody))
          .transform(streamTransformer);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpRequest implements HttpClientRequest {
  final String method;
  final Uri url;
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();
  final List<int> _buffer = [];
  final Future<_FakeHttpResponse> Function(_RecordedHttpRequest) _handler;

  _FakeHttpRequest(this.method, this.url, this._handler);

  @override
  HttpHeaders get headers => _headers;

  @override
  void add(List<int> data) => _buffer.addAll(data);

  @override
  Future<HttpClientResponse> close() async {
    dynamic decodedBody;
    if (_buffer.isNotEmpty) {
      final raw = utf8.decode(_buffer);
      try {
        decodedBody = jsonDecode(raw);
      } catch (_) {
        decodedBody = raw;
      }
    }
    return _handler(
      _RecordedHttpRequest(
        method: method,
        uri: url,
        headers: Map<String, String>.from(_headers.values),
        body: decodedBody,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpClient implements HttpClient {
  @override
  Duration? connectionTimeout;

  final List<_RecordedHttpRequest> requests = [];
  final _FakeHttpResponse Function(_RecordedHttpRequest) responder;

  _FakeHttpClient(this.responder);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _FakeHttpRequest(method, url, (recorded) async {
      requests.add(recorded);
      return responder(recorded);
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// ─── Mock Repository for Provider & Widget Tests ────────────────────────────

class MockNotificationRepository implements NotificationRepository {
  List<AppNotification> notifications = [];
  bool shouldFailMarkRead = false;
  bool shouldFailTestSend = false;
  int getNotificationsCallCount = 0;
  final List<String> markedReadIds = [];
  String? lastRegisteredFcmToken;
  String? lastRegisteredDeviceType;
  String? lastRegisteredUserId;
  List<String>? lastRegisteredTopics;
  Map<String, dynamic>? lastSentPayload;
  final List<Map<String, dynamic>> sentPayloads = [];
  int sendTestCallCount = 0;

  @override
  Future<List<AppNotification>> getNotifications({String? token}) async {
    getNotificationsCallCount++;
    return List<AppNotification>.from(notifications);
  }

  @override
  Future<bool> markAsRead({
    required String notificationId,
    String? token,
  }) async {
    if (shouldFailMarkRead) return false;
    markedReadIds.add(notificationId);
    final idx = notifications.indexWhere((n) => n.id == notificationId);
    if (idx >= 0) {
      notifications[idx] = notifications[idx].copyWith(isRead: true);
    }
    return true;
  }

  @override
  Future<bool> registerFcmToken({
    String? fcmToken,
    String? deviceType,
    String? userId,
    List<String>? topics,
    String? token,
  }) async {
    lastRegisteredFcmToken = fcmToken;
    lastRegisteredDeviceType = deviceType;
    lastRegisteredUserId = userId;
    lastRegisteredTopics = topics;
    return true;
  }

  @override
  Future<bool> sendNotification({
    required String receiverUuid,
    required String title,
    required String message,
    Map<String, dynamic>? additionalData,
    String? image,
    String? token,
  }) async {
    lastSentPayload = {
      'receiver_uuid': receiverUuid,
      'title': title,
      'message': message,
      'additional_data': additionalData,
      'image': image,
    };
    sentPayloads.add(lastSentPayload!);
    return true;
  }

  @override
  Future<bool> sendTestNotification({String? token}) async {
    sendTestCallCount++;
    return !shouldFailTestSend;
  }
}

void main() {
  group('Notification Models & DTO Serialization Tests', () {
    test('AppNotification.fromJson parses GET /api/v1/notifications schema', () {
      final json = {
        'id': 'notif-uuid',
        'userId': 'user-uuid',
        'title': 'Order Delivered',
        'message': 'Your order #123 has been confirmed delivered.',
        'type': 'order',
        'isRead': false,
        'metadata': {'orderId': 'ord-uuid'},
        'createdAt': '2026-11-20T10:00:00Z',
      };

      final notif = AppNotification.fromJson(json);

      expect(notif.id, 'notif-uuid');
      expect(notif.userId, 'user-uuid');
      expect(notif.title, 'Order Delivered');
      expect(notif.message, 'Your order #123 has been confirmed delivered.');
      expect(notif.type, NotificationType.order);
      expect(notif.isRead, false);
      expect(notif.metadata?['orderId'], 'ord-uuid');
      expect(notif.data?['orderId'], 'ord-uuid');
    });

    test('AppNotification.fromJson handles negotiation, image, and additional_data', () {
      final json = {
        'id': 'notif-neg-1',
        'title': 'Counter Offer',
        'body': 'Buyer countered with ৳28/kg.',
        'type': 'negotiation',
        'is_read': true,
        'image': 'https://example.com/image.png',
        'additional_data': {'path': '/negotiations', 'uuid': 'neg-123'},
        'created_at': '2026-11-21T15:30:00.000Z',
      };

      final notif = AppNotification.fromJson(json);

      expect(notif.type, NotificationType.negotiation);
      expect(notif.isRead, true);
      expect(notif.imageUrl, 'https://example.com/image.png');
      expect(notif.metadata?['path'], '/negotiations');
      expect(notif.metadata?['uuid'], 'neg-123');
    });

    test('SendNotificationRequestModel serializes exact Swagger payload', () {
      const req = SendNotificationRequestModel(
        receiverUuid: 'user-uuid-or-topic-name',
        title: 'Notification Title',
        message: 'Notification Body Message',
        additionalData: {'path': '/home', 'uuid': '123'},
        image: 'https://example.com/image.png',
      );

      expect(req.toJson(), {
        'receiver_uuid': 'user-uuid-or-topic-name',
        'title': 'Notification Title',
        'message': 'Notification Body Message',
        'additional_data': {'path': '/home', 'uuid': '123'},
        'image': 'https://example.com/image.png',
      });
    });

    test('RegisterFcmTokenRequestModel omits token when null or empty', () {
      const withToken = RegisterFcmTokenRequestModel(
        token: 'fcm_registration_token_here',
        deviceType: 'android',
        userId: 'user-uuid',
        topics: ['market-alerts', 'rice-bids'],
      );
      expect(withToken.toJson(), {
        'token': 'fcm_registration_token_here',
        'deviceType': 'android',
        'userId': 'user-uuid',
        'topics': ['market-alerts', 'rice-bids'],
      });

      const withoutToken = RegisterFcmTokenRequestModel(
        token: null,
        deviceType: 'android',
        userId: 'user-uuid',
        topics: ['market-alerts'],
      );
      final map = withoutToken.toJson();
      expect(map.containsKey('token'), isFalse);
      expect(map['userId'], 'user-uuid');
      expect(map['topics'], ['market-alerts']);
    });
  });

  group('NotificationRemoteDataSourceImpl HTTP Tests', () {
    test('getNotifications calls GET /api/v1/notifications without query params', () async {
      final client = _FakeHttpClient((req) {
        return _FakeHttpResponse(
          200,
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 'notif-uuid',
                'userId': 'user-uuid',
                'title': 'Order Delivered',
                'message': 'Your order #123 has been confirmed delivered.',
                'type': 'order',
                'isRead': false,
                'metadata': {'orderId': 'ord-uuid'},
                'createdAt': '2026-11-20T10:00:00Z',
              }
            ],
          }),
        );
      });

      final ds = NotificationRemoteDataSourceImpl(client: client);
      final items = await ds.getNotifications(token: 'jwt-token');

      expect(client.requests.length, 1);
      final recorded = client.requests.first;
      expect(recorded.method, 'GET');
      expect(recorded.uri.path, '/api/v1/notifications');
      expect(recorded.uri.hasQuery, isFalse);
      expect(recorded.headers['authorization'], 'Bearer jwt-token');
      expect(items.length, 1);
      expect(items.first.id, 'notif-uuid');
      expect(items.first.metadata?['orderId'], 'ord-uuid');
    });

    test('markAsRead calls PATCH /api/v1/notifications/{id}/read', () async {
      final client = _FakeHttpClient((_) => _FakeHttpResponse(200, '{"success":true}'));
      final ds = NotificationRemoteDataSourceImpl(client: client);

      final ok = await ds.markAsRead(
        notificationId: 'notif-uuid',
        token: 'jwt-token',
      );

      expect(ok, isTrue);
      expect(client.requests.first.method, 'PATCH');
      expect(client.requests.first.uri.path, '/api/v1/notifications/notif-uuid/read');
      expect(client.requests.first.headers['authorization'], 'Bearer jwt-token');
    });

    test('registerFcmToken calls POST /api/v1/notifications/fcm-token', () async {
      final client = _FakeHttpClient((_) => _FakeHttpResponse(201, '{"success":true}'));
      final ds = NotificationRemoteDataSourceImpl(client: client);

      final ok = await ds.registerFcmToken(
        fcmToken: 'fcm-tok',
        deviceType: 'android',
        userId: 'user-uuid',
        topics: ['market-alerts', 'rice-bids'],
        token: 'jwt-token',
      );

      expect(ok, isTrue);
      final req = client.requests.first;
      expect(req.method, 'POST');
      expect(req.uri.path, '/api/v1/notifications/fcm-token');
      expect(req.body, {
        'token': 'fcm-tok',
        'deviceType': 'android',
        'userId': 'user-uuid',
        'topics': ['market-alerts', 'rice-bids'],
      });
    });

    test('sendNotification calls POST /api/v1/notifications/send', () async {
      final client = _FakeHttpClient((_) => _FakeHttpResponse(201, '{"success":true}'));
      final ds = NotificationRemoteDataSourceImpl(client: client);

      final ok = await ds.sendNotification(
        receiverUuid: 'market-alerts',
        title: 'Notification Title',
        message: 'Notification Body Message',
        additionalData: {'path': '/home', 'uuid': '123'},
        image: 'https://example.com/image.png',
        token: 'jwt-token',
      );

      expect(ok, isTrue);
      final req = client.requests.first;
      expect(req.method, 'POST');
      expect(req.uri.path, '/api/v1/notifications/send');
      expect(req.body, {
        'receiver_uuid': 'market-alerts',
        'title': 'Notification Title',
        'message': 'Notification Body Message',
        'additional_data': {'path': '/home', 'uuid': '123'},
        'image': 'https://example.com/image.png',
      });
    });

    test('sendTestNotification calls public POST /api/v1/notifications/send-test without auth', () async {
      final client = _FakeHttpClient((_) => _FakeHttpResponse(201, '{"success":true}'));
      final ds = NotificationRemoteDataSourceImpl(client: client);

      final ok = await ds.sendTestNotification();

      expect(ok, isTrue);
      final req = client.requests.first;
      expect(req.method, 'POST');
      expect(req.uri.path, '/api/v1/notifications/send-test');
      expect(req.headers.containsKey('authorization'), isFalse);
    });
  });

  group('NotificationProvider State & API Tests', () {
    late MockNotificationRepository mockRepo;
    late NotificationProvider provider;

    setUp(() {
      mockRepo = MockNotificationRepository();
      provider = NotificationProvider(
        repository: mockRepo,
        getNotificationsUseCase: GetNotificationsUseCase(mockRepo),
        markNotificationAsReadUseCase: MarkNotificationAsReadUseCase(mockRepo),
        bindForegroundStream: false,
      );
    });

    tearDown(() {
      provider.dispose();
    });

    test('Defaults to All filter and fetches notifications sorted newest first', () async {
      final older = AppNotification(
        id: 'n1',
        title: 'Older Notification',
        message: 'First message',
        createdAt: DateTime(2026, 11, 19),
        type: NotificationType.bid,
        isRead: true,
      );
      final newer = AppNotification(
        id: 'n2',
        title: 'Order Delivered',
        message: 'Your order #123 has been confirmed delivered.',
        createdAt: DateTime(2026, 11, 20),
        type: NotificationType.order,
        isRead: false,
      );
      mockRepo.notifications = [older, newer];

      final list = await provider.fetchNotifications(token: 'jwt');

      expect(provider.filterIsRead, isNull);
      expect(provider.filterType, 'all');
      expect(list.first.id, 'n2');
      expect(provider.unreadCount, 1);
      expect(provider.total, 2);
    });

    test('Client-side filtering preserves accurate unreadCount', () async {
      final nRead = AppNotification(
        id: 'n1',
        title: 'Bid Update',
        message: 'Bid placed',
        createdAt: DateTime(2026, 11, 20),
        type: NotificationType.bid,
        isRead: true,
      );
      final nUnread = AppNotification(
        id: 'n2',
        title: 'Demand Alert',
        message: 'New demand posted',
        createdAt: DateTime(2026, 11, 21),
        type: NotificationType.demand,
        isRead: false,
      );
      mockRepo.notifications = [nRead, nUnread];
      await provider.fetchNotifications();

      provider.setFilterIsRead(true);
      expect(provider.notifications.length, 1);
      expect(provider.notifications.first.id, 'n1');
      expect(provider.unreadCount, 1);

      provider.setFilterIsRead(false);
      expect(provider.notifications.length, 1);
      expect(provider.notifications.first.id, 'n2');

      provider.setFilterIsRead(null);
      provider.setFilterType('demand');
      expect(provider.notifications.length, 1);
      expect(provider.notifications.first.id, 'n2');

      provider.resetFilters();
      expect(provider.notifications.length, 2);
    });

    test('markAsRead updates state optimistically and reverts on failure', () async {
      final sample = AppNotification(
        id: 'notif-1',
        title: 'Order Delivered',
        message: 'Delivered.',
        createdAt: DateTime.now(),
        type: NotificationType.order,
        isRead: false,
      );
      mockRepo.notifications = [sample];
      await provider.fetchNotifications();
      expect(provider.unreadCount, 1);

      final ok = await provider.markAsRead('notif-1');
      expect(ok, isTrue);
      expect(mockRepo.markedReadIds, ['notif-1']);
      expect(provider.unreadCount, 0);

      // Failure revert test
      final sample2 = AppNotification(
        id: 'notif-2',
        title: 'Order 2',
        message: 'Pending.',
        createdAt: DateTime.now(),
        type: NotificationType.order,
        isRead: false,
      );
      mockRepo.notifications = [sample2];
      await provider.fetchNotifications();
      mockRepo.shouldFailMarkRead = true;

      final failOk = await provider.markAsRead('notif-2');
      expect(failOk, isFalse);
      expect(provider.notifications.first.isRead, isFalse);
      expect(provider.unreadCount, 1);
    });

    test('markAllAsRead calls PATCH /read for each unread item', () async {
      final n1 = AppNotification(
        id: 'u1',
        title: 'Title 1',
        message: 'Message 1',
        createdAt: DateTime.now(),
        type: NotificationType.order,
        isRead: false,
      );
      final n2 = AppNotification(
        id: 'u2',
        title: 'Title 2',
        message: 'Message 2',
        createdAt: DateTime.now(),
        type: NotificationType.payment,
        isRead: false,
      );
      final n3 = AppNotification(
        id: 'r1',
        title: 'Title 3',
        message: 'Message 3',
        createdAt: DateTime.now(),
        type: NotificationType.alert,
        isRead: true,
      );
      mockRepo.notifications = [n1, n2, n3];
      await provider.fetchNotifications();

      final ok = await provider.markAllAsRead();

      expect(ok, isTrue);
      expect(mockRepo.markedReadIds, containsAll(['u1', 'u2']));
      expect(mockRepo.markedReadIds.contains('r1'), isFalse);
      expect(provider.unreadCount, 0);
    });

    test('onIncomingNotification prepends foreground message and increments unreadCount', () {
      final incoming = AppNotification(
        id: 'fcm-1',
        title: 'Live Bid',
        message: 'Someone bid ৳30/kg.',
        createdAt: DateTime.now(),
        type: NotificationType.bid,
        isRead: false,
      );

      provider.onIncomingNotification(incoming);
      expect(provider.notifications.length, 1);
      expect(provider.unreadCount, 1);
    });

    test('FCM registration, send, and public send-test work via NotificationProvider', () async {
      final regOk = await provider.registerFcmToken(
        fcmToken: 'dK9xYz-test-token',
        deviceType: 'android',
        userId: 'user-123',
        topics: ['market-alerts', 'rice-bids'],
      );
      expect(regOk, isTrue);
      expect(mockRepo.lastRegisteredFcmToken, 'dK9xYz-test-token');
      expect(mockRepo.lastRegisteredUserId, 'user-123');
      expect(mockRepo.lastRegisteredTopics, ['market-alerts', 'rice-bids']);

      final sendOk = await provider.sendNotification(
        receiverUuid: 'market-alerts',
        title: 'New Auction Live 🌾',
        message: 'Boro Rice auction is now live.',
        additionalData: {'path': '/products', 'uuid': 'prod-123'},
        image: 'https://example.com/image.png',
      );
      expect(sendOk, isTrue);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'market-alerts');
      expect(mockRepo.lastSentPayload?['message'], 'Boro Rice auction is now live.');

      final testOk = await provider.sendTestNotification();
      expect(testOk, isTrue);
      expect(mockRepo.sendTestCallCount, 1);
    });
  });

  group('NotificationService Integration Tests', () {
    setUp(() {
      NotificationService().resetStateForTesting();
    });

    tearDown(() {
      NotificationService()
        ..resetStateForTesting()
        ..setRepositoryForTesting(NotificationRepositoryImpl());
    });

    test('syncFcmWithBackend, topic updates, sendPushNotification, and sendTestNotification map to API', () async {
      final mockRepo = MockNotificationRepository();
      final nativeSubscribed = <String>[];
      final nativeUnsubscribed = <String>[];
      final service = NotificationService()
        ..setRepositoryForTesting(mockRepo)
        ..nativeSubscribeOverride = (topic) async {
          nativeSubscribed.add(topic);
        }
        ..nativeUnsubscribeOverride = (topic) async {
          nativeUnsubscribed.add(topic);
        };

      final syncOk = await service.syncFcmWithBackend(
        userId: 'ddb426a3-d75e-4a9e-80ba-0045a8915656',
        role: UserRole.buyer,
        district: "Cox's Bazar",
        authToken: 'jwt',
      );
      expect(syncOk, isTrue);
      expect(mockRepo.lastRegisteredUserId, 'ddb426a3-d75e-4a9e-80ba-0045a8915656');
      expect(mockRepo.lastRegisteredTopics, containsAll(['market-alerts', 'rice-bids']));
      expect(
        nativeSubscribed,
        containsAll([
          'all',
          'ddb426a3-d75e-4a9e-80ba-0045a8915656',
          'buyer',
          'district_cox_s_bazar',
          'market-alerts',
          'rice-bids',
        ]),
      );

      await service.subscribeToTopic(
        topic: 'group_42',
        userId: 'ddb426a3-d75e-4a9e-80ba-0045a8915656',
        authToken: 'jwt',
      );
      expect(mockRepo.lastRegisteredTopics, contains('group_42'));
      expect(nativeSubscribed, contains('group_42'));

      await service.unsubscribeFromTopic(
        topic: 'group_42',
        userId: 'ddb426a3-d75e-4a9e-80ba-0045a8915656',
        authToken: 'jwt',
      );
      expect(mockRepo.lastRegisteredTopics, isNot(contains('group_42')));
      expect(nativeUnsubscribed, contains('group_42'));

      final pushOk = await service.sendPushNotification(
        title: 'Order Delivered',
        body: 'Order #123 delivered.',
        userId: 'buyer-uuid',
        data: {'type': 'order', 'orderId': 'ord-123'},
        authToken: 'jwt',
      );
      expect(pushOk, isTrue);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'buyer-uuid');
      expect(mockRepo.lastSentPayload?['message'], 'Order #123 delivered.');
      expect(mockRepo.lastSentPayload?['additional_data']?['path'], '/orders');
      expect(mockRepo.lastSentPayload?['additional_data']?['uuid'], 'ord-123');

      final testOk = await service.sendTestNotification();
      expect(testOk, isTrue);
      expect(mockRepo.sendTestCallCount, 1);
      expect(nativeSubscribed, contains('test'));
    });

    test('setNotificationsEnabled, updateTopicSubscriptions, and clearFcmOnLogout manage native topics', () async {
      final mockRepo = MockNotificationRepository();
      final nativeSubscribed = <String>[];
      final nativeUnsubscribed = <String>[];
      final service = NotificationService()
        ..setRepositoryForTesting(mockRepo)
        ..nativeSubscribeOverride = (topic) async {
          nativeSubscribed.add(topic);
        }
        ..nativeUnsubscribeOverride = (topic) async {
          nativeUnsubscribed.add(topic);
        };

      await service.syncFcmWithBackend(
        userId: 'user-1',
        role: UserRole.farmer,
        district: 'Bogura',
        authToken: 'jwt',
      );

      // Removing rice-bids unsubscribes it natively
      await service.updateTopicSubscriptions(
        ['market-alerts', 'group_9'],
        userId: 'user-1',
        authToken: 'jwt',
      );
      expect(nativeUnsubscribed, contains('rice-bids'));
      expect(nativeSubscribed, contains('group_9'));

      // Disabling notifications unsubscribes all active topics natively
      await service.setNotificationsEnabled(false, userId: 'user-1', authToken: 'jwt');
      expect(
        nativeUnsubscribed,
        containsAll(['user-1', 'farmer', 'district_bogura', 'all', 'market-alerts', 'group_9']),
      );
      expect(service.effectiveNativeTopics, isEmpty);

      // Re-enabling restores native subscriptions
      nativeSubscribed.clear();
      await service.setNotificationsEnabled(true, userId: 'user-1', authToken: 'jwt');
      expect(
        nativeSubscribed,
        containsAll(['user-1', 'farmer', 'district_bogura', 'all', 'market-alerts', 'group_9']),
      );

      // Logout unsubscribes user, role, district, and group topics
      nativeUnsubscribed.clear();
      await service.clearFcmOnLogout(userId: 'user-1', authToken: 'jwt');
      expect(
        nativeUnsubscribed,
        containsAll(['user-1', 'farmer', 'district_bogura', 'group_9']),
      );
    });

    test('ensureNativeTopicsSynced retries topics that failed on earlier attempt', () async {
      final mockRepo = MockNotificationRepository();
      var failUserTopicOnce = true;
      final attempts = <String>[];
      final service = NotificationService()
        ..setRepositoryForTesting(mockRepo)
        ..nativeSubscribeOverride = (topic) async {
          attempts.add(topic);
          if (topic == 'user-retry' && failUserTopicOnce) {
            failUserTopicOnce = false;
            throw Exception('SERVICE_NOT_AVAILABLE');
          }
        };

      await service.syncFcmWithBackend(
        userId: 'user-retry',
        role: UserRole.buyer,
        authToken: 'jwt',
      );
      expect(attempts, contains('user-retry'));

      attempts.clear();
      await service.ensureNativeTopicsSynced();
      // Already confirmed topics are not re-subscribed; failed topic is retried.
      expect(attempts, equals(['user-retry']));

      attempts.clear();
      await service.ensureNativeTopicsSynced();
      expect(attempts, isEmpty);
    });
  });

  group('NotificationScreen Widget Tests', () {
    late MockNotificationRepository mockRepo;
    late NotificationProvider notificationProvider;
    late AuthProvider authProvider;
    late AppStateProvider appStateProvider;

    setUp(() {
      mockRepo = MockNotificationRepository();
      notificationProvider = NotificationProvider(
        repository: mockRepo,
        getNotificationsUseCase: GetNotificationsUseCase(mockRepo),
        markNotificationAsReadUseCase: MarkNotificationAsReadUseCase(mockRepo),
        bindForegroundStream: false,
      );
      authProvider = AuthProvider();
      appStateProvider = AppStateProvider();
    });

    tearDown(() {
      notificationProvider.dispose();
    });

    testWidgets('Renders NotificationScreen empty state cleanly without dummy or debug cURL text', (tester) async {
      mockRepo.notifications = [];

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: notificationProvider),
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: appStateProvider),
          ],
          child: const MaterialApp(home: NotificationScreen()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('All (0)'), findsOneWidget);
      expect(find.text('Unread (0)'), findsOneWidget);
      expect(find.text('Read'), findsOneWidget);
      expect(find.text('No Notifications Found'), findsOneWidget);
      expect(find.text('Send Test Notification'), findsOneWidget);
      expect(find.textContaining('cURL'), findsNothing);
    });

    testWidgets('Renders notifications list, filters interactively, and marks read', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final nRead = AppNotification(
        id: 'n_read',
        title: 'Wholesale Offer Accepted',
        message: 'Your bulk offer for Potato Diamant was accepted.',
        createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
        type: NotificationType.bid,
        isRead: true,
      );

      final nUnread = AppNotification(
        id: 'notif-uuid',
        userId: 'user-uuid',
        title: 'Order Delivered',
        message: 'Your order #123 has been confirmed delivered.',
        createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
        type: NotificationType.order,
        isRead: false,
        data: {'orderId': 'ord-uuid'},
      );

      mockRepo.notifications = [nRead, nUnread];

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: notificationProvider),
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: appStateProvider),
          ],
          child: const MaterialApp(home: NotificationScreen()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Order Delivered'), findsOneWidget);
      expect(find.text('Wholesale Offer Accepted'), findsOneWidget);

      // Filter to Unread tab
      await tester.tap(find.text('Unread (1)'));
      await tester.pumpAndSettle();

      expect(find.text('Order Delivered'), findsOneWidget);
      expect(find.text('Wholesale Offer Accepted'), findsNothing);

      // Tap MARK READ chip on unread card
      await tester.tap(find.text('MARK READ'));
      await tester.pumpAndSettle();

      expect(mockRepo.markedReadIds, contains('notif-uuid'));
      expect(notificationProvider.unreadCount, 0);

      // Switch back to All and open detail sheet
      await tester.tap(find.text('All (2)'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Order Delivered'));
      await tester.pumpAndSettle();

      expect(find.text('View Details'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
    });
  });

  group('Transaction & Action Push Notification Dispatch Tests', () {
    late MockNotificationRepository mockRepo;

    setUp(() {
      mockRepo = MockNotificationRepository();
      NotificationService()
        ..resetStateForTesting()
        ..setRepositoryForTesting(mockRepo);
    });

    tearDown(() {
      NotificationService()
        ..resetStateForTesting()
        ..setRepositoryForTesting(NotificationRepositoryImpl());
    });

    test('isInsufficientBalanceError and notifyInsufficientWalletBalance target wallet route', () async {
      expect(
        NotificationService.isInsufficientBalanceError(
          Exception('Buyer has insufficient wallet balance'),
        ),
        isTrue,
      );
      expect(
        NotificationService.isInsufficientBalanceError(
          Exception('Connection timeout while reaching gateway'),
        ),
        isFalse,
      );

      final ok = await NotificationService().notifyInsufficientWalletBalance(
        receiverUserId: 'buyer-42',
        contextLabel: 'Miniket Rice',
        requiredAmount: 4500,
        negotiationId: 'neg-1',
        productId: 'prod-1',
        authToken: 'jwt',
      );
      expect(ok, isTrue);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'buyer-42');
      expect(
        mockRepo.lastSentPayload?['title'],
        'Insufficient Wallet Balance ⚠️',
      );
      expect(
        mockRepo.lastSentPayload?['message'],
        contains('৳4500 needed'),
      );
      expect(
        mockRepo.lastSentPayload?['additional_data']?['path'],
        '/wallet',
      );
      expect(
        mockRepo.lastSentPayload?['additional_data']?['type'],
        'wallet_recharge',
      );
    });

    test('NegotiationProvider sends Reply, Accept, Decline to counterparty and alerts buyer on insufficient balance', () async {
      final baseNeg = Negotiation(
        id: 'neg-1',
        productId: 'prod-1',
        buyerId: 'buyer-1',
        farmerId: 'farmer-1',
        status: NegotiationStatus.pending,
        offerPrice: 50,
        quantity: 100,
        productName: 'Deshi Onion',
      );
      final repo = _FakeActionBuyerRepository(
        negotiation: baseNeg,
      );
      final provider = NegotiationProvider(buyerRepository: repo);

      // Farmer replies -> must notify buyer-1, NOT farmer-1
      await provider.submitOffer(
        negotiationId: 'neg-1',
        amount: 55,
        quantity: 100,
        note: 'Counter offer',
        senderId: 'farmer-1',
        token: 'jwt',
      );
      await Future<void>.delayed(Duration.zero);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'buyer-1');
      expect(mockRepo.lastSentPayload?['title'], 'New Counter Offer 💬');

      // Buyer replies -> must notify farmer-1
      await provider.submitOffer(
        negotiationId: 'neg-1',
        amount: 52,
        senderId: 'buyer-1',
        token: 'jwt',
      );
      await Future<void>.delayed(Duration.zero);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'farmer-1');

      // Buyer accepts -> must notify farmer-1
      await provider.acceptNegotiationDeal(
        negotiationId: 'neg-1',
        senderId: 'buyer-1',
        actedByFarmer: false,
        token: 'jwt',
      );
      await Future<void>.delayed(Duration.zero);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'farmer-1');
      expect(mockRepo.lastSentPayload?['title'], 'Negotiation Accepted ✅');

      // Buyer declines -> must notify farmer-1
      await provider.rejectNegotiationDeal(
        negotiationId: 'neg-1',
        senderId: 'buyer-1',
        actedByFarmer: false,
        token: 'jwt',
      );
      await Future<void>.delayed(Duration.zero);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'farmer-1');
      expect(mockRepo.lastSentPayload?['title'], 'Negotiation Declined');

      // Farmer accepts when buyer wallet is insufficient -> notifies buyer wallet
      repo.failAcceptWithInsufficientBalance = true;
      await expectLater(
        () => provider.acceptNegotiationDeal(
          negotiationId: 'neg-1',
          senderId: 'farmer-1',
          actedByFarmer: true,
          buyerId: 'buyer-1',
          farmerId: 'farmer-1',
          productName: 'Deshi Onion',
          requiredAmount: 5200,
          token: 'jwt',
        ),
        throwsException,
      );
      await Future<void>.delayed(Duration.zero);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'buyer-1');
      expect(
        mockRepo.lastSentPayload?['title'],
        'Insufficient Wallet Balance ⚠️',
      );
      expect(
        mockRepo.lastSentPayload?['additional_data']?['path'],
        '/wallet',
      );
    });

    test('DemandProvider.placeBid notifies farmer and outbid previous highest bidder', () async {
      final repo = _FakeActionBuyerRepository(
        negotiation: Negotiation(
          id: 'neg-0',
          productId: 'prod-1',
          buyerId: 'buyer-1',
          farmerId: 'farmer-1',
          status: NegotiationStatus.pending,
        ),
      );
      final demandProvider = DemandProvider(buyerRepository: repo);
      demandProvider.addBid(
        Bid(
          id: 'bid-1',
          productId: 'auc-1',
          buyerId: 'buyer-prev',
          amount: 120,
          createdAt: DateTime.now(),
        ),
      );

      repo.nextBid = Bid(
        id: 'bid-2',
        productId: 'auc-1',
        buyerId: 'buyer-new',
        amount: 140,
        createdAt: DateTime.now(),
      );

      await demandProvider.placeBid(
        productId: 'auc-1',
        amount: 140,
        farmerId: 'farmer-9',
        productName: 'Mango Himsagar',
        buyerName: 'Rahim',
        token: 'jwt',
      );
      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.sentPayloads.length, 2);
      expect(
        mockRepo.sentPayloads.any(
          (p) =>
              p['receiver_uuid'] == 'farmer-9' &&
              p['title'] == 'New Auction Bid 🔨',
        ),
        isTrue,
      );
      expect(
        mockRepo.sentPayloads.any(
          (p) =>
              p['receiver_uuid'] == 'buyer-prev' &&
              p['title'] == 'Outbid Alert 🔔',
        ),
        isTrue,
      );
    });

    test('OrderProvider deliverOrder & cancelOrder notify counterparty (and both parties for admin)', () async {
      final fakeOrder = Order(
        id: 'ord-1',
        buyerId: 'buyer-1',
        farmerId: 'farmer-1',
        finalPrice: 2000,
        quantity: 40,
        commission: 40,
        status: OrderStatus.dispatched,
        product: const OrderProductInfo(id: 'p-1', productName: 'Potato'),
      );
      final orderProvider = OrderProvider(
        walletRepository: _FakeActionWalletRepository(fakeOrder),
      );

      // Farmer marks delivered -> buyer-1 notified
      await orderProvider.deliverOrder(
        orderId: 'ord-1',
        actorUserId: 'farmer-1',
        token: 'jwt',
      );
      await Future<void>.delayed(Duration.zero);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'buyer-1');
      expect(mockRepo.lastSentPayload?['title'], 'Order Delivered ✅');

      // Buyer cancels -> farmer-1 notified
      mockRepo.sentPayloads.clear();
      await orderProvider.cancelOrder(
        orderId: 'ord-1',
        actorUserId: 'buyer-1',
        token: 'jwt',
      );
      await Future<void>.delayed(Duration.zero);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'farmer-1');
      expect(mockRepo.lastSentPayload?['title'], 'Order Cancelled ❌');

      // Admin cancels -> both buyer-1 and farmer-1 notified
      mockRepo.sentPayloads.clear();
      await orderProvider.cancelOrder(
        orderId: 'ord-1',
        actorUserId: 'admin-99',
        token: 'jwt',
      );
      await Future<void>.delayed(Duration.zero);
      final targets =
          mockRepo.sentPayloads.map((p) => p['receiver_uuid']).toSet();
      expect(targets, equals({'buyer-1', 'farmer-1'}));
    });

    test('AdminWalletProvider and AdminUserProvider dispatch verification & moderation alerts', () async {
      final fakeAdmin = _FakeAdminRemoteDataSource();
      final adminWallet = AdminWalletProvider(dataSource: fakeAdmin);
      final adminUser = AdminUserProvider(dataSource: fakeAdmin);

      final reqOk = await adminWallet.verifyRequest(
        requestId: 'req-1',
        status: 'approved',
        token: 'jwt',
      );
      expect(reqOk, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'wallet-user-1');
      expect(mockRepo.lastSentPayload?['title'], 'Deposit Approved ✅');
      expect(
        mockRepo.lastSentPayload?['additional_data']?['path'],
        '/wallet',
      );

      final kycOk = await adminUser.verifyUser(
        userId: 'user-77',
        isVerified: true,
        token: 'jwt',
      );
      expect(kycOk, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'user-77');
      expect(mockRepo.lastSentPayload?['title'], 'Account Verified ✅');

      final banOk = await adminUser.banUser(
        userId: 'user-77',
        isBanned: true,
        reason: 'Policy violation',
        token: 'jwt',
      );
      expect(banOk, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(mockRepo.lastSentPayload?['receiver_uuid'], 'user-77');
      expect(mockRepo.lastSentPayload?['title'], 'Account Suspended ⛔');
    });
  });
}

class _FakeActionBuyerRepository implements BuyerRepository {
  final Negotiation negotiation;
  bool failAcceptWithInsufficientBalance = false;
  Bid? nextBid;

  _FakeActionBuyerRepository({required this.negotiation});

  @override
  Future<Negotiation> submitNegotiationOffer({
    required String negotiationId,
    required double amount,
    double? quantity,
    String? note,
    String? token,
  }) async {
    return negotiation.copyWith(offerPrice: amount);
  }

  @override
  Future<Negotiation> acceptNegotiation({
    required String negotiationId,
    String? token,
  }) async {
    if (failAcceptWithInsufficientBalance) {
      throw Exception('Insufficient balance in buyer wallet');
    }
    return negotiation.copyWith(status: NegotiationStatus.accepted);
  }

  @override
  Future<Negotiation> rejectNegotiation({
    required String negotiationId,
    String? token,
  }) async {
    return negotiation.copyWith(status: NegotiationStatus.rejected);
  }

  @override
  Future<Bid> createBid({
    required CreateBidRequestModel request,
    String? token,
  }) async {
    return nextBid!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeActionWalletRepository implements WalletRepository {
  final Order order;

  _FakeActionWalletRepository(this.order);

  @override
  Future<Order> deliverOrder({
    required String orderId,
    String? token,
  }) async {
    return order.copyWith(status: OrderStatus.delivered);
  }

  @override
  Future<Order> cancelOrder({
    required String orderId,
    String? token,
  }) async {
    return order.copyWith(status: OrderStatus.cancelled);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAdminRemoteDataSource implements AdminRemoteDataSource {
  @override
  Future<AdminWalletRequestModel?> verifyWalletRequest({
    required String requestId,
    required String status,
    String? transactionId,
    String? adminNote,
    String? token,
  }) async {
    return AdminWalletRequestModel(
      id: requestId,
      userId: 'wallet-user-1',
      userName: 'Karim',
      userPhone: '01700000000',
      type: 'deposit',
      status: status,
      amount: 3000,
    );
  }

  @override
  Future<AdminWalletsResponseModel> getWallets({
    String status = 'active',
    int page = 1,
    int limit = 20,
    String? token,
  }) =>
      Future.error('skip-refresh');

  @override
  Future<bool> verifyUser({
    required String userId,
    required bool isVerified,
    String? reason,
    String? token,
  }) async =>
      true;

  @override
  Future<bool> banUser({
    required String userId,
    required bool isBanned,
    String? reason,
    String? token,
  }) async =>
      true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
