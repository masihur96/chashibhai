import 'dart:convert';
import 'dart:io';

import '../../../../configs/network/api_logger.dart';
import '../../../../core/constants/api_path.dart';
import '../../../../core/services/token_refresh_service.dart';
import '../../../../core/utils/storage_service.dart';
import '../models/admin_dashboard_model.dart';
import '../models/admin_user_model.dart';
import '../models/admin_wallet_model.dart';

abstract class AdminRemoteDataSource {
  Future<AdminDashboardModel> getDashboardData({String? token});

  Future<AdminUsersResponseModel> getUsers({
    String? role,
    bool? isVerified,
    bool? isBanned,
    String? search,
    String sortBy = 'created_at',
    String sortOrder = 'desc',
    int page = 1,
    int limit = 20,
    String? token,
  });

  Future<AdminUserModel?> getUserById({
    required String userId,
    String? token,
  });

  Future<bool> verifyUser({
    required String userId,
    required bool isVerified,
    String? reason,
    String? token,
  });

  Future<bool> banUser({
    required String userId,
    required bool isBanned,
    String? reason,
    String? token,
  });

  Future<AdminWalletsResponseModel> getWallets({
    String status = 'active',
    int page = 1,
    int limit = 20,
    String? token,
  });

  Future<AdminWalletRequestsResponseModel> getWalletRequests({
    String type = 'all',
    String status = 'all',
    String? userId,
    String? search,
    int page = 1,
    int limit = 20,
    String? token,
  });

  Future<AdminWalletRequestModel> getWalletRequestById({
    required String requestId,
    String? token,
  });

  Future<AdminWalletRequestModel?> verifyWalletRequest({
    required String requestId,
    required String status,
    String? transactionId,
    String? adminNote,
    String? token,
  });
}

class AdminRemoteDataSourceImpl implements AdminRemoteDataSource {
  final HttpClient _client;

  /// Default bearer token from curl specification
  static const String defaultFallbackToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJmZmYyMTU1Yi0zYmJiLTQ5NjEtYWMyOS1lOWE3NTM1MmFiMDAiLCJwaG9uZSI6Ijg4MDE3NDA3MTkyMDAiLCJlbWFpbCI6IiIsInJvbGUiOiJhZG1pbiIsImlhdCI6MTc5NTA3Mzc0OSwiZXhwIjoxNzk1MDc0NjQ5fQ._0UrfpoFRpbVSTp7SvJE-0VWG1KyTezMq1Niit801_E';

  AdminRemoteDataSourceImpl({HttpClient? client})
      : _client = client ?? HttpClient() {
    _client.connectionTimeout = const Duration(seconds: 15);
  }

  // ─── Dashboard ──────────────────────────────────────────────────────────────

  @override
  Future<AdminDashboardModel> getDashboardData({String? token}) async {
    final endpoint = ApiPath.adminDashboard;
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = await StorageService().getAccessToken();
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultFallbackToken;
    }

    final headers = {
      'accept': 'application/json',
      'Authorization': 'Bearer $resolvedToken',
    };

    ApiLogger.logRequest(method: 'GET', uri: uri, headers: headers);

    try {
      final httpRequest = await _client.getUrl(uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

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
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );

        if (decodedJson is Map<String, dynamic>) {
          final dataMap = decodedJson['data'] is Map<String, dynamic>
              ? decodedJson['data'] as Map<String, dynamic>
              : decodedJson;
          return AdminDashboardModel.fromJson(dataMap);
        }
        throw Exception('Unexpected response format for admin dashboard');
      } else if (httpResponse.statusCode == 401) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await getDashboardData(token: refreshedToken);
          }
        }
        final errorMsg = decodedJson is Map && decodedJson['message'] != null
            ? decodedJson['message'].toString()
            : 'Unauthorized (401) fetching admin dashboard';
        throw Exception(errorMsg);
      } else {
        final errorMsg = decodedJson is Map && decodedJson['message'] != null
            ? decodedJson['message'].toString()
            : decodedJson is Map && decodedJson['error'] != null
                ? decodedJson['error'].toString()
                : 'Failed to load admin dashboard (Status: ${httpResponse.statusCode})';
        throw Exception(errorMsg);
      }
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      rethrow;
    }
  }

  // ─── Users with Filtering (Matching Curl) ───────────────────────────────────

  @override
  Future<AdminUsersResponseModel> getUsers({
    String? role,
    bool? isVerified,
    bool? isBanned,
    String? search,
    String sortBy = 'created_at',
    String sortOrder = 'desc',
    int page = 1,
    int limit = 20,
    String? token,
  }) async {
    final baseUri = Uri.parse(ApiPath.adminUsers);
    final stopwatch = Stopwatch()..start();

    // Construct query parameters matching curl
    final queryParameters = <String, String>{
      'sortBy': sortBy,
      'sortOrder': sortOrder,
      'page': page.toString(),
      'limit': limit.toString(),
    };

    if (role != null && role.isNotEmpty && role.toLowerCase() != 'all') {
      queryParameters['role'] = role.toLowerCase();
    }
    if (isVerified != null) {
      queryParameters['isVerified'] = isVerified.toString();
    }
    if (isBanned != null) {
      queryParameters['isBanned'] = isBanned.toString();
    }
    if (search != null && search.trim().isNotEmpty) {
      queryParameters['search'] = search.trim();
    }

    final uri = baseUri.replace(queryParameters: queryParameters);

    // Resolve bearer token: parameter -> StorageService -> default curl token
    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = await StorageService().getAccessToken();
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultFallbackToken;
    }

    final headers = {
      'accept': '*/*',
      'Authorization': 'Bearer $resolvedToken',
    };

    ApiLogger.logRequest(method: 'GET', uri: uri, headers: headers);

    try {
      final httpRequest = await _client.getUrl(uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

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
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );

        return AdminUsersResponseModel.fromJson(decodedJson, page: page, limit: limit);
      } else if (httpResponse.statusCode == 401) {
        // Attempt to refresh token if available in Hive
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await getUsers(
              role: role,
              isVerified: isVerified,
              isBanned: isBanned,
              search: search,
              sortBy: sortBy,
              sortOrder: sortOrder,
              page: page,
              limit: limit,
              token: refreshedToken,
            );
          }
        }

        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: 'Unauthorized (401) fetching admin users',
          body: decodedJson ?? responseBody,
        );
        final errorMsg = decodedJson is Map && decodedJson['message'] != null
            ? decodedJson['message'].toString()
            : 'Unauthorized (401) fetching users';
        throw Exception(errorMsg);
      } else {
        final errorMsg = decodedJson is Map && decodedJson['message'] != null
            ? decodedJson['message'].toString()
            : decodedJson is Map && decodedJson['error'] != null
                ? decodedJson['error'].toString()
                : 'Failed to fetch users (Status: ${httpResponse.statusCode})';
        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMsg,
          body: decodedJson ?? responseBody,
        );
        throw Exception(errorMsg);
      }
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      rethrow;
    }
  }

  Future<String?> _attemptRefreshToken(String refreshToken) async {
    try {
      return await TokenRefreshManager().refresh(
        explicitRefreshToken: refreshToken,
        client: _client,
      );
    } catch (_) {}
    return null;
  }

  // ─── Get User By ID (GET /api/v1/admin/users/:userId) ──────────────────────

  @override
  Future<AdminUserModel?> getUserById({
    required String userId,
    String? token,
  }) async {
    final uri = Uri.parse(ApiPath.adminUserById(userId));

    final decoded = await _sendJsonRequest(
      method: 'GET',
      uri: uri,
      token: token,
      defaultErrorMessage: 'Failed to load user details',
    );

    if (decoded is Map<String, dynamic>) {
      final rawData = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : (decoded['user'] is Map<String, dynamic>
                ? decoded['user'] as Map<String, dynamic>
                : decoded);
      if (rawData.containsKey('id')) {
        return AdminUserModel.fromJson(rawData);
      }
    }
    return null;
  }

  // ─── Verify User (PATCH /api/v1/admin/users/:userId/verify) ────────────────

  @override
  Future<bool> verifyUser({
    required String userId,
    required bool isVerified,
    String? reason,
    String? token,
  }) async {
    final endpoint = ApiPath.adminVerifyUser(userId);
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = await StorageService().getAccessToken();
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultFallbackToken;
    }

    final headers = {
      'accept': '*/*',
      'Authorization': 'Bearer $resolvedToken',
      'Content-Type': 'application/json',
    };

    final payload = {
      'isVerified': isVerified,
      'reason': reason ?? (isVerified ? 'Valid NID provided and matched.' : 'Verification rejected by administrator.'),
    };

    ApiLogger.logRequest(
      method: 'PATCH',
      uri: uri,
      headers: headers,
      body: payload,
    );

    try {
      final httpRequest = await _client.openUrl('PATCH', uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      final bodyBytes = utf8.encode(jsonEncode(payload));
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
          method: 'PATCH',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );
        return true;
      } else if (httpResponse.statusCode == 401) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await verifyUser(
              userId: userId,
              isVerified: isVerified,
              reason: reason,
              token: refreshedToken,
            );
          }
        }
        throw Exception('Unauthorized (401) verifying user');
      } else {
        final errorMsg = decodedJson is Map && decodedJson['message'] != null
            ? decodedJson['message'].toString()
            : 'Failed to update user verification (Status: ${httpResponse.statusCode})';
        throw Exception(errorMsg);
      }
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      rethrow;
    }
  }

  // ─── Ban User (PATCH /api/v1/admin/users/:userId/ban) ───────────────────────

  @override
  Future<bool> banUser({
    required String userId,
    required bool isBanned,
    String? reason,
    String? token,
  }) async {
    final endpoint = ApiPath.adminBanUser(userId);
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = await StorageService().getAccessToken();
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultFallbackToken;
    }

    final headers = {
      'accept': '*/*',
      'Authorization': 'Bearer $resolvedToken',
      'Content-Type': 'application/json',
    };

    final payload = {
      'isBanned': isBanned,
      'reason': reason ?? (isBanned ? 'Suspicious activities / terms violation.' : 'Account reinstated by administrator.'),
    };

    ApiLogger.logRequest(
      method: 'PATCH',
      uri: uri,
      headers: headers,
      body: payload,
    );

    try {
      final httpRequest = await _client.openUrl('PATCH', uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      final bodyBytes = utf8.encode(jsonEncode(payload));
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
          method: 'PATCH',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );
        return true;
      } else if (httpResponse.statusCode == 401) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await banUser(
              userId: userId,
              isBanned: isBanned,
              reason: reason,
              token: refreshedToken,
            );
          }
        }
        throw Exception('Unauthorized (401) updating user ban status');
      } else {
        final errorMsg = decodedJson is Map && decodedJson['message'] != null
            ? decodedJson['message'].toString()
            : 'Failed to update user ban status (Status: ${httpResponse.statusCode})';
        throw Exception(errorMsg);
      }
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      rethrow;
    }
  }

  // ─── Admin Wallets & Requests ───────────────────────────────────────────────

  Future<String> _resolveAuthToken(String? token) async {
    if (token != null && token.isNotEmpty) return token;
    final stored = await StorageService().getAccessToken();
    if (stored != null && stored.isNotEmpty) return stored;
    return defaultFallbackToken;
  }

  Future<dynamic> _sendJsonRequest({
    required String method,
    required Uri uri,
    Map<String, dynamic>? body,
    String? token,
    required String defaultErrorMessage,
    bool allowRefreshRetry = true,
  }) async {
    final stopwatch = Stopwatch()..start();
    final resolvedToken = await _resolveAuthToken(token);
    final headers = <String, String>{
      'accept': '*/*',
      'Authorization': 'Bearer $resolvedToken',
      if (body != null) 'Content-Type': 'application/json',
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
      dynamic decodedJson;
      try {
        decodedJson = jsonDecode(responseBody);
      } catch (_) {
        decodedJson = null;
      }

      if (httpResponse.statusCode == 200 || httpResponse.statusCode == 201) {
        ApiLogger.logResponse(
          method: method,
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );
        return decodedJson;
      }

      if (httpResponse.statusCode == 401 && allowRefreshRetry) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await _sendJsonRequest(
              method: method,
              uri: uri,
              body: body,
              token: refreshedToken,
              defaultErrorMessage: defaultErrorMessage,
              allowRefreshRetry: false,
            );
          }
        }
      }

      final errorMsg = decodedJson is Map
          ? (decodedJson['message'] ?? decodedJson['error'] ?? defaultErrorMessage)
              .toString()
          : '$defaultErrorMessage (Status: ${httpResponse.statusCode})';

      ApiLogger.logError(
        method: method,
        uri: uri,
        statusCode: httpResponse.statusCode,
        duration: stopwatch.elapsed,
        error: errorMsg,
        body: decodedJson ?? responseBody,
      );
      throw Exception(errorMsg);
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      rethrow;
    }
  }

  @override
  Future<AdminWalletsResponseModel> getWallets({
    String status = 'active',
    int page = 1,
    int limit = 20,
    String? token,
  }) async {
    final queryParameters = <String, String>{
      'status': status.isNotEmpty ? status.toLowerCase() : 'active',
      'page': page.toString(),
      'limit': limit.toString(),
    };

    final uri = Uri.parse(ApiPath.adminWallets)
        .replace(queryParameters: queryParameters);

    final decoded = await _sendJsonRequest(
      method: 'GET',
      uri: uri,
      token: token,
      defaultErrorMessage: 'Failed to load user wallets',
    );
    return AdminWalletsResponseModel.fromJson(
      decoded,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<AdminWalletRequestsResponseModel> getWalletRequests({
    String type = 'all',
    String status = 'all',
    String? userId,
    String? search,
    int page = 1,
    int limit = 20,
    String? token,
  }) async {
    final queryParameters = <String, String>{
      'type': type.isNotEmpty ? type.toLowerCase() : 'all',
      'status': status.isNotEmpty ? status.toLowerCase() : 'all',
      if (userId != null && userId.trim().isNotEmpty)
        'userId': userId.trim(),
      if (search != null && search.trim().isNotEmpty)
        'search': search.trim(),
      'page': page.toString(),
      'limit': limit.toString(),
    };

    final uri = Uri.parse(ApiPath.adminWalletRequests)
        .replace(queryParameters: queryParameters);

    final decoded = await _sendJsonRequest(
      method: 'GET',
      uri: uri,
      token: token,
      defaultErrorMessage: 'Failed to load wallet requests',
    );
    return AdminWalletRequestsResponseModel.fromJson(
      decoded,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<AdminWalletRequestModel> getWalletRequestById({
    required String requestId,
    String? token,
  }) async {
    final uri = Uri.parse(ApiPath.adminWalletRequestById(requestId));

    final decoded = await _sendJsonRequest(
      method: 'GET',
      uri: uri,
      token: token,
      defaultErrorMessage: 'Failed to load wallet request details',
    );

    if (decoded is Map<String, dynamic>) {
      final rawData = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : (decoded['request'] is Map<String, dynamic>
                ? decoded['request'] as Map<String, dynamic>
                : decoded);
      return AdminWalletRequestModel.fromJson(rawData);
    }
    throw Exception('Unexpected response format for wallet request details');
  }

  @override
  Future<AdminWalletRequestModel?> verifyWalletRequest({
    required String requestId,
    required String status,
    String? transactionId,
    String? adminNote,
    String? token,
  }) async {
    final uri = Uri.parse(ApiPath.adminVerifyWalletRequest(requestId));

    final payload = <String, dynamic>{
      'status': status.toLowerCase(),
      if (transactionId != null && transactionId.trim().isNotEmpty)
        'transactionId': transactionId.trim(),
      if (adminNote != null && adminNote.trim().isNotEmpty)
        'adminNote': adminNote.trim(),
    };

    final decoded = await _sendJsonRequest(
      method: 'PATCH',
      uri: uri,
      body: payload,
      token: token,
      defaultErrorMessage: 'Failed to verify wallet request',
    );

    if (decoded is Map<String, dynamic>) {
      final rawData = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : (decoded['request'] is Map<String, dynamic>
                ? decoded['request'] as Map<String, dynamic>
                : null);
      if (rawData != null &&
          (rawData.containsKey('id') || rawData.containsKey('status'))) {
        return AdminWalletRequestModel.fromJson(rawData);
      }
    }
    return null;
  }
}
