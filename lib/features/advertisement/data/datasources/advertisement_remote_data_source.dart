import 'dart:convert';
import 'dart:io';

import '../../../../configs/network/api_logger.dart';
import '../../../../core/constants/api_path.dart';
import '../../../../core/services/token_refresh_service.dart';
import '../../../../core/services/upload_service.dart';
import '../../../../core/utils/storage_service.dart';
import '../models/advertisement_model.dart';

abstract class AdvertisementRemoteDataSource {
  Future<AdvertisementsPageResponse> getPublicAdvertisements({
    AdvertisementType? type,
    int page = 1,
    int limit = 20,
    String? token,
  });

  Future<AdvertisementsPageResponse> getAdminAdvertisements({
    AdvertisementType? type,
    bool? isActive,
    String? search,
    int page = 1,
    int limit = 20,
    String? token,
  });

  Future<AdvertisementModel> getAdvertisementById({
    required String id,
    String? token,
  });

  Future<AdvertisementModel> createAdvertisement({
    required AdvertisementType type,
    String? title,
    String? productId,
    String? demandId,
    String? bannerUrl,
    UploadFileItem? bannerFile,
    bool isActive = true,
    int displayOrder = 0,
    DateTime? startDate,
    DateTime? endDate,
    String? token,
  });

  Future<AdvertisementModel> updateAdvertisement({
    required String id,
    String? title,
    bool clearTitle = false,
    AdvertisementType? type,
    String? productId,
    String? demandId,
    String? bannerUrl,
    UploadFileItem? bannerFile,
    bool? isActive,
    int? displayOrder,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    String? token,
  });

  Future<AdvertisementModel> uploadBanner({
    required String id,
    required UploadFileItem bannerFile,
    String? token,
  });

  Future<bool> deleteAdvertisement({
    required String id,
    String? token,
  });
}

class AdvertisementRemoteDataSourceImpl
    implements AdvertisementRemoteDataSource {
  final HttpClient _client;

  AdvertisementRemoteDataSourceImpl({HttpClient? client})
    : _client = client ?? HttpClient() {
    _client.connectionTimeout = const Duration(seconds: 20);
  }

  Future<String?> _resolveOptionalToken(String? token) async {
    if (token != null && token.trim().isNotEmpty) return token.trim();
    try {
      final stored = await StorageService().getAccessToken();
      if (stored != null && stored.trim().isNotEmpty) return stored.trim();
    } catch (_) {}
    return null;
  }

  Future<String> _resolveRequiredToken(String? token) async {
    final resolved = await _resolveOptionalToken(token);
    if (resolved == null || resolved.isEmpty) {
      throw Exception('Authentication required. Please log in as admin.');
    }
    return resolved;
  }

  Future<String?> _attemptRefreshToken() async {
    try {
      return await TokenRefreshManager().refresh(client: _client);
    } catch (_) {
      return null;
    }
  }

  String _extractErrorMessage(
    dynamic decoded,
    String responseBody,
    int statusCode,
    String fallback,
  ) {
    if (decoded is Map) {
      final msg = decoded['message'];
      if (msg is List && msg.isNotEmpty) {
        return msg.map((e) => e.toString()).join(', ');
      }
      if (msg != null && msg.toString().trim().isNotEmpty) {
        return msg.toString().trim();
      }
      final err = decoded['error'] ?? decoded['detail'];
      if (err != null && err.toString().trim().isNotEmpty) {
        return err.toString().trim();
      }
    }
    if (responseBody.trim().isNotEmpty && !responseBody.trim().startsWith('<')) {
      return responseBody.trim();
    }
    return '$fallback (Status: $statusCode)';
  }

  AdvertisementModel _extractSingleAd(dynamic decoded, String fallbackMsg) {
    if (decoded is Map) {
      final map = Map<String, dynamic>.from(decoded);
      final data = map['data'];
      if (data is Map) {
        return AdvertisementModel.fromJson(Map<String, dynamic>.from(data));
      }
      if (map['advertisement'] is Map) {
        return AdvertisementModel.fromJson(
          Map<String, dynamic>.from(map['advertisement'] as Map),
        );
      }
      if (map.containsKey('id') || map.containsKey('bannerUrl') || map.containsKey('banner_url')) {
        return AdvertisementModel.fromJson(map);
      }
    }
    throw Exception(fallbackMsg);
  }

  Future<dynamic> _sendJsonRequest({
    required String method,
    required Uri uri,
    Map<String, dynamic>? body,
    String? token,
    required bool requireAuth,
    required String defaultErrorMessage,
    bool allowRefreshRetry = true,
  }) async {
    final stopwatch = Stopwatch()..start();
    final resolvedToken = requireAuth
        ? await _resolveRequiredToken(token)
        : await _resolveOptionalToken(token);

    final headers = <String, String>{
      'accept': 'application/json',
      if (resolvedToken != null && resolvedToken.isNotEmpty)
        'Authorization': 'Bearer $resolvedToken',
      if (body != null) 'Content-Type': 'application/json; charset=utf-8',
    };

    ApiLogger.logRequest(
      method: method,
      uri: uri,
      headers: headers,
      body: body,
    );

    try {
      final httpRequest = await _client.openUrl(method, uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      if (body != null) {
        final bodyBytes = utf8.encode(jsonEncode(body));
        httpRequest.contentLength = bodyBytes.length;
        httpRequest.add(bodyBytes);
      }

      final httpResponse = await httpRequest.close();
      stopwatch.stop();

      final responseBody = await httpResponse.transform(utf8.decoder).join();
      dynamic decoded;
      try {
        decoded = jsonDecode(responseBody);
      } catch (_) {
        decoded = null;
      }

      if (httpResponse.statusCode >= 200 && httpResponse.statusCode < 300) {
        ApiLogger.logResponse(
          method: method,
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decoded ?? responseBody,
        );
        return decoded;
      }

      if (httpResponse.statusCode == 401 && requireAuth && allowRefreshRetry) {
        final refreshedToken = await _attemptRefreshToken();
        if (refreshedToken != null && refreshedToken.isNotEmpty) {
          return await _sendJsonRequest(
            method: method,
            uri: uri,
            body: body,
            token: refreshedToken,
            requireAuth: requireAuth,
            defaultErrorMessage: defaultErrorMessage,
            allowRefreshRetry: false,
          );
        }
      }

      final errorMsg = _extractErrorMessage(
        decoded,
        responseBody,
        httpResponse.statusCode,
        defaultErrorMessage,
      );
      ApiLogger.logError(
        method: method,
        uri: uri,
        statusCode: httpResponse.statusCode,
        duration: stopwatch.elapsed,
        error: errorMsg,
        body: decoded ?? responseBody,
      );
      throw Exception(errorMsg);
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      rethrow;
    }
  }

  Future<dynamic> _sendMultipartRequest({
    required String method,
    required Uri uri,
    Map<String, String> fields = const {},
    UploadFileItem? file,
    String fileFieldName = 'banner',
    String? token,
    required String defaultErrorMessage,
    bool allowRefreshRetry = true,
  }) async {
    final stopwatch = Stopwatch()..start();
    final resolvedToken = await _resolveRequiredToken(token);
    final boundary =
        '----ChashiBhaiAd${DateTime.now().millisecondsSinceEpoch}';

    final headers = <String, String>{
      'accept': 'application/json',
      'Authorization': 'Bearer $resolvedToken',
      'Content-Type': 'multipart/form-data; boundary=$boundary',
    };

    ApiLogger.logRequest(
      method: method,
      uri: uri,
      headers: headers,
      body: {
        ...fields,
        if (file != null)
          fileFieldName:
              '${file.name} (${file.bytes.length} bytes, ${file.mimeType})',
      },
    );

    try {
      final httpRequest = await _client.openUrl(method, uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      final chunks = <List<int>>[];

      fields.forEach((key, value) {
        final part =
            '--$boundary\r\n'
            'Content-Disposition: form-data; name="$key"\r\n\r\n'
            '$value\r\n';
        chunks.add(utf8.encode(part));
      });

      if (file != null) {
        final safeName = file.name.replaceAll('"', '');
        final fileHeader =
            '--$boundary\r\n'
            'Content-Disposition: form-data; name="$fileFieldName"; filename="$safeName"\r\n'
            'Content-Type: ${file.mimeType}\r\n\r\n';
        chunks.add(utf8.encode(fileHeader));
        chunks.add(file.bytes);
        chunks.add(utf8.encode('\r\n'));
      }

      chunks.add(utf8.encode('--$boundary--\r\n'));

      int totalLength = 0;
      for (final chunk in chunks) {
        totalLength += chunk.length;
      }
      httpRequest.contentLength = totalLength;
      for (final chunk in chunks) {
        httpRequest.add(chunk);
      }

      final httpResponse = await httpRequest.close();
      stopwatch.stop();

      final responseBody = await httpResponse.transform(utf8.decoder).join();
      dynamic decoded;
      try {
        decoded = jsonDecode(responseBody);
      } catch (_) {
        decoded = null;
      }

      if (httpResponse.statusCode >= 200 && httpResponse.statusCode < 300) {
        ApiLogger.logResponse(
          method: method,
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decoded ?? responseBody,
        );
        return decoded;
      }

      if (httpResponse.statusCode == 401 && allowRefreshRetry) {
        final refreshedToken = await _attemptRefreshToken();
        if (refreshedToken != null && refreshedToken.isNotEmpty) {
          return await _sendMultipartRequest(
            method: method,
            uri: uri,
            fields: fields,
            file: file,
            fileFieldName: fileFieldName,
            token: refreshedToken,
            defaultErrorMessage: defaultErrorMessage,
            allowRefreshRetry: false,
          );
        }
      }

      final errorMsg = _extractErrorMessage(
        decoded,
        responseBody,
        httpResponse.statusCode,
        defaultErrorMessage,
      );
      ApiLogger.logError(
        method: method,
        uri: uri,
        statusCode: httpResponse.statusCode,
        duration: stopwatch.elapsed,
        error: errorMsg,
        body: decoded ?? responseBody,
      );
      throw Exception(errorMsg);
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      rethrow;
    }
  }

  // ─── GET /api/v1/advertisements (Public) ───────────────────────────────────

  @override
  Future<AdvertisementsPageResponse> getPublicAdvertisements({
    AdvertisementType? type,
    int page = 1,
    int limit = 20,
    String? token,
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (type != null) 'type': type.apiValue,
    };
    final uri = Uri.parse(ApiPath.advertisements)
        .replace(queryParameters: queryParams);

    final decoded = await _sendJsonRequest(
      method: 'GET',
      uri: uri,
      token: token,
      requireAuth: false,
      defaultErrorMessage: 'Failed to load advertisements',
    );
    return AdvertisementsPageResponse.fromJson(
      decoded,
      page: page,
      limit: limit,
    );
  }

  // ─── GET /api/v1/advertisements/admin (Admin only) ─────────────────────────

  @override
  Future<AdvertisementsPageResponse> getAdminAdvertisements({
    AdvertisementType? type,
    bool? isActive,
    String? search,
    int page = 1,
    int limit = 20,
    String? token,
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (type != null) 'type': type.apiValue,
      if (isActive != null) 'isActive': isActive.toString(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };
    final uri = Uri.parse(ApiPath.adminAdvertisements)
        .replace(queryParameters: queryParams);

    final decoded = await _sendJsonRequest(
      method: 'GET',
      uri: uri,
      token: token,
      requireAuth: true,
      defaultErrorMessage: 'Failed to load admin advertisements',
    );
    return AdvertisementsPageResponse.fromJson(
      decoded,
      page: page,
      limit: limit,
    );
  }

  // ─── GET /api/v1/advertisements/{id} (Public) ──────────────────────────────

  @override
  Future<AdvertisementModel> getAdvertisementById({
    required String id,
    String? token,
  }) async {
    final uri = Uri.parse(ApiPath.advertisementById(id));
    final decoded = await _sendJsonRequest(
      method: 'GET',
      uri: uri,
      token: token,
      requireAuth: false,
      defaultErrorMessage: 'Failed to load advertisement details',
    );
    return _extractSingleAd(decoded, 'Unexpected advertisement detail format');
  }

  // ─── POST /api/v1/advertisements (Admin only) ──────────────────────────────

  @override
  Future<AdvertisementModel> createAdvertisement({
    required AdvertisementType type,
    String? title,
    String? productId,
    String? demandId,
    String? bannerUrl,
    UploadFileItem? bannerFile,
    bool isActive = true,
    int displayOrder = 0,
    DateTime? startDate,
    DateTime? endDate,
    String? token,
  }) async {
    final uri = Uri.parse(ApiPath.advertisements);

    if (bannerFile != null) {
      final fields = <String, String>{
        'type': type.apiValue,
        'isActive': isActive.toString(),
        'displayOrder': displayOrder.toString(),
        if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
        if (type == AdvertisementType.product &&
            productId != null &&
            productId.trim().isNotEmpty)
          'productId': productId.trim(),
        if (type == AdvertisementType.demand &&
            demandId != null &&
            demandId.trim().isNotEmpty)
          'demandId': demandId.trim(),
        if (startDate != null) 'startDate': startDate.toUtc().toIso8601String(),
        if (endDate != null) 'endDate': endDate.toUtc().toIso8601String(),
      };

      final decoded = await _sendMultipartRequest(
        method: 'POST',
        uri: uri,
        fields: fields,
        file: bannerFile,
        fileFieldName: 'banner',
        token: token,
        defaultErrorMessage: 'Failed to create advertisement',
      );
      return _extractSingleAd(decoded, 'Unexpected create advertisement response');
    }

    final payload = <String, dynamic>{
      'type': type.apiValue,
      'isActive': isActive,
      'displayOrder': displayOrder,
      if (bannerUrl != null && bannerUrl.trim().isNotEmpty)
        'bannerUrl': bannerUrl.trim(),
      if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
      if (type == AdvertisementType.product &&
          productId != null &&
          productId.trim().isNotEmpty)
        'productId': productId.trim(),
      if (type == AdvertisementType.demand &&
          demandId != null &&
          demandId.trim().isNotEmpty)
        'demandId': demandId.trim(),
      if (startDate != null) 'startDate': startDate.toUtc().toIso8601String(),
      if (endDate != null) 'endDate': endDate.toUtc().toIso8601String(),
    };

    final decoded = await _sendJsonRequest(
      method: 'POST',
      uri: uri,
      body: payload,
      token: token,
      requireAuth: true,
      defaultErrorMessage: 'Failed to create advertisement',
    );
    return _extractSingleAd(decoded, 'Unexpected create advertisement response');
  }

  // ─── PATCH /api/v1/advertisements/{id} (Admin only) ────────────────────────

  @override
  Future<AdvertisementModel> updateAdvertisement({
    required String id,
    String? title,
    bool clearTitle = false,
    AdvertisementType? type,
    String? productId,
    String? demandId,
    String? bannerUrl,
    UploadFileItem? bannerFile,
    bool? isActive,
    int? displayOrder,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    String? token,
  }) async {
    final uri = Uri.parse(ApiPath.advertisementById(id));

    // If a new file is uploaded alongside nullable clears, perform JSON PATCH first
    // so explicit null values are preserved, then upload the banner file.
    if (bannerFile != null && !clearTitle && !clearStartDate && !clearEndDate) {
      final fields = <String, String>{
        if (title != null) 'title': title.trim(),
        if (type != null) 'type': type.apiValue,
        if (productId != null && productId.trim().isNotEmpty)
          'productId': productId.trim(),
        if (demandId != null && demandId.trim().isNotEmpty)
          'demandId': demandId.trim(),
        if (isActive != null) 'isActive': isActive.toString(),
        if (displayOrder != null) 'displayOrder': displayOrder.toString(),
        if (startDate != null) 'startDate': startDate.toUtc().toIso8601String(),
        if (endDate != null) 'endDate': endDate.toUtc().toIso8601String(),
      };

      final decoded = await _sendMultipartRequest(
        method: 'PATCH',
        uri: uri,
        fields: fields,
        file: bannerFile,
        fileFieldName: 'banner',
        token: token,
        defaultErrorMessage: 'Failed to update advertisement',
      );
      return _extractSingleAd(decoded, 'Unexpected update advertisement response');
    }

    final payload = <String, dynamic>{};
    if (clearTitle) {
      payload['title'] = null;
    } else if (title != null) {
      payload['title'] = title.trim().isEmpty ? null : title.trim();
    }
    if (type != null) payload['type'] = type.apiValue;
    if (productId != null && productId.trim().isNotEmpty) {
      payload['productId'] = productId.trim();
    }
    if (demandId != null && demandId.trim().isNotEmpty) {
      payload['demandId'] = demandId.trim();
    }
    if (bannerUrl != null && bannerUrl.trim().isNotEmpty) {
      payload['bannerUrl'] = bannerUrl.trim();
    }
    if (isActive != null) payload['isActive'] = isActive;
    if (displayOrder != null) payload['displayOrder'] = displayOrder;
    if (clearStartDate) {
      payload['startDate'] = null;
    } else if (startDate != null) {
      payload['startDate'] = startDate.toUtc().toIso8601String();
    }
    if (clearEndDate) {
      payload['endDate'] = null;
    } else if (endDate != null) {
      payload['endDate'] = endDate.toUtc().toIso8601String();
    }

    final decoded = await _sendJsonRequest(
      method: 'PATCH',
      uri: uri,
      body: payload,
      token: token,
      requireAuth: true,
      defaultErrorMessage: 'Failed to update advertisement',
    );
    var updated = _extractSingleAd(
      decoded,
      'Unexpected update advertisement response',
    );

    if (bannerFile != null) {
      updated = await uploadBanner(
        id: id,
        bannerFile: bannerFile,
        token: token,
      );
    }

    return updated;
  }

  // ─── POST /api/v1/advertisements/{id}/banner (Admin only) ──────────────────

  @override
  Future<AdvertisementModel> uploadBanner({
    required String id,
    required UploadFileItem bannerFile,
    String? token,
  }) async {
    final uri = Uri.parse(ApiPath.advertisementBanner(id));
    final decoded = await _sendMultipartRequest(
      method: 'POST',
      uri: uri,
      file: bannerFile,
      fileFieldName: 'banner',
      token: token,
      defaultErrorMessage: 'Failed to upload banner image',
    );
    return _extractSingleAd(decoded, 'Unexpected upload banner response');
  }

  // ─── DELETE /api/v1/advertisements/{id} (Admin only) ───────────────────────

  @override
  Future<bool> deleteAdvertisement({
    required String id,
    String? token,
  }) async {
    final uri = Uri.parse(ApiPath.advertisementById(id));
    await _sendJsonRequest(
      method: 'DELETE',
      uri: uri,
      token: token,
      requireAuth: true,
      defaultErrorMessage: 'Failed to delete advertisement',
    );
    return true;
  }
}
