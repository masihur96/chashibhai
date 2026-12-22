import 'dart:convert';
import 'dart:io';

import '../../../../configs/network/api_logger.dart';
import '../../../../core/constants/api_path.dart';
import '../../../../core/models/models.dart';
import '../../../../core/services/token_refresh_service.dart';
import '../../../../core/utils/storage_service.dart';

abstract class NotificationRemoteDataSource {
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

class NotificationRemoteDataSourceImpl implements NotificationRemoteDataSource {
  final HttpClient _client;

  /// Default fallback token from user cURL specification
  static const String defaultFallbackToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIzOTVlMjQzOS0wOTlmLTQxZGEtYTczOS0wMTlmNWEwOGU1MDQiLCJwaG9uZSI6Ijg4MDE0MDcwNzAzMTEiLCJlbWFpbCI6IiIsInJvbGUiOiJidXllciIsImlhdCI6MTc5NTI2MzQwMiwiZXhwIjoxNzk1MjY0MzAyfQ.bBzXkK-A8EKBmCnQytF6bCoDBKdcIGIHrtU5Pey6Yqw';

  NotificationRemoteDataSourceImpl({HttpClient? client})
      : _client = client ?? HttpClient() {
    _client.connectionTimeout = const Duration(seconds: 15);
  }

  Future<String> _resolveToken(String? explicitToken) async {
    if (explicitToken != null && explicitToken.isNotEmpty) {
      return explicitToken;
    }
    try {
      final stored = await StorageService().getAccessToken();
      if (stored != null && stored.isNotEmpty) {
        return stored;
      }
    } catch (_) {}
    return defaultFallbackToken;
  }

  Future<String?> _attemptRefreshToken() async {
    try {
      return await TokenRefreshManager().refresh(client: _client);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<AppNotification>> getNotifications({
    int page = 1,
    int limit = 20,
    bool? isRead,
    String? type,
    String? token,
  }) async {
    final queryParams = <String, String>{
      'page': '$page',
      'limit': '$limit',
    };
    if (isRead != null) {
      queryParams['isRead'] = isRead.toString();
    }
    if (type != null && type.isNotEmpty) {
      queryParams['type'] = type;
    }

    final baseUri = Uri.parse(ApiPath.notifications);
    final uri = baseUri.replace(queryParameters: queryParams);
    final stopwatch = Stopwatch()..start();

    String resolvedToken = await _resolveToken(token);
    final headers = {
      'accept': 'application/json',
      'Authorization': 'Bearer $resolvedToken',
    };

    ApiLogger.logRequest(
      method: 'GET',
      uri: uri,
      headers: headers,
    );

    try {
      var httpRequest = await _client.getUrl(uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      var httpResponse = await httpRequest.close();
      stopwatch.stop();

      var responseBody = await httpResponse.transform(utf8.decoder).join();
      dynamic decodedJson;
      try {
        decodedJson = jsonDecode(responseBody);
      } catch (_) {
        decodedJson = null;
      }

      // Handle 401 auto refresh
      if (httpResponse.statusCode == 401) {
        final newToken = await _attemptRefreshToken();
        if (newToken != null && newToken.isNotEmpty) {
          resolvedToken = newToken;
          headers['Authorization'] = 'Bearer $resolvedToken';
          stopwatch.reset();
          stopwatch.start();

          httpRequest = await _client.getUrl(uri);
          headers.forEach((key, value) => httpRequest.headers.set(key, value));
          httpResponse = await httpRequest.close();
          stopwatch.stop();
          responseBody = await httpResponse.transform(utf8.decoder).join();
          try {
            decodedJson = jsonDecode(responseBody);
          } catch (_) {
            decodedJson = null;
          }
        }
      }

      if (httpResponse.statusCode >= 200 && httpResponse.statusCode < 300) {
        ApiLogger.logResponse(
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );

        return _parseNotificationsList(decodedJson);
      } else {
        final errorMsg = decodedJson is Map && decodedJson['error'] != null
            ? decodedJson['error'].toString()
            : decodedJson is Map && decodedJson['message'] != null
                ? decodedJson['message'].toString()
                : 'Failed to fetch notifications (Status: ${httpResponse.statusCode})';

        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMsg,
          body: responseBody,
        );
        throw Exception(errorMsg);
      }
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      rethrow;
    }
  }

  @override
  Future<int> getUnreadCount({String? token}) async {
    final uri = Uri.parse(ApiPath.notificationsUnreadCount);
    final stopwatch = Stopwatch()..start();

    String resolvedToken = await _resolveToken(token);
    final headers = {
      'accept': 'application/json',
      'Authorization': 'Bearer $resolvedToken',
    };

    ApiLogger.logRequest(
      method: 'GET',
      uri: uri,
      headers: headers,
    );

    try {
      var httpRequest = await _client.getUrl(uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      var httpResponse = await httpRequest.close();
      stopwatch.stop();

      var responseBody = await httpResponse.transform(utf8.decoder).join();
      dynamic decodedJson;
      try {
        decodedJson = jsonDecode(responseBody);
      } catch (_) {
        decodedJson = null;
      }

      if (httpResponse.statusCode == 401) {
        final newToken = await _attemptRefreshToken();
        if (newToken != null && newToken.isNotEmpty) {
          resolvedToken = newToken;
          headers['Authorization'] = 'Bearer $resolvedToken';
          stopwatch.reset();
          stopwatch.start();

          httpRequest = await _client.getUrl(uri);
          headers.forEach((key, value) => httpRequest.headers.set(key, value));
          httpResponse = await httpRequest.close();
          stopwatch.stop();
          responseBody = await httpResponse.transform(utf8.decoder).join();
          try {
            decodedJson = jsonDecode(responseBody);
          } catch (_) {
            decodedJson = null;
          }
        }
      }

      if (httpResponse.statusCode >= 200 && httpResponse.statusCode < 300) {
        ApiLogger.logResponse(
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );

        if (decodedJson is int) return decodedJson;
        if (decodedJson is num) return decodedJson.toInt();
        if (decodedJson is Map<String, dynamic>) {
          final countVal = decodedJson['unreadCount'] ??
              decodedJson['unread_count'] ??
              decodedJson['count'] ??
              decodedJson['total'] ??
              decodedJson['data']?['unreadCount'] ??
              decodedJson['data']?['unread_count'] ??
              decodedJson['data']?['count'] ??
              decodedJson['data'];
          if (countVal is num) return countVal.toInt();
          if (countVal != null) {
            final parsed = int.tryParse(countVal.toString());
            if (parsed != null) return parsed;
          }
        }
        return 0;
      } else {
        return 0;
      }
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      return 0;
    }
  }

  @override
  Future<bool> markAsRead({
    required String notificationId,
    String? token,
  }) async {
    final uri = Uri.parse(ApiPath.markNotificationRead(notificationId));
    final stopwatch = Stopwatch()..start();

    String resolvedToken = await _resolveToken(token);
    final headers = {
      'accept': '*/*',
      'Authorization': 'Bearer $resolvedToken',
    };

    ApiLogger.logRequest(
      method: 'PATCH',
      uri: uri,
      headers: headers,
    );

    try {
      var httpRequest = await _client.patchUrl(uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      var httpResponse = await httpRequest.close();
      stopwatch.stop();

      var responseBody = await httpResponse.transform(utf8.decoder).join();
      dynamic decodedJson;
      try {
        decodedJson = jsonDecode(responseBody);
      } catch (_) {
        decodedJson = null;
      }

      if (httpResponse.statusCode == 401) {
        final newToken = await _attemptRefreshToken();
        if (newToken != null && newToken.isNotEmpty) {
          resolvedToken = newToken;
          headers['Authorization'] = 'Bearer $resolvedToken';
          stopwatch.reset();
          stopwatch.start();

          httpRequest = await _client.patchUrl(uri);
          headers.forEach((key, value) => httpRequest.headers.set(key, value));
          httpResponse = await httpRequest.close();
          stopwatch.stop();
          responseBody = await httpResponse.transform(utf8.decoder).join();
          try {
            decodedJson = jsonDecode(responseBody);
          } catch (_) {
            decodedJson = null;
          }
        }
      }

      if (httpResponse.statusCode >= 200 && httpResponse.statusCode < 300) {
        ApiLogger.logResponse(
          method: 'PATCH',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );
        return true;
      }
      return false;
    } catch (_) {
      if (stopwatch.isRunning) stopwatch.stop();
      return false;
    }
  }

  @override
  Future<bool> markAllAsRead({
    String? token,
  }) async {
    final uri = Uri.parse(ApiPath.markAllNotificationsRead);
    final stopwatch = Stopwatch()..start();

    String resolvedToken = await _resolveToken(token);
    final headers = {
      'accept': '*/*',
      'Authorization': 'Bearer $resolvedToken',
    };

    ApiLogger.logRequest(
      method: 'PATCH',
      uri: uri,
      headers: headers,
    );

    try {
      var httpRequest = await _client.patchUrl(uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      var httpResponse = await httpRequest.close();
      stopwatch.stop();

      var responseBody = await httpResponse.transform(utf8.decoder).join();
      dynamic decodedJson;
      try {
        decodedJson = jsonDecode(responseBody);
      } catch (_) {
        decodedJson = null;
      }

      if (httpResponse.statusCode == 401) {
        final newToken = await _attemptRefreshToken();
        if (newToken != null && newToken.isNotEmpty) {
          resolvedToken = newToken;
          headers['Authorization'] = 'Bearer $resolvedToken';
          stopwatch.reset();
          stopwatch.start();

          httpRequest = await _client.patchUrl(uri);
          headers.forEach((key, value) => httpRequest.headers.set(key, value));
          httpResponse = await httpRequest.close();
          stopwatch.stop();
          responseBody = await httpResponse.transform(utf8.decoder).join();
          try {
            decodedJson = jsonDecode(responseBody);
          } catch (_) {
            decodedJson = null;
          }
        }
      }

      if (httpResponse.statusCode >= 200 && httpResponse.statusCode < 300) {
        ApiLogger.logResponse(
          method: 'PATCH',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );
        return true;
      }
      return false;
    } catch (_) {
      if (stopwatch.isRunning) stopwatch.stop();
      return false;
    }
  }

  @override
  Future<bool> deleteNotification({
    required String notificationId,
    String? token,
  }) async {
    final uri = Uri.parse(ApiPath.deleteNotification(notificationId));
    final stopwatch = Stopwatch()..start();

    String resolvedToken = await _resolveToken(token);
    final headers = {
      'accept': '*/*',
      'Authorization': 'Bearer $resolvedToken',
    };

    ApiLogger.logRequest(
      method: 'DELETE',
      uri: uri,
      headers: headers,
    );

    try {
      var httpRequest = await _client.deleteUrl(uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      var httpResponse = await httpRequest.close();
      stopwatch.stop();

      var responseBody = await httpResponse.transform(utf8.decoder).join();
      dynamic decodedJson;
      try {
        decodedJson = jsonDecode(responseBody);
      } catch (_) {
        decodedJson = null;
      }

      if (httpResponse.statusCode == 401) {
        final newToken = await _attemptRefreshToken();
        if (newToken != null && newToken.isNotEmpty) {
          resolvedToken = newToken;
          headers['Authorization'] = 'Bearer $resolvedToken';
          stopwatch.reset();
          stopwatch.start();

          httpRequest = await _client.deleteUrl(uri);
          headers.forEach((key, value) => httpRequest.headers.set(key, value));
          httpResponse = await httpRequest.close();
          stopwatch.stop();
          responseBody = await httpResponse.transform(utf8.decoder).join();
          try {
            decodedJson = jsonDecode(responseBody);
          } catch (_) {
            decodedJson = null;
          }
        }
      }

      if (httpResponse.statusCode >= 200 && httpResponse.statusCode < 300) {
        ApiLogger.logResponse(
          method: 'DELETE',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );
        return true;
      }
      return false;
    } catch (_) {
      if (stopwatch.isRunning) stopwatch.stop();
      return false;
    }
  }

  /// Shared POST JSON helper with bearer auth, 401 refresh retry, and logging.
  Future<bool> _postFcmJson({
    required String url,
    required Map<String, dynamic> body,
    String? token,
  }) async {
    final uri = Uri.parse(url);
    final stopwatch = Stopwatch()..start();
    final encodedBody = jsonEncode(body);

    String resolvedToken = await _resolveToken(token);
    final headers = {
      'accept': 'application/json',
      'content-type': 'application/json',
      'Authorization': 'Bearer $resolvedToken',
    };

    ApiLogger.logRequest(
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
    );

    try {
      Future<HttpClientResponse> sendRequest(Map<String, String> reqHeaders) async {
        final req = await _client.postUrl(uri);
        reqHeaders.forEach((key, value) => req.headers.set(key, value));
        req.add(utf8.encode(encodedBody));
        return req.close();
      }

      var httpResponse = await sendRequest(headers);
      stopwatch.stop();

      var responseBody = await httpResponse.transform(utf8.decoder).join();
      dynamic decodedJson;
      try {
        decodedJson = jsonDecode(responseBody);
      } catch (_) {
        decodedJson = null;
      }

      if (httpResponse.statusCode == 401) {
        final newToken = await _attemptRefreshToken();
        if (newToken != null && newToken.isNotEmpty) {
          resolvedToken = newToken;
          headers['Authorization'] = 'Bearer $resolvedToken';
          stopwatch.reset();
          stopwatch.start();
          httpResponse = await sendRequest(headers);
          stopwatch.stop();
          responseBody = await httpResponse.transform(utf8.decoder).join();
          try {
            decodedJson = jsonDecode(responseBody);
          } catch (_) {
            decodedJson = null;
          }
        }
      }

      if (httpResponse.statusCode >= 200 && httpResponse.statusCode < 300) {
        ApiLogger.logResponse(
          method: 'POST',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );
        return true;
      }

      final errorMsg = decodedJson is Map && decodedJson['error'] != null
          ? decodedJson['error'].toString()
          : decodedJson is Map && decodedJson['message'] != null
              ? decodedJson['message'].toString()
              : 'FCM request failed (Status: ${httpResponse.statusCode})';
      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        statusCode: httpResponse.statusCode,
        duration: stopwatch.elapsed,
        error: errorMsg,
        body: responseBody,
      );
      return false;
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        error: e.toString(),
      );
      return false;
    }
  }

  @override
  Future<bool> registerFcmToken({
    required String fcmToken,
    String? token,
  }) {
    return _postFcmJson(
      url: ApiPath.registerFcmToken,
      body: {'token': fcmToken},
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
    final payload = <String, dynamic>{
      if (topic != null && topic.isNotEmpty) 'topic': topic,
      if (userId != null && userId.isNotEmpty) 'userId': userId,
      if (fcmToken != null && fcmToken.isNotEmpty) 'token': fcmToken,
      if (fcmTokens != null && fcmTokens.isNotEmpty) 'tokens': fcmTokens,
    };
    return _postFcmJson(
      url: ApiPath.subscribeFcmTopic,
      body: payload,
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
    final payload = <String, dynamic>{
      if (topic != null && topic.isNotEmpty) 'topic': topic,
      if (userId != null && userId.isNotEmpty) 'userId': userId,
      if (fcmToken != null && fcmToken.isNotEmpty) 'token': fcmToken,
      if (fcmTokens != null && fcmTokens.isNotEmpty) 'tokens': fcmTokens,
    };
    return _postFcmJson(
      url: ApiPath.unsubscribeFcmTopic,
      body: payload,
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
    final payload = <String, dynamic>{
      'title': title,
      'body': body,
      if (topic != null && topic.isNotEmpty) 'topic': topic,
      if (fcmToken != null && fcmToken.isNotEmpty) 'token': fcmToken,
      if (fcmTokens != null && fcmTokens.isNotEmpty) 'tokens': fcmTokens,
      if (userId != null && userId.isNotEmpty) 'userId': userId,
      if (imageUrl != null && imageUrl.isNotEmpty) 'imageUrl': imageUrl,
      if (data != null && data.isNotEmpty) 'data': data,
    };
    return _postFcmJson(
      url: ApiPath.sendFcmNotification,
      body: payload,
      token: token,
    );
  }

  List<AppNotification> _parseNotificationsList(dynamic decodedJson) {
    if (decodedJson == null) return [];
    if (decodedJson is List) {
      return decodedJson
          .map((e) => e is Map<String, dynamic> ? AppNotification.fromJson(e) : null)
          .whereType<AppNotification>()
          .toList();
    }
    if (decodedJson is Map<String, dynamic>) {
      if (decodedJson['data'] is List) {
        return (decodedJson['data'] as List)
            .map((e) => e is Map<String, dynamic> ? AppNotification.fromJson(e) : null)
            .whereType<AppNotification>()
            .toList();
      }
      if (decodedJson['notifications'] is List) {
        return (decodedJson['notifications'] as List)
            .map((e) => e is Map<String, dynamic> ? AppNotification.fromJson(e) : null)
            .whereType<AppNotification>()
            .toList();
      }
      if (decodedJson['data'] is Map && decodedJson['data']['notifications'] is List) {
        return (decodedJson['data']['notifications'] as List)
            .map((e) => e is Map<String, dynamic> ? AppNotification.fromJson(e) : null)
            .whereType<AppNotification>()
            .toList();
      }
      if (decodedJson['data'] is Map<String, dynamic>) {
        return [AppNotification.fromJson(decodedJson['data'] as Map<String, dynamic>)];
      }
      if (decodedJson.containsKey('id') || decodedJson.containsKey('title')) {
        return [AppNotification.fromJson(decodedJson)];
      }
    }
    return [];
  }
}
