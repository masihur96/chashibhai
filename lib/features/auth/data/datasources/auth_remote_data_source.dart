import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../../../../configs/network/api_logger.dart';
import '../../../../core/constants/api_path.dart';
import '../../../../core/services/upload_service.dart';
import '../models/login_or_register_response_model.dart';
import '../models/login_request_model.dart';
import '../models/refresh_token_request_model.dart';
import '../models/register_request_model.dart';
import '../models/token_model.dart';
import '../models/user_model.dart';

class TokenExpiredException implements Exception {
  final String message;
  TokenExpiredException([this.message = 'Access token expired or unauthorized']);
  @override
  String toString() => message;
}

class AuthApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;
  final bool isNetworkError;

  const AuthApiException(
    this.message, {
    this.statusCode,
    this.code,
    this.isNetworkError = false,
  });

  @override
  String toString() => message;
}

abstract class AuthRemoteDataSource {
  Future<bool> checkPhoneRegistered(String phone);
  Future<LoginOrRegisterResponseModel> loginOrRegister(
    LoginOrRegisterRequestModel request,
  );
  Future<UserModel> register(RegisterRequestModel request);
  Future<UserModel> login(LoginRequestModel request);
  Future<UserModel> getMe(String token);
  Future<TokenModel> refreshToken(RefreshTokenRequestModel request);
  Future<void> logout(String token);
  Future<UserModel> updateProfile({
    required String token,
    required Map<String, dynamic> data,
  });
  Future<UserModel> submitKyc({
    required String token,
    required String nidNumber,
    required UploadFileItem nidFront,
    required UploadFileItem nidBack,
  });
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  static const Duration _requestTimeout = Duration(seconds: 20);
  final HttpClient _client;

  AuthRemoteDataSourceImpl({HttpClient? client})
      : _client = client ?? HttpClient() {
    _client.connectionTimeout = const Duration(seconds: 15);
  }

  String _extractErrorMessage(
    dynamic decodedJson,
    String responseBody,
    String fallbackMessage,
  ) {
    if (decodedJson is Map<String, dynamic>) {
      final raw = decodedJson['error'] ??
          decodedJson['message'] ??
          decodedJson['detail'];
      if (raw is List) {
        return raw.map((e) => e.toString()).join('; ');
      }
      if (raw != null && raw.toString().trim().isNotEmpty) {
        return raw.toString();
      }
    } else if (responseBody.trim().isNotEmpty) {
      return responseBody;
    }
    return fallbackMessage;
  }

  Future<Map<String, dynamic>?> _postJson({
    required String endpoint,
    required Map<String, dynamic> body,
    required String failureContext,
  }) async {
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    final headers = {
      'accept': '*/*',
      'Content-Type': 'application/json; charset=utf-8',
    };

    ApiLogger.logRequest(
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
    );

    try {
      final httpRequest = await _client.postUrl(uri).timeout(_requestTimeout);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      final bodyBytes = utf8.encode(jsonEncode(body));
      httpRequest.contentLength = bodyBytes.length;
      httpRequest.add(bodyBytes);

      final httpResponse = await httpRequest.close().timeout(_requestTimeout);
      stopwatch.stop();

      final responseBody = await httpResponse
          .transform(utf8.decoder)
          .join()
          .timeout(_requestTimeout);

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
        return decodedJson is Map<String, dynamic> ? decodedJson : null;
      }

      final errorMessage = _extractErrorMessage(
        decodedJson,
        responseBody,
        '$failureContext with status code ${httpResponse.statusCode}',
      );
      final errorCode = decodedJson is Map<String, dynamic>
          ? decodedJson['code']?.toString()
          : null;

      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        statusCode: httpResponse.statusCode,
        duration: stopwatch.elapsed,
        error: errorMessage,
        body: decodedJson ?? responseBody,
      );

      throw AuthApiException(
        errorMessage,
        statusCode: httpResponse.statusCode,
        code: errorCode,
      );
    } on SocketException catch (e) {
      stopwatch.stop();
      final err =
          'Cannot connect to server at ${uri.host}${uri.hasPort ? ':${uri.port}' : ''} ($e). Please check your internet connection and try again.';
      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw AuthApiException(err, isNetworkError: true);
    } on TimeoutException catch (_) {
      stopwatch.stop();
      const err =
          'Connection timed out. Please check your internet connection and try again.';
      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw const AuthApiException(err, isNetworkError: true);
    } on HandshakeException catch (e) {
      stopwatch.stop();
      final err =
          'Secure connection failed ($e). Please check your network and try again.';
      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw AuthApiException(err, isNetworkError: true);
    } on HttpException catch (e) {
      stopwatch.stop();
      final err =
          'Network error occurred ($e). Please check your internet connection and try again.';
      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw AuthApiException(err, isNetworkError: true);
    } catch (e) {
      stopwatch.stop();
      if (e is! AuthApiException && e is! Exception) {
        ApiLogger.logError(
          method: 'POST',
          uri: uri,
          duration: stopwatch.elapsed,
          error: e,
        );
      }
      rethrow;
    }
  }

  static const String _phoneCheckProbePassword =
      '__chashibhai_phone_availability_probe_9f8e7d6c5b4a__';

  @override
  Future<bool> checkPhoneRegistered(String phone) async {
    try {
      final result = await loginOrRegister(
        LoginOrRegisterRequestModel(
          phone: phone,
          password: _phoneCheckProbePassword,
        ),
      );
      return !result.requiresRegistration;
    } on AuthApiException catch (e) {
      if (e.statusCode == 401 ||
          e.code?.toUpperCase() == 'INVALID_CREDENTIALS') {
        return true;
      }
      rethrow;
    }
  }

  @override
  Future<LoginOrRegisterResponseModel> loginOrRegister(
    LoginOrRegisterRequestModel request,
  ) async {
    final decodedJson = await _postJson(
      endpoint: ApiPath.loginOrRegister,
      body: request.toJson(),
      failureContext: 'Authentication failed',
    );

    if (decodedJson == null) {
      throw const AuthApiException(
        'Invalid response format from /auth/login-or-register',
      );
    }

    return LoginOrRegisterResponseModel.fromJson(decodedJson);
  }

  @override
  Future<UserModel> register(RegisterRequestModel request) async {
    final decodedJson = await _postJson(
      endpoint: ApiPath.register,
      body: request.toJson(),
      failureContext: 'Registration failed',
    );

    if (decodedJson != null) {
      return UserModel.fromJson(decodedJson);
    }
    return UserModel(
      name: request.name,
      phone: request.phone,
      role: request.role,
    );
  }

  @override
  Future<UserModel> login(LoginRequestModel request) async {
    final decodedJson = await _postJson(
      endpoint: ApiPath.login,
      body: request.toJson(),
      failureContext: 'Login failed',
    );

    if (decodedJson != null) {
      return UserModel.fromJson(decodedJson);
    }
    return UserModel(
      name: 'User',
      phone: request.phone,
      role: 'BUYER',
    );
  }

  @override
  Future<UserModel> getMe(String token) async {
    final endpoint = ApiPath.usersMe;
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    final headers = {
      'accept': 'application/json',
      'Authorization': 'Bearer $token',
    };

    ApiLogger.logRequest(
      method: 'GET',
      uri: uri,
      headers: headers,
    );

    try {
      final httpRequest = await _client.getUrl(uri).timeout(_requestTimeout);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      final httpResponse = await httpRequest.close().timeout(_requestTimeout);
      stopwatch.stop();

      final responseBody = await httpResponse
          .transform(utf8.decoder)
          .join()
          .timeout(_requestTimeout);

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
          return UserModel.fromJson(decodedJson, token);
        } else {
          throw const AuthApiException('Invalid response format from /users/me');
        }
      } else if (httpResponse.statusCode == 401) {
        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          statusCode: 401,
          duration: stopwatch.elapsed,
          error: 'Access token expired or unauthorized (HTTP 401)',
          body: decodedJson ?? responseBody,
        );
        throw TokenExpiredException('Access token expired or unauthorized (HTTP 401)');
      } else {
        final errorMessage = _extractErrorMessage(
          decodedJson,
          responseBody,
          'Failed to fetch user with status ${httpResponse.statusCode}',
        );

        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw AuthApiException(
          errorMessage,
          statusCode: httpResponse.statusCode,
        );
      }
    } on SocketException catch (e) {
      stopwatch.stop();
      final err =
          'Cannot connect to server at ${uri.host}${uri.hasPort ? ':${uri.port}' : ''} ($e). Please check your internet connection and try again.';
      ApiLogger.logError(method: 'GET', uri: uri, duration: stopwatch.elapsed, error: err);
      throw AuthApiException(err, isNetworkError: true);
    } on TimeoutException catch (_) {
      stopwatch.stop();
      const err = 'Connection timed out while loading user profile.';
      ApiLogger.logError(method: 'GET', uri: uri, duration: stopwatch.elapsed, error: err);
      throw const AuthApiException(err, isNetworkError: true);
    } on HttpException catch (e) {
      stopwatch.stop();
      final err = 'Network error occurred ($e). Please try again.';
      ApiLogger.logError(method: 'GET', uri: uri, duration: stopwatch.elapsed, error: err);
      throw AuthApiException(err, isNetworkError: true);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
        ApiLogger.logError(method: 'GET', uri: uri, duration: stopwatch.elapsed, error: e);
      }
      rethrow;
    }
  }

  @override
  Future<TokenModel> refreshToken(RefreshTokenRequestModel request) async {
    final decodedJson = await _postJson(
      endpoint: ApiPath.refresh,
      body: request.toJson(),
      failureContext: 'Token refresh failed',
    );

    if (decodedJson == null) {
      throw const AuthApiException('Invalid response format from /auth/refresh');
    }

    return TokenModel.fromJson(decodedJson, request.refreshToken);
  }

  @override
  Future<void> logout(String token) async {
    final endpoint = ApiPath.logout;
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    final headers = {
      'accept': '*/*',
      'Authorization': 'Bearer $token',
    };

    ApiLogger.logRequest(
      method: 'POST',
      uri: uri,
      headers: headers,
      body: '',
    );

    try {
      final httpRequest = await _client.postUrl(uri).timeout(_requestTimeout);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));
      httpRequest.write('');

      final httpResponse = await httpRequest.close().timeout(_requestTimeout);
      stopwatch.stop();

      final responseBody = await httpResponse
          .transform(utf8.decoder)
          .join()
          .timeout(_requestTimeout);

      dynamic decodedJson;
      try {
        decodedJson = jsonDecode(responseBody);
      } catch (_) {
        decodedJson = null;
      }

      if (httpResponse.statusCode >= 200 && httpResponse.statusCode < 300) {
        ApiLogger.logResponse(
          method: 'POST',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );
      } else {
        ApiLogger.logError(
          method: 'POST',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: 'Logout error: status ${httpResponse.statusCode}',
          body: decodedJson ?? responseBody,
        );
      }
    } on SocketException catch (e) {
      stopwatch.stop();
      final err = 'Cannot connect to server at ${uri.host}:${uri.port} ($e)';
      ApiLogger.logError(method: 'POST', uri: uri, duration: stopwatch.elapsed, error: err);
    } catch (e) {
      stopwatch.stop();
      ApiLogger.logError(method: 'POST', uri: uri, duration: stopwatch.elapsed, error: e);
    }
  }

  @override
  Future<UserModel> updateProfile({
    required String token,
    required Map<String, dynamic> data,
  }) async {
    final endpoint = ApiPath.usersProfile;
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    final headers = {
      'accept': '*/*',
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json; charset=utf-8',
    };

    ApiLogger.logRequest(
      method: 'PATCH',
      uri: uri,
      headers: headers,
      body: data,
    );

    try {
      final httpRequest = await _client.patchUrl(uri).timeout(_requestTimeout);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      final bodyBytes = utf8.encode(jsonEncode(data));
      httpRequest.contentLength = bodyBytes.length;
      httpRequest.add(bodyBytes);

      final httpResponse = await httpRequest.close().timeout(_requestTimeout);
      stopwatch.stop();

      final responseBody = await httpResponse
          .transform(utf8.decoder)
          .join()
          .timeout(_requestTimeout);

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

        if (decodedJson is Map<String, dynamic>) {
          return UserModel.fromJson(decodedJson, token);
        } else {
          double? toDouble(dynamic v) =>
              v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '');
          return UserModel(
            name: data['name']?.toString() ?? '',
            phone: '',
            role: 'buyer',
            avatarUrl: data['avatarUrl']?.toString(),
            district: data['district']?.toString(),
            address: data['address']?.toString(),
            latitude: toDouble(data['latitude'] ?? data['lat']),
            longitude: toDouble(data['longitude'] ?? data['lng'] ?? data['long']),
          );
        }
      } else if (httpResponse.statusCode == 401) {
        ApiLogger.logError(
          method: 'PATCH',
          uri: uri,
          statusCode: 401,
          duration: stopwatch.elapsed,
          error: 'Access token expired or unauthorized (HTTP 401)',
          body: decodedJson ?? responseBody,
        );
        throw TokenExpiredException(
          'Access token expired or unauthorized (HTTP 401)',
        );
      } else {
        final errorMessage = _extractErrorMessage(
          decodedJson,
          responseBody,
          'Failed to update profile with status ${httpResponse.statusCode}',
        );

        ApiLogger.logError(
          method: 'PATCH',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw AuthApiException(
          errorMessage,
          statusCode: httpResponse.statusCode,
        );
      }
    } on SocketException catch (e) {
      stopwatch.stop();
      final err = 'Cannot connect to server at ${uri.host}:${uri.port} ($e)';
      ApiLogger.logError(method: 'PATCH', uri: uri, duration: stopwatch.elapsed, error: err);
      throw AuthApiException(err, isNetworkError: true);
    } on TimeoutException catch (_) {
      stopwatch.stop();
      const err = 'Connection timed out while updating profile.';
      ApiLogger.logError(method: 'PATCH', uri: uri, duration: stopwatch.elapsed, error: err);
      throw const AuthApiException(err, isNetworkError: true);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
        ApiLogger.logError(method: 'PATCH', uri: uri, duration: stopwatch.elapsed, error: e);
      }
      rethrow;
    }
  }

  @override
  Future<UserModel> submitKyc({
    required String token,
    required String nidNumber,
    required UploadFileItem nidFront,
    required UploadFileItem nidBack,
  }) async {
    final endpoint = ApiPath.kycSubmit;
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();
    final boundary = '----ChashiBhaiKyc${DateTime.now().millisecondsSinceEpoch}';

    final headers = {
      'accept': '*/*',
      'Authorization': 'Bearer $token',
      'Content-Type': 'multipart/form-data; boundary=$boundary',
    };

    ApiLogger.logRequest(
      method: 'POST',
      uri: uri,
      headers: headers,
      body: {
        'nidNumber': nidNumber,
        'nidFront': '${nidFront.name} (${nidFront.bytes.length} bytes, ${nidFront.mimeType})',
        'nidBack': '${nidBack.name} (${nidBack.bytes.length} bytes, ${nidBack.mimeType})',
      },
    );

    try {
      final httpRequest = await _client.postUrl(uri).timeout(_requestTimeout);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));

      List<int> filePartHeader(String fieldName, UploadFileItem item) => utf8.encode(
            '--$boundary\r\n'
            'Content-Disposition: form-data; name="$fieldName"; filename="${item.name}"\r\n'
            'Content-Type: ${item.mimeType}\r\n\r\n',
          );

      final frontHeader = filePartHeader('nidFront', nidFront);
      final backHeader = filePartHeader('nidBack', nidBack);
      final crlf = utf8.encode('\r\n');
      final nidNumberPart = utf8.encode(
        '--$boundary\r\n'
        'Content-Disposition: form-data; name="nidNumber"\r\n\r\n'
        '$nidNumber\r\n',
      );
      final closing = utf8.encode('--$boundary--\r\n');

      httpRequest.contentLength = frontHeader.length +
          nidFront.bytes.length +
          crlf.length +
          backHeader.length +
          nidBack.bytes.length +
          crlf.length +
          nidNumberPart.length +
          closing.length;

      httpRequest.add(frontHeader);
      httpRequest.add(nidFront.bytes);
      httpRequest.add(crlf);
      httpRequest.add(backHeader);
      httpRequest.add(nidBack.bytes);
      httpRequest.add(crlf);
      httpRequest.add(nidNumberPart);
      httpRequest.add(closing);

      final httpResponse = await httpRequest.close().timeout(_requestTimeout);
      stopwatch.stop();

      final responseBody = await httpResponse
          .transform(utf8.decoder)
          .join()
          .timeout(_requestTimeout);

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
          return UserModel.fromJson(decodedJson, token);
        }
        return UserModel(
          name: '',
          phone: '',
          role: 'buyer',
          nidNumber: nidNumber,
          kycStatus: 'pending',
        );
      } else if (httpResponse.statusCode == 401) {
        ApiLogger.logError(
          method: 'POST',
          uri: uri,
          statusCode: 401,
          duration: stopwatch.elapsed,
          error: 'Access token expired or unauthorized (HTTP 401)',
          body: decodedJson ?? responseBody,
        );
        throw TokenExpiredException(
          'Access token expired or unauthorized (HTTP 401)',
        );
      } else {
        final errorMessage = _extractErrorMessage(
          decodedJson,
          responseBody,
          'Failed to submit KYC with status ${httpResponse.statusCode}',
        );
        ApiLogger.logError(
          method: 'POST',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );
        throw AuthApiException(
          errorMessage,
          statusCode: httpResponse.statusCode,
        );
      }
    } on SocketException catch (e) {
      stopwatch.stop();
      final err =
          'Cannot connect to server at ${uri.host}${uri.hasPort ? ':${uri.port}' : ''} ($e). Please check your internet connection.';
      ApiLogger.logError(method: 'POST', uri: uri, duration: stopwatch.elapsed, error: err);
      throw AuthApiException(err, isNetworkError: true);
    } on TimeoutException catch (_) {
      stopwatch.stop();
      const err = 'Connection timed out while submitting KYC documents.';
      ApiLogger.logError(method: 'POST', uri: uri, duration: stopwatch.elapsed, error: err);
      throw const AuthApiException(err, isNetworkError: true);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
        ApiLogger.logError(method: 'POST', uri: uri, duration: stopwatch.elapsed, error: e);
      }
      rethrow;
    }
  }
}
