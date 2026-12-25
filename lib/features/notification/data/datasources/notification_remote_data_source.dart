import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../../configs/network/api_logger.dart';
import '../../../../core/constants/api_path.dart';
import '../../../../core/models/models.dart';
import '../../../../core/services/token_refresh_service.dart';
import '../../../../core/utils/storage_service.dart';
import '../models/register_fcm_token_request_model.dart';
import '../models/send_notification_request_model.dart';

abstract class NotificationRemoteDataSource {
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

class _HttpCallResult {
  final int statusCode;
  final String rawBody;
  final dynamic decodedJson;

  const _HttpCallResult({
    required this.statusCode,
    required this.rawBody,
    required this.decodedJson,
  });

  bool get isSuccess => statusCode >= 200 && statusCode < 300;
}

class NotificationRemoteDataSourceImpl implements NotificationRemoteDataSource {
  final HttpClient _client;

  NotificationRemoteDataSourceImpl({HttpClient? client})
      : _client = client ?? HttpClient() {
    _client.connectionTimeout = const Duration(seconds: 15);
  }

  static String resolveDeviceType() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.macOS:
        return 'macos';
      case TargetPlatform.windows:
        return 'windows';
      case TargetPlatform.linux:
        return 'linux';
      case TargetPlatform.fuchsia:
        return 'fuchsia';
    }
  }

  Future<String?> _resolveToken(String? explicitToken) async {
    if (explicitToken != null && explicitToken.trim().isNotEmpty) {
      return explicitToken.trim();
    }
    try {
      final stored = await StorageService().getAccessToken();
      if (stored != null && stored.trim().isNotEmpty) {
        return stored.trim();
      }
    } catch (_) {}
    return null;
  }

  Future<String?> _attemptRefreshToken() async {
    try {
      return await TokenRefreshManager().refresh(client: _client);
    } catch (_) {
      return null;
    }
  }

  String _extractErrorMessage(
    dynamic decodedJson,
    int statusCode,
    String fallbackPrefix,
  ) {
    if (decodedJson is Map) {
      final err = decodedJson['error'] ?? decodedJson['message'];
      if (err is List) {
        return err.map((e) => e.toString()).join('; ');
      }
      if (err != null && err.toString().trim().isNotEmpty) {
        return err.toString();
      }
    }
    return '$fallbackPrefix (Status: $statusCode)';
  }

  /// Executes an HTTP request with optional bearer authentication,
  /// automatic 401 token refresh + retry, and structured API logging.
  Future<_HttpCallResult> _sendRequest({
    required String method,
    required Uri uri,
    Map<String, dynamic>? body,
    String? explicitToken,
    bool requiresAuth = true,
  }) async {
    String? resolvedToken = await _resolveToken(explicitToken);
    if (requiresAuth && (resolvedToken == null || resolvedToken.isEmpty)) {
      throw Exception('Authentication required for $method ${uri.path}');
    }

    final hasBody = body != null;
    final encodedBody = hasBody ? jsonEncode(body) : null;

    Map<String, String> buildHeaders(String? authToken) => {
          'accept': 'application/json',
          if (hasBody) 'content-type': 'application/json',
          if (authToken != null && authToken.isNotEmpty)
            'Authorization': 'Bearer $authToken',
        };

    Future<HttpClientResponse> dispatch(Map<String, String> headers) async {
      final req = await _client.openUrl(method.toUpperCase(), uri);
      headers.forEach((key, value) => req.headers.set(key, value));
      if (encodedBody != null) {
        req.add(utf8.encode(encodedBody));
      }
      return req.close();
    }

    var headers = buildHeaders(resolvedToken);
    ApiLogger.logRequest(
      method: method,
      uri: uri,
      headers: headers,
      body: body,
    );

    final stopwatch = Stopwatch()..start();
    try {
      var response = await dispatch(headers);
      stopwatch.stop();
      var responseBody = await response.transform(utf8.decoder).join();
      var decodedJson = _tryDecodeJson(responseBody);

      if (response.statusCode == 401 && requiresAuth) {
        final newToken = await _attemptRefreshToken();
        if (newToken != null && newToken.isNotEmpty) {
          headers = buildHeaders(newToken);
          stopwatch
            ..reset()
            ..start();
          response = await dispatch(headers);
          stopwatch.stop();
          responseBody = await response.transform(utf8.decoder).join();
          decodedJson = _tryDecodeJson(responseBody);
        }
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        ApiLogger.logResponse(
          method: method,
          uri: uri,
          statusCode: response.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );
      } else {
        final err = _extractErrorMessage(
          decodedJson,
          response.statusCode,
          'Notification request failed',
        );
        ApiLogger.logError(
          method: method,
          uri: uri,
          statusCode: response.statusCode,
          duration: stopwatch.elapsed,
          error: err,
          body: responseBody,
        );
      }

      return _HttpCallResult(
        statusCode: response.statusCode,
        rawBody: responseBody,
        decodedJson: decodedJson,
      );
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      ApiLogger.logError(
        method: method,
        uri: uri,
        error: e.toString(),
      );
      rethrow;
    }
  }

  dynamic _tryDecodeJson(String body) {
    if (body.trim().isEmpty) return null;
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<AppNotification>> getNotifications({String? token}) async {
    final uri = Uri.parse(ApiPath.notifications);
    final result = await _sendRequest(
      method: 'GET',
      uri: uri,
      explicitToken: token,
      requiresAuth: true,
    );

    if (result.isSuccess) {
      return _parseNotificationsList(result.decodedJson);
    }

    throw Exception(
      _extractErrorMessage(
        result.decodedJson,
        result.statusCode,
        'Failed to fetch notifications',
      ),
    );
  }

  @override
  Future<bool> markAsRead({
    required String notificationId,
    String? token,
  }) async {
    try {
      final uri = Uri.parse(ApiPath.markNotificationRead(notificationId));
      final result = await _sendRequest(
        method: 'PATCH',
        uri: uri,
        explicitToken: token,
        requiresAuth: true,
      );
      return result.isSuccess;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> registerFcmToken({
    String? fcmToken,
    String? deviceType,
    String? userId,
    List<String>? topics,
    String? token,
  }) async {
    try {
      final request = RegisterFcmTokenRequestModel(
        token: fcmToken,
        deviceType: (deviceType != null && deviceType.trim().isNotEmpty)
            ? deviceType.trim()
            : resolveDeviceType(),
        userId: userId,
        topics: topics,
      );
      final result = await _sendRequest(
        method: 'POST',
        uri: Uri.parse(ApiPath.registerFcmToken),
        body: request.toJson(),
        explicitToken: token,
        requiresAuth: true,
      );
      if (result.isSuccess && result.decodedJson is Map) {
        final data = result.decodedJson['data'];
        if (data is Map && data['subscriptions'] is List) {
          final failedTopics = <String>[];
          for (final sub in data['subscriptions'] as List) {
            if (sub is Map && ((sub['failureCount'] as num?) ?? 0) > 0) {
              failedTopics.add('${sub['topic']}');
            }
          }
          if (failedTopics.isNotEmpty) {
            debugPrint(
              '⚠️ [FCM] Backend server-side topic subscription failed for '
              '${failedTopics.join(', ')} (device native FCM subscription remains active).',
            );
          }
        }
      }
      return result.isSuccess;
    } catch (_) {
      return false;
    }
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
    try {
      final request = SendNotificationRequestModel(
        receiverUuid: receiverUuid,
        title: title,
        message: message,
        additionalData: additionalData,
        image: image,
      );
      final result = await _sendRequest(
        method: 'POST',
        uri: Uri.parse(ApiPath.sendNotification),
        body: request.toJson(),
        explicitToken: token,
        requiresAuth: true,
      );
      return result.isSuccess;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> sendTestNotification({String? token}) async {
    try {
      final result = await _sendRequest(
        method: 'POST',
        uri: Uri.parse(ApiPath.sendTestNotification),
        explicitToken: token,
        requiresAuth: false,
      );
      return result.isSuccess;
    } catch (_) {
      return false;
    }
  }

  List<AppNotification> _parseNotificationsList(dynamic decodedJson) {
    if (decodedJson == null) return [];
    if (decodedJson is List) {
      return decodedJson
          .whereType<Map>()
          .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    if (decodedJson is Map) {
      final map = Map<String, dynamic>.from(decodedJson);
      final data = map['data'];
      if (data is List) {
        return data
            .whereType<Map>()
            .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      if (map['notifications'] is List) {
        return (map['notifications'] as List)
            .whereType<Map>()
            .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      if (data is Map && data['notifications'] is List) {
        return (data['notifications'] as List)
            .whereType<Map>()
            .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      if (data is Map) {
        return [AppNotification.fromJson(Map<String, dynamic>.from(data))];
      }
      if (map.containsKey('id') || map.containsKey('title')) {
        return [AppNotification.fromJson(map)];
      }
    }
    return [];
  }
}
