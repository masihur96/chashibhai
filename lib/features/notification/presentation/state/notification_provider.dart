import 'package:flutter/material.dart';

import '../../../../core/models/models.dart';
import '../../data/datasources/notification_remote_data_source.dart';
import '../../data/repositories/notification_repository_impl.dart';
import '../../domain/repositories/notification_repository.dart';
import '../../domain/usecases/delete_notification_usecase.dart';
import '../../domain/usecases/get_notifications_unread_count_usecase.dart';
import '../../domain/usecases/get_notifications_usecase.dart';
import '../../domain/usecases/mark_all_notifications_as_read_usecase.dart';
import '../../domain/usecases/mark_notification_as_read_usecase.dart';
import '../../domain/usecases/register_fcm_token_usecase.dart';
import '../../domain/usecases/send_fcm_notification_usecase.dart';
import '../../domain/usecases/subscribe_fcm_topic_usecase.dart';
import '../../domain/usecases/unsubscribe_fcm_topic_usecase.dart';

class NotificationProvider extends ChangeNotifier {
  final NotificationRepository _repository;
  final GetNotificationsUseCase _getNotificationsUseCase;
  final GetNotificationsUnreadCountUseCase _getNotificationsUnreadCountUseCase;
  final MarkNotificationAsReadUseCase _markNotificationAsReadUseCase;
  final MarkAllNotificationsAsReadUseCase _markAllNotificationsAsReadUseCase;
  final DeleteNotificationUseCase _deleteNotificationUseCase;
  final RegisterFcmTokenUseCase _registerFcmTokenUseCase;
  final SubscribeFcmTopicUseCase _subscribeFcmTopicUseCase;
  final UnsubscribeFcmTopicUseCase _unsubscribeFcmTopicUseCase;
  final SendFcmNotificationUseCase _sendFcmNotificationUseCase;

  /// Default cURL bearer token for notifications
  static const String defaultNotificationToken =
      NotificationRemoteDataSourceImpl.defaultFallbackToken;

  List<AppNotification> _notifications = [];
  bool _isLoading = false;
  String? _errorMessage;

  int _unreadCount = 0;
  bool _isLoadingUnreadCount = false;

  // Active filters matching user cURL defaults
  int _page = 1;
  final int _limit = 20;
  int _total = 0;
  int _totalPages = 1;
  bool _isLoadingMore = false;
  bool? _filterIsRead = true; // default true matching cURL
  String _filterType = 'all'; // default 'all' matching cURL

  bool _isMarkingRead = false;
  bool _isDeleting = false;

  NotificationProvider({
    NotificationRepository? repository,
    GetNotificationsUseCase? getNotificationsUseCase,
    GetNotificationsUnreadCountUseCase? getNotificationsUnreadCountUseCase,
    MarkNotificationAsReadUseCase? markNotificationAsReadUseCase,
    MarkAllNotificationsAsReadUseCase? markAllNotificationsAsReadUseCase,
    DeleteNotificationUseCase? deleteNotificationUseCase,
    RegisterFcmTokenUseCase? registerFcmTokenUseCase,
    SubscribeFcmTopicUseCase? subscribeFcmTopicUseCase,
    UnsubscribeFcmTopicUseCase? unsubscribeFcmTopicUseCase,
    SendFcmNotificationUseCase? sendFcmNotificationUseCase,
  })  : _repository = repository ?? NotificationRepositoryImpl(),
        _getNotificationsUseCase = getNotificationsUseCase ??
            GetNotificationsUseCase(repository ?? NotificationRepositoryImpl()),
        _getNotificationsUnreadCountUseCase = getNotificationsUnreadCountUseCase ??
            GetNotificationsUnreadCountUseCase(repository ?? NotificationRepositoryImpl()),
        _markNotificationAsReadUseCase = markNotificationAsReadUseCase ??
            MarkNotificationAsReadUseCase(repository ?? NotificationRepositoryImpl()),
        _markAllNotificationsAsReadUseCase = markAllNotificationsAsReadUseCase ??
            MarkAllNotificationsAsReadUseCase(repository ?? NotificationRepositoryImpl()),
        _deleteNotificationUseCase = deleteNotificationUseCase ??
            DeleteNotificationUseCase(repository ?? NotificationRepositoryImpl()),
        _registerFcmTokenUseCase = registerFcmTokenUseCase ??
            RegisterFcmTokenUseCase(repository ?? NotificationRepositoryImpl()),
        _subscribeFcmTopicUseCase = subscribeFcmTopicUseCase ??
            SubscribeFcmTopicUseCase(repository ?? NotificationRepositoryImpl()),
        _unsubscribeFcmTopicUseCase = unsubscribeFcmTopicUseCase ??
            UnsubscribeFcmTopicUseCase(repository ?? NotificationRepositoryImpl()),
        _sendFcmNotificationUseCase = sendFcmNotificationUseCase ??
            SendFcmNotificationUseCase(repository ?? NotificationRepositoryImpl());

  // Getters
  NotificationRepository get repository => _repository;
  List<AppNotification> get notifications => _notifications;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  int get unreadCount => _unreadCount > 0
      ? _unreadCount
      : _notifications.where((n) => !n.isRead).length;
  bool get isLoadingUnreadCount => _isLoadingUnreadCount;

  int get page => _page;
  int get limit => _limit;
  int get total => _total;
  int get totalPages => _totalPages;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _page < _totalPages;
  bool? get filterIsRead => _filterIsRead;
  String get filterType => _filterType;
  bool get isMarkingRead => _isMarkingRead;
  bool get isDeleting => _isDeleting;

  /// Returns the current active cURL URL string for UI display / transparency
  String get currentCurlQueryString {
    final params = <String>[
      'page=$_page',
      'limit=$_limit',
    ];
    if (_filterIsRead != null) {
      params.add('isRead=$_filterIsRead');
    }
    if (_filterType.isNotEmpty) {
      params.add('type=$_filterType');
    }
    return '/api/v1/notifications?${params.join('&')}';
  }

  void setFilterIsRead(bool? value) {
    if (_filterIsRead == value) return;
    _filterIsRead = value;
    _page = 1;
    notifyListeners();
    fetchNotifications();
  }

  void setFilterType(String type) {
    if (_filterType == type) return;
    _filterType = type;
    _page = 1;
    notifyListeners();
    fetchNotifications();
  }

  void resetFilters() {
    _filterIsRead = true;
    _filterType = 'all';
    _page = 1;
    notifyListeners();
    fetchNotifications();
  }

  /// Sets notifications directly (useful for tests and mocks)
  void setNotifications(List<AppNotification> list) {
    _notifications = list;
    _unreadCount = _notifications.where((n) => !n.isRead).length;
    notifyListeners();
  }

  /// Sets unread count directly (useful for tests and mocks)
  void setUnreadCount(int count) {
    _unreadCount = count;
    notifyListeners();
  }

  /// Fetches unread count using GET /api/v1/notifications/unread-count
  Future<int> fetchUnreadCount({String? token}) async {
    _isLoadingUnreadCount = true;
    notifyListeners();

    try {
      final count = await _getNotificationsUnreadCountUseCase(
        token: token,
      );
      _unreadCount = count;
      return _unreadCount;
    } catch (e) {
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] fetchUnreadCount error: $e');
      return _unreadCount;
    } finally {
      _isLoadingUnreadCount = false;
      notifyListeners();
    }
  }

  /// Fetches notifications using GET /api/v1/notifications?page=1&limit=20&isRead=true&type=all
  Future<List<AppNotification>> fetchNotifications({
    int? page,
    int? limit,
    bool? isRead,
    String? type,
    String? token,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final targetPage = page ?? _page;
    final targetLimit = limit ?? _limit;
    final targetIsRead = isRead ?? _filterIsRead;
    final targetType = type ?? _filterType;

    try {
      final list = await _getNotificationsUseCase(
        page: targetPage,
        limit: targetLimit,
        isRead: targetIsRead,
        type: targetType,
        token: token,
      );

      _page = targetPage;
      _notifications = list;
      _totalPages = list.length >= targetLimit ? targetPage + 1 : targetPage;
      _total = list.length;

      // Silently fetch server unread-count as well
      try {
        fetchUnreadCount(token: token);
      } catch (_) {}

      return _notifications;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] fetchNotifications error: $e');
      return _notifications;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Marks a specific notification as read using PATCH /api/v1/notifications/:id/read
  Future<void> markAsRead(String notificationId, {String? token}) async {
    final idx = _notifications.indexWhere((n) => n.id == notificationId);
    if (idx >= 0 && !_notifications[idx].isRead) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true);
      if (_unreadCount > 0) _unreadCount--;
      notifyListeners();
    }

    try {
      await _markNotificationAsReadUseCase(
        notificationId: notificationId,
        token: token,
      );
    } catch (e) {
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] markAsRead error: $e');
    }
  }

  /// Marks all notifications as read using PATCH /api/v1/notifications/read-all
  Future<void> markAllAsRead({String? token}) async {
    _isMarkingRead = true;
    _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
    _unreadCount = 0;
    notifyListeners();

    try {
      await _markAllNotificationsAsReadUseCase(
        token: token,
      );
    } catch (e) {
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] markAllAsRead error: $e');
    } finally {
      _isMarkingRead = false;
      notifyListeners();
    }
  }

  /// Deletes a specific notification using DELETE /api/v1/notifications/:id
  Future<bool> deleteNotification(String notificationId, {String? token}) async {
    _isDeleting = true;
    notifyListeners();

    final idx = _notifications.indexWhere((n) => n.id == notificationId);
    AppNotification? removed;
    if (idx >= 0) {
      removed = _notifications.removeAt(idx);
      if (!removed.isRead && _unreadCount > 0) {
        _unreadCount--;
      }
      notifyListeners();
    }

    try {
      final success = await _deleteNotificationUseCase(
        notificationId: notificationId,
        token: token,
      );
      return success;
    } catch (e) {
      // Revert if failed
      if (removed != null && idx >= 0) {
        _notifications.insert(idx, removed);
        if (!removed.isRead) _unreadCount++;
        notifyListeners();
      }
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] deleteNotification error: $e');
      return false;
    } finally {
      _isDeleting = false;
      notifyListeners();
    }
  }

  /// Loads the next page of notifications and appends them to the list.
  Future<List<AppNotification>> loadMoreNotifications({String? token}) async {
    if (_isLoadingMore || _isLoading || !hasMore) return _notifications;

    _isLoadingMore = true;
    notifyListeners();

    final nextPage = _page + 1;
    try {
      final more = await _getNotificationsUseCase(
        page: nextPage,
        limit: _limit,
        isRead: _filterIsRead,
        type: _filterType,
        token: token,
      );
      if (more.isNotEmpty) {
        final existingIds = _notifications.map((n) => n.id).toSet();
        final uniqueMore = more.where((n) => !existingIds.contains(n.id)).toList();
        _notifications = [..._notifications, ...uniqueMore];
        _page = nextPage;
        _totalPages = more.length >= _limit ? nextPage + 1 : nextPage;
        _total = _notifications.length;
      } else {
        _totalPages = _page;
      }
      return _notifications;
    } catch (e) {
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] loadMoreNotifications error: $e');
      return _notifications;
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  /// Registers or updates the authenticated user's FCM device token
  /// via POST /api/v1/notifications/fcm/token.
  Future<bool> registerFcmToken(String fcmToken, {String? authToken}) async {
    try {
      return await _registerFcmTokenUseCase(
        fcmToken: fcmToken,
        token: authToken,
      );
    } catch (e) {
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] registerFcmToken error: $e');
      return false;
    }
  }

  /// Subscribes device token(s) to a Firebase topic (defaults to userId)
  /// via POST /api/v1/notifications/fcm/topics/subscribe.
  Future<bool> subscribeToTopic({
    String? topic,
    String? userId,
    String? fcmToken,
    List<String>? fcmTokens,
    String? authToken,
  }) async {
    try {
      return await _subscribeFcmTopicUseCase(
        topic: topic,
        userId: userId,
        fcmToken: fcmToken,
        fcmTokens: fcmTokens,
        token: authToken,
      );
    } catch (e) {
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] subscribeToTopic error: $e');
      return false;
    }
  }

  /// Unsubscribes device token(s) from a Firebase topic (defaults to userId)
  /// via POST /api/v1/notifications/fcm/topics/unsubscribe.
  Future<bool> unsubscribeFromTopic({
    String? topic,
    String? userId,
    String? fcmToken,
    List<String>? fcmTokens,
    String? authToken,
  }) async {
    try {
      return await _unsubscribeFcmTopicUseCase(
        topic: topic,
        userId: userId,
        fcmToken: fcmToken,
        fcmTokens: fcmTokens,
        token: authToken,
      );
    } catch (e) {
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] unsubscribeFromTopic error: $e');
      return false;
    }
  }

  /// Sends a Firebase push notification via POST /api/v1/notifications/fcm/send.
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
      return await _sendFcmNotificationUseCase(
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
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] sendPushNotification error: $e');
      return false;
    }
  }
}
