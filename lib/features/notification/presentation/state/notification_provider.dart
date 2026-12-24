import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/models/models.dart';
import '../../../../services/notification_service.dart';
import '../../data/datasources/notification_remote_data_source.dart';
import '../../data/repositories/notification_repository_impl.dart';
import '../../domain/repositories/notification_repository.dart';
import '../../domain/usecases/get_notifications_usecase.dart';
import '../../domain/usecases/mark_notification_as_read_usecase.dart';
import '../../domain/usecases/register_fcm_token_usecase.dart';
import '../../domain/usecases/send_notification_usecase.dart';
import '../../domain/usecases/send_test_notification_usecase.dart';

class NotificationProvider extends ChangeNotifier {
  final NotificationRepository _repository;
  final GetNotificationsUseCase _getNotificationsUseCase;
  final MarkNotificationAsReadUseCase _markNotificationAsReadUseCase;
  final RegisterFcmTokenUseCase _registerFcmTokenUseCase;
  final SendNotificationUseCase _sendNotificationUseCase;
  final SendTestNotificationUseCase _sendTestNotificationUseCase;

  StreamSubscription<AppNotification>? _foregroundSubscription;

  List<AppNotification> _allNotifications = [];
  bool _isLoading = false;
  bool _isMarkingRead = false;
  bool _isSendingTest = false;
  String? _errorMessage;

  // Client-side filters over GET /api/v1/notifications response
  bool? _filterIsRead; // null = all, false = unread, true = read
  String _filterType = 'all';

  NotificationProvider({
    NotificationRepository? repository,
    GetNotificationsUseCase? getNotificationsUseCase,
    MarkNotificationAsReadUseCase? markNotificationAsReadUseCase,
    RegisterFcmTokenUseCase? registerFcmTokenUseCase,
    SendNotificationUseCase? sendNotificationUseCase,
    SendTestNotificationUseCase? sendTestNotificationUseCase,
    bool bindForegroundStream = true,
  })  : _repository = repository ?? NotificationRepositoryImpl(),
        _getNotificationsUseCase = getNotificationsUseCase ??
            GetNotificationsUseCase(repository ?? NotificationRepositoryImpl()),
        _markNotificationAsReadUseCase = markNotificationAsReadUseCase ??
            MarkNotificationAsReadUseCase(
              repository ?? NotificationRepositoryImpl(),
            ),
        _registerFcmTokenUseCase = registerFcmTokenUseCase ??
            RegisterFcmTokenUseCase(repository ?? NotificationRepositoryImpl()),
        _sendNotificationUseCase = sendNotificationUseCase ??
            SendNotificationUseCase(repository ?? NotificationRepositoryImpl()),
        _sendTestNotificationUseCase = sendTestNotificationUseCase ??
            SendTestNotificationUseCase(
              repository ?? NotificationRepositoryImpl(),
            ) {
    if (bindForegroundStream) {
      _foregroundSubscription =
          NotificationService().onForegroundAppNotification.listen(
        onIncomingNotification,
      );
    }
  }

  // Getters
  NotificationRepository get repository => _repository;
  List<AppNotification> get allNotifications =>
      List.unmodifiable(_allNotifications);

  List<AppNotification> get notifications {
    return _allNotifications.where((item) {
      if (_filterIsRead != null && item.isRead != _filterIsRead) {
        return false;
      }
      if (_filterType != 'all') {
        final rawLower = item.typeString?.toLowerCase() ?? '';
        if (item.type.name != _filterType && rawLower != _filterType) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  bool get isLoading => _isLoading;
  bool get isMarkingRead => _isMarkingRead;
  bool get isSendingTest => _isSendingTest;
  String? get errorMessage => _errorMessage;

  int get unreadCount => _allNotifications.where((n) => !n.isRead).length;
  int get total => _allNotifications.length;
  bool? get filterIsRead => _filterIsRead;
  String get filterType => _filterType;

  void setFilterIsRead(bool? value) {
    if (_filterIsRead == value) return;
    _filterIsRead = value;
    notifyListeners();
  }

  void setFilterType(String type) {
    if (_filterType == type) return;
    _filterType = type;
    notifyListeners();
  }

  void resetFilters() {
    _filterIsRead = null;
    _filterType = 'all';
    notifyListeners();
  }

  /// Sets notifications directly (useful for tests and foreground syncing).
  void setNotifications(List<AppNotification> list) {
    _allNotifications = _sortedCopy(list);
    notifyListeners();
  }

  /// Prepends a newly received foreground push notification to the list.
  void onIncomingNotification(AppNotification notification) {
    final existingIdx =
        _allNotifications.indexWhere((n) => n.id == notification.id);
    final updated = List<AppNotification>.from(_allNotifications);
    if (existingIdx >= 0) {
      updated[existingIdx] = notification;
    } else {
      updated.insert(0, notification);
    }
    _allNotifications = updated;
    notifyListeners();
  }

  void clearNotifications() {
    _allNotifications = [];
    _errorMessage = null;
    _filterIsRead = null;
    _filterType = 'all';
    notifyListeners();
  }

  List<AppNotification> _sortedCopy(List<AppNotification> items) {
    final sorted = List<AppNotification>.from(items);
    sorted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted;
  }

  /// Fetches notification history using `GET /api/v1/notifications`.
  Future<List<AppNotification>> fetchNotifications({String? token}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final list = await _getNotificationsUseCase(token: token);
      _allNotifications = _sortedCopy(list);
      return _allNotifications;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] fetchNotifications error: $e');
      return _allNotifications;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Refreshes notification history silently without displaying a loading spinner.
  Future<int> fetchUnreadCount({String? token}) async {
    try {
      final list = await _getNotificationsUseCase(token: token);
      _allNotifications = _sortedCopy(list);
      _errorMessage = null;
      notifyListeners();
    } catch (e) {
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] fetchUnreadCount error: $e');
    }
    return unreadCount;
  }

  /// Marks a specific notification as read using `PATCH /api/v1/notifications/{id}/read`.
  Future<bool> markAsRead(String notificationId, {String? token}) async {
    final idx = _allNotifications.indexWhere((n) => n.id == notificationId);
    AppNotification? previous;
    if (idx >= 0 && !_allNotifications[idx].isRead) {
      previous = _allNotifications[idx];
      _allNotifications = [
        ..._allNotifications.sublist(0, idx),
        previous.copyWith(isRead: true),
        ..._allNotifications.sublist(idx + 1),
      ];
      NotificationService().markAsRead(notificationId);
      notifyListeners();
    }

    try {
      final success = await _markNotificationAsReadUseCase(
        notificationId: notificationId,
        token: token,
      );
      if (!success && previous != null) {
        final revertIdx =
            _allNotifications.indexWhere((n) => n.id == notificationId);
        if (revertIdx >= 0) {
          _allNotifications = [
            ..._allNotifications.sublist(0, revertIdx),
            previous,
            ..._allNotifications.sublist(revertIdx + 1),
          ];
          notifyListeners();
        }
      }
      return success;
    } catch (e) {
      if (previous != null) {
        final revertIdx =
            _allNotifications.indexWhere((n) => n.id == notificationId);
        if (revertIdx >= 0) {
          _allNotifications = [
            ..._allNotifications.sublist(0, revertIdx),
            previous,
            ..._allNotifications.sublist(revertIdx + 1),
          ];
          notifyListeners();
        }
      }
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] markAsRead error: $e');
      return false;
    }
  }

  /// Marks all currently unread notifications as read via `PATCH /api/v1/notifications/{id}/read`.
  Future<bool> markAllAsRead({String? token}) async {
    final unreadItems = _allNotifications.where((n) => !n.isRead).toList();
    if (unreadItems.isEmpty) return true;

    _isMarkingRead = true;
    final previousList = List<AppNotification>.from(_allNotifications);
    _allNotifications =
        _allNotifications.map((n) => n.copyWith(isRead: true)).toList();
    NotificationService().markAllAsRead();
    notifyListeners();

    try {
      final results = await Future.wait(
        unreadItems.map(
          (item) => _markNotificationAsReadUseCase(
            notificationId: item.id,
            token: token,
          ),
        ),
      );
      final failedIds = <String>{};
      for (var i = 0; i < unreadItems.length; i++) {
        if (!results[i]) {
          failedIds.add(unreadItems[i].id);
        }
      }
      if (failedIds.isNotEmpty) {
        _allNotifications = previousList
            .map((item) =>
                failedIds.contains(item.id) ? item : item.copyWith(isRead: true))
            .toList();
        return false;
      }
      return true;
    } catch (e) {
      _allNotifications = previousList;
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] markAllAsRead error: $e');
      return false;
    } finally {
      _isMarkingRead = false;
      notifyListeners();
    }
  }

  /// Registers FCM token and subscribes to topics via `POST /api/v1/notifications/fcm-token`.
  Future<bool> registerFcmToken({
    String? fcmToken,
    String? deviceType,
    String? userId,
    List<String>? topics,
    String? authToken,
  }) async {
    try {
      return await _registerFcmTokenUseCase(
        fcmToken: fcmToken,
        deviceType: deviceType ?? NotificationRemoteDataSourceImpl.resolveDeviceType(),
        userId: userId,
        topics: topics,
        token: authToken,
      );
    } catch (e) {
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] registerFcmToken error: $e');
      return false;
    }
  }

  /// Sends a notification to a user UUID or topic via `POST /api/v1/notifications/send`.
  Future<bool> sendNotification({
    required String receiverUuid,
    required String title,
    required String message,
    Map<String, dynamic>? additionalData,
    String? image,
    String? authToken,
  }) async {
    try {
      return await _sendNotificationUseCase(
        receiverUuid: receiverUuid,
        title: title,
        message: message,
        additionalData: additionalData,
        image: image,
        token: authToken,
      );
    } catch (e) {
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] sendNotification error: $e');
      return false;
    }
  }

  /// Sends a public test notification via `POST /api/v1/notifications/send-test`.
  Future<bool> sendTestNotification({String? authToken}) async {
    _isSendingTest = true;
    notifyListeners();
    try {
      final ok = await _sendTestNotificationUseCase(token: authToken);
      if (ok) {
        // Refresh history if user is authenticated so the test notification appears if persisted
        try {
          final list = await _getNotificationsUseCase(token: authToken);
          _allNotifications = _sortedCopy(list);
        } catch (_) {}
      }
      return ok;
    } catch (e) {
      debugPrint('⚠️ [NOTIFICATION_PROVIDER] sendTestNotification error: $e');
      return false;
    } finally {
      _isSendingTest = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _foregroundSubscription?.cancel();
    super.dispose();
  }
}
