import 'dart:convert';
import 'dart:io';

import '../../../../configs/network/api_logger.dart';
import '../../../../core/constants/api_path.dart';
import '../../../../core/models/models.dart';
import '../../../../core/services/token_refresh_service.dart';
import '../../../../core/utils/storage_service.dart';
import '../models/create_review_request_model.dart';

abstract class ReviewRemoteDataSource {
  Future<Review> createReview({
    required CreateReviewRequestModel request,
    String? token,
  });

  Future<List<Review>> getReviewsByUser({
    required String userId,
    String? token,
  });

  Future<List<Review>> getReviewsByOrder({
    required String orderId,
    String? token,
  });
}

class ReviewRemoteDataSourceImpl implements ReviewRemoteDataSource {
  final HttpClient _client;
  final Map<String, ReviewUserSummary> _cachedUserSummaries = {};

  ReviewUserSummary? getCachedUserSummary(String userId) =>
      _cachedUserSummaries[userId];

  /// Default bearer token from cURL specification
  static const String defaultFallbackToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIzOTVlMjQzOS0wOTlmLTQxZGEtYTczOS0wMTlmNWEwOGU1MDQiLCJwaG9uZSI6Ijg4MDE0MDcwNzAzMTEiLCJlbWFpbCI6IiIsInJvbGUiOiJidXllciIsImlhdCI6MTc5NTE2NDIxMiwiZXhwIjoxNzk1MTY1MTEyfQ.YQmIE4_tvYuZdMQonDMTJWXI6baALYW-Ee5kD5Fbl0E';

  /// Default order reviews bearer token from cURL specification
  static const String defaultOrderReviewsToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiI5MmY2ODM5YS01ZDBjLTQwYTctYmQ5Mi1hNTA4MGNkOGIwNzAiLCJwaG9uZSI6Ijg4MDE3NDA3MTkyMDUiLCJlbWFpbCI6IiIsInJvbGUiOiJmYXJtZXIiLCJpYXQiOjE3OTUxOTQwNTksImV4cCI6MTc5NTE5NDk1OX0.2I2pFRcG4uIjXcH2cJcjp0ta4vl2rG7fThgxiJXkVCo';

  ReviewRemoteDataSourceImpl({HttpClient? client})
      : _client = client ??
            (HttpClient()
              ..connectionTimeout = const Duration(seconds: 15)
              ..badCertificateCallback =
                  (X509Certificate cert, String host, int port) => true);

  Future<String?> _attemptRefreshToken(String refreshToken) async {
    try {
      return await TokenRefreshManager().refresh(
        explicitRefreshToken: refreshToken,
        client: _client,
      );
    } catch (_) {}
    return null;
  }

  @override
  Future<Review> createReview({
    required CreateReviewRequestModel request,
    String? token,
  }) async {
    final endpoint = ApiPath.reviews;
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    // Resolve bearer token: parameter -> StorageService -> fallback
    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultFallbackToken;
    }

    final headers = <String, String>{
      'accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (resolvedToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $resolvedToken';
    }

    final requestPayload = request.toJson();

    ApiLogger.logRequest(
      method: 'POST',
      uri: uri,
      headers: headers,
      body: requestPayload,
    );

    try {
      final httpRequest = await _client.postUrl(uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      final bodyBytes = utf8.encode(jsonEncode(requestPayload));
      httpRequest.contentLength = bodyBytes.length;
      httpRequest.add(bodyBytes);

      final httpResponse = await httpRequest.close();
      stopwatch.stop();

      final responseBody = await httpResponse.transform(utf8.decoder).join();
      dynamic decodedJson;
      try {
        decodedJson = jsonDecode(responseBody);
      } catch (_) {
        decodedJson = null;
      }

      if (httpResponse.statusCode == 200 || httpResponse.statusCode == 201) {
        ApiLogger.logResponse(
          method: 'POST',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );

        if (decodedJson is Map<String, dynamic>) {
          final reviewMap = decodedJson['data'] is Map<String, dynamic>
              ? decodedJson['data'] as Map<String, dynamic>
              : (decodedJson['review'] is Map<String, dynamic>
                  ? decodedJson['review'] as Map<String, dynamic>
                  : decodedJson);
          return Review.fromJson(reviewMap);
        }
        throw Exception('Unexpected response format when creating review');
      } else if (httpResponse.statusCode == 401) {
        // Attempt refresh
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await createReview(
              request: request,
              token: refreshedToken,
            );
          }
        }

        String errorMessage = 'Unauthorized or token expired';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['error']?.toString() ??
              decodedJson['message']?.toString() ??
              errorMessage;
        }

        ApiLogger.logError(
          method: 'POST',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw Exception(errorMessage);
      } else if (httpResponse.statusCode == 404) {
        String errorMessage = 'Order not found on server';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['error']?.toString() ??
              decodedJson['message']?.toString() ??
              errorMessage;
        }

        ApiLogger.logError(
          method: 'POST',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw Exception(errorMessage);
      } else {
        String errorMessage =
            'Failed to create review (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['error']?.toString() ??
              decodedJson['message']?.toString() ??
              errorMessage;
        }

        ApiLogger.logError(
          method: 'POST',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw Exception(errorMessage);
      }
    } on SocketException catch (e) {
      stopwatch.stop();
      final err = 'Cannot connect to server at ${uri.host}:${uri.port} ($e).';
      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        duration: stopwatch.elapsed,
        error: e.toString(),
      );
      rethrow;
    }
  }

  @override
  Future<List<Review>> getReviewsByUser({
    required String userId,
    String? token,
  }) async {
    final endpoint = ApiPath.reviewsByUser(userId);
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultFallbackToken;
    }

    final headers = <String, String>{
      'accept': 'application/json',
      if (resolvedToken.isNotEmpty) 'Authorization': 'Bearer $resolvedToken',
    };

    ApiLogger.logRequest(
      method: 'GET',
      uri: uri,
      headers: headers,
    );

    try {
      final httpRequest = await _client.getUrl(uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      final httpResponse = await httpRequest.close();
      final responseBody = await httpResponse.transform(utf8.decoder).join();
      stopwatch.stop();

      dynamic decodedJson;
      try {
        decodedJson = jsonDecode(responseBody);
      } catch (_) {
        decodedJson = null;
      }

      if (httpResponse.statusCode == 401) {
        String? refreshToken;
        try {
          refreshToken = await StorageService().getRefreshToken();
        } catch (_) {}

        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await getReviewsByUser(
              userId: userId,
              token: refreshedToken,
            );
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
        if (decodedJson is Map<String, dynamic> &&
            decodedJson['user'] is Map) {
          final metaMap = decodedJson['meta'] is Map
              ? Map<String, dynamic>.from(decodedJson['meta'] as Map)
              : null;
          final totalReviews = metaMap?['total'] is num
              ? (metaMap!['total'] as num).toInt()
              : int.tryParse(metaMap?['total']?.toString() ?? '');
          final summary = ReviewUserSummary.fromJson(
            Map<String, dynamic>.from(decodedJson['user'] as Map),
            totalReviews: totalReviews,
          );
          _cachedUserSummaries[userId] = summary;
          if (summary.id.isNotEmpty) {
            _cachedUserSummaries[summary.id] = summary;
          }
        }
        return _parseReviewsList(decodedJson);
      }

      ApiLogger.logError(
        method: 'GET',
        uri: uri,
        statusCode: httpResponse.statusCode,
        duration: stopwatch.elapsed,
        error: 'Status ${httpResponse.statusCode}',
        body: decodedJson ?? responseBody,
      );
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      ApiLogger.logError(
        method: 'GET',
        uri: uri,
        duration: stopwatch.elapsed,
        error: e.toString(),
      );
    }
    return [];
  }

  /// Fetches reviews for a specific order using GET /api/v1/reviews/order/{orderId}
  @override
  Future<List<Review>> getReviewsByOrder({
    required String orderId,
    String? token,
  }) async {
    final endpoint = ApiPath.reviewsByOrder(orderId);
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    // Resolve bearer token: parameter -> StorageService -> defaultOrderReviewsToken
    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultOrderReviewsToken;
    }

    final headers = <String, String>{
      'accept': '*/*',
    };
    if (resolvedToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $resolvedToken';
    }

    ApiLogger.logRequest(
      method: 'GET',
      uri: uri,
      headers: headers,
    );

    try {
      final httpRequest = await _client.getUrl(uri);
      headers.forEach((key, value) {
        httpRequest.headers.set(key, value);
      });

      final httpResponse = await httpRequest.close();
      final responseBody =
          await httpResponse.transform(utf8.decoder).join();
      stopwatch.stop();

      dynamic decodedJson;
      try {
        decodedJson = jsonDecode(responseBody);
      } catch (_) {
        decodedJson = responseBody;
      }

      // Handle 401 token refresh & retry
      if (httpResponse.statusCode == 401) {
        String? refreshToken;
        try {
          refreshToken = await StorageService().getRefreshToken();
        } catch (_) {}

        if (refreshToken != null && refreshToken.isNotEmpty) {
          final newAccessToken = await _attemptRefreshToken(refreshToken);
          if (newAccessToken != null && newAccessToken.isNotEmpty) {
            final retryHeaders = Map<String, String>.from(headers);
            retryHeaders['Authorization'] = 'Bearer $newAccessToken';

            ApiLogger.logRequest(
              method: 'GET',
              uri: uri,
              headers: retryHeaders,
            );

            final retryRequest = await _client.getUrl(uri);
            retryHeaders.forEach((key, value) {
              retryRequest.headers.set(key, value);
            });
            final retryResponse = await retryRequest.close();
            final retryBody =
                await retryResponse.transform(utf8.decoder).join();
            dynamic retryDecoded;
            try {
              retryDecoded = jsonDecode(retryBody);
            } catch (_) {
              retryDecoded = retryBody;
            }

            if (retryResponse.statusCode >= 200 &&
                retryResponse.statusCode < 300) {
              ApiLogger.logResponse(
                method: 'GET',
                uri: uri,
                statusCode: retryResponse.statusCode,
                duration: stopwatch.elapsed,
                body: retryDecoded ?? retryBody,
              );
              return _parseReviewsList(retryDecoded);
            }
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
        if (decodedJson is Map<String, dynamic> &&
            decodedJson['user'] is Map) {
          final metaMap = decodedJson['meta'] is Map
              ? Map<String, dynamic>.from(decodedJson['meta'] as Map)
              : null;
          final totalReviews = metaMap?['total'] is num
              ? (metaMap!['total'] as num).toInt()
              : int.tryParse(metaMap?['total']?.toString() ?? '');
          final summary = ReviewUserSummary.fromJson(
            Map<String, dynamic>.from(decodedJson['user'] as Map),
            totalReviews: totalReviews,
          );
          if (summary.id.isNotEmpty) {
            _cachedUserSummaries[summary.id] = summary;
          }
        }
        return _parseReviewsList(decodedJson);
      } else {
        String errorMessage =
            'Failed to fetch order reviews (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['error']?.toString() ??
              decodedJson['message']?.toString() ??
              errorMessage;
        }

        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw Exception(errorMessage);
      }
    } on SocketException catch (e) {
      stopwatch.stop();
      final err = 'Cannot connect to server at ${uri.host}:${uri.port} ($e)';
      ApiLogger.logError(
        method: 'GET',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      stopwatch.stop();
      ApiLogger.logError(
        method: 'GET',
        uri: uri,
        duration: stopwatch.elapsed,
        error: e.toString(),
      );
      rethrow;
    }
  }

  List<Review> _parseReviewsList(dynamic decodedJson) {
    if (decodedJson == null) return [];

    dynamic data = decodedJson;
    if (decodedJson is Map<String, dynamic>) {
      data = decodedJson['data'] ??
          decodedJson['reviews'] ??
          decodedJson['items'] ??
          decodedJson;
    }

    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map((item) => Review.fromJson(item))
          .toList();
    } else if (data is Map<String, dynamic>) {
      return [Review.fromJson(data)];
    }
    return [];
  }
}
