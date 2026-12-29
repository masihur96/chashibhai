import 'dart:convert';
import 'dart:io';

import '../../../../configs/network/api_logger.dart';
import '../../../../core/constants/api_path.dart';
import '../../../../core/models/models.dart';
import '../../../../core/services/token_refresh_service.dart';
import '../../../../core/services/upload_service.dart';
import '../../../../core/utils/storage_service.dart';
import '../models/create_demand_request_model.dart';
import '../models/update_demand_request_model.dart';
import '../models/create_bid_request_model.dart';
import '../models/create_demand_offer_request_model.dart';
import '../models/create_negotiation_request_model.dart';

abstract class BuyerRemoteDataSource {
  Future<DemandPost> createDemand({
    required CreateDemandRequestModel request,
    String? token,
  });

  Future<List<String>> uploadImages({
    required List<UploadFileItem> files,
    String? token,
  });

  Future<List<DemandPost>> getMyDemands({
    int page = 1,
    int limit = 10,
    String? search,
    String? productName,
    double? minPrice,
    double? maxPrice,
    String? tradeType,
    String? status,
    String? token,
  });

  Future<List<DemandPost>> getDemands({
    int? page,
    int? limit,
    String? tradeType,
    String? status,
    String? search,
    String? token,
  });

  Future<Bid> createBid({
    required CreateBidRequestModel request,
    String? token,
  });

  Future<List<Product>> getAvailableProducts({
    int page = 1,
    int limit = 20,
    String? category,
    String? search,
    String? token,
  });

  Future<Product?> getProductById({
    required String id,
    String? token,
  });

  Future<List<Bid>> getBidsByProductId({
    required String productId,
    String? token,
  });

  Future<List<Bid>> getMyBids({
    String? token,
  });

  Future<List<Negotiation>> getMyNegotiations({
    String? token,
  });

  Future<List<Negotiation>> getNegotiationsByProductId({
    required String productId,
    String? token,
  });

  Future<DemandOffer> submitDemandOffer({
    required String demandId,
    required CreateDemandOfferRequestModel request,
    String? token,
  });

  Future<List<DemandOffer>> getDemandOffers({
    required String demandId,
    String? token,
  });

  Future<DemandPost> getDemandById({
    required String demandId,
    String? token,
  });

  Future<AcceptDemandOfferResult> acceptDemandOffer({
    required String demandId,
    required String offerId,
    String? token,
  });

  Future<DemandPost> updateDemand({
    required String demandId,
    required UpdateDemandRequestModel request,
    String? token,
  });

  Future<bool> deleteDemand({
    required String demandId,
    String? token,
  });

  Future<Negotiation> createNegotiation({
    required CreateNegotiationRequestModel request,
    String? token,
  });

  Future<Negotiation> getNegotiationById({
    required String negotiationId,
    String? token,
  });

  Future<Negotiation> submitNegotiationOffer({
    required String negotiationId,
    required double amount,
    double? quantity,
    String? note,
    String? token,
  });

  Future<Negotiation> acceptNegotiation({
    required String negotiationId,
    String? token,
  });

  Future<Negotiation> rejectNegotiation({
    required String negotiationId,
    String? token,
  });

  Future<bool> cancelAuctionBid({
    required String productId,
    String? token,
  });

  Future<Map<String, dynamic>> closeAuction({
    required String productId,
    String? token,
  });

  Future<Bid?> getAuctionWinner({
    required String productId,
    String? token,
  });

  Future<List<DirectoryUser>> getDirectoryUsers({
    required bool fetchBuyers,
    String? search,
    String? district,
    bool? isVerified,
    int page = 1,
    int limit = 20,
    String? token,
  });
}

class BuyerRemoteDataSourceImpl implements BuyerRemoteDataSource {
  final HttpClient _client;
  final UploadService _uploadService;

  /// Default fallback token from user curl specification
  static const String defaultFallbackToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIzOTVlMjQzOS0wOTlmLTQxZGEtYTczOS0wMTlmNWEwOGU1MDQiLCJwaG9uZSI6Ijg4MDE0MDcwNzAzMTEiLCJlbWFpbCI6IiIsInJvbGUiOiJidXllciIsImlhdCI6MTc5NTI0MzEwNSwiZXhwIjoxNzk1MjQ0MDA1fQ.BtzvQslgjVYxDxLMLX1w_QmrRcZCI6acecmsbrvzByk';

  /// Default my demands filter token from curl specification
  static const String defaultMyDemandsFilterToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIzOTVlMjQzOS0wOTlmLTQxZGEtYTczOS0wMTlmNWEwOGU1MDQiLCJwaG9uZSI6Ijg4MDE0MDcwNzAzMTEiLCJlbWFpbCI6IiIsInJvbGUiOiJidXllciIsImlhdCI6MTc5NTI0MzEwNSwiZXhwIjoxNzk1MjQ0MDA1fQ.BtzvQslgjVYxDxLMLX1w_QmrRcZCI6acecmsbrvzByk';

  /// Default accept offer token from curl specification
  static const String defaultAcceptOfferToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIzOTVlMjQzOS0wOTlmLTQxZGEtYTczOS0wMTlmNWEwOGU1MDQiLCJwaG9uZSI6Ijg4MDE0MDcwNzAzMTEiLCJlbWFpbCI6IiIsInJvbGUiOiJidXllciIsImlhdCI6MTc5NTIzMDQ4OCwiZXhwIjoxNzk1MjMxMzg4fQ.Bz507CiQ8S1aVUftQiGHshCt7ShDNFTZ6osiVm4_Zcw';

  /// Default demand offers token from curl specification
  static const String defaultDemandOffersToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIzOTVlMjQzOS0wOTlmLTQxZGEtYTczOS0wMTlmNWEwOGU1MDQiLCJwaG9uZSI6Ijg4MDE0MDcwNzAzMTEiLCJlbWFpbCI6IiIsInJvbGUiOiJidXllciIsImlhdCI6MTc5NTIyODY4NSwiZXhwIjoxNzk1MjI5NTg1fQ.tOmmN802nMfarpXhPLyKzrG4lhDAlptRY_8m_yWpnfw';

  /// Default farmer demands token from curl specification
  static const String defaultFarmerDemandsToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiI5MmY2ODM5YS01ZDBjLTQwYTctYmQ5Mi1hNTA4MGNkOGIwNzAiLCJwaG9uZSI6Ijg4MDE3NDA3MTkyMDUiLCJlbWFpbCI6IiIsInJvbGUiOiJmYXJtZXIiLCJpYXQiOjE3OTUxODA4ODcsImV4cCI6MTc5NTE4MTc4N30.VUKDsD7Ihas2X2ANxB6-K89f-L1Rp5uWhTJGf4q_lFc';

  /// Default demand offer token from curl specification
  static const String defaultDemandOfferToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiI5MmY2ODM5YS01ZDBjLTQwYTctYmQ5Mi1hNTA4MGNkOGIwNzAiLCJwaG9uZSI6Ijg4MDE3NDA3MTkyMDUiLCJlbWFpbCI6IiIsInJvbGUiOiJmYXJtZXIiLCJpYXQiOjE3OTUxOTk1NjEsImV4cCI6MTc5NTIwMDQ2MX0.YIPpOSg4keK6Ck-FfnrQDXlyUh_zSd-LxpMHS7Vnp-s';

  /// Default update/delete demand token from curl specification
  static const String defaultUpdateDeleteDemandToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiI0ZTc0MTU1Ni0wYzhlLTRjMGQtYWNhYS0wMzlkYjU0NmI3NmIiLCJwaG9uZSI6Ijg4MDE3NDA3MTkyMDUiLCJlbWFpbCI6IiIsInJvbGUiOiJidXllciIsImlhdCI6MTc5Njc1MTEzMSwiZXhwIjoxNzk2NzUyMDMxfQ.P159gLrpZ_rEsF8Vq1OgUPr-MEevZodgpft4G2aNcfs';

  /// Default product negotiations token from curl specification
  static const String defaultProductNegotiationsToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIwN2M4NGQ5OS02N2Q5LTRlYTMtOGM0Yi05NDY3Nzk4NzBjZjIiLCJwaG9uZSI6Ijg4MDE0MDcwNzAzMTIiLCJlbWFpbCI6IiIsInJvbGUiOiJmYXJtZXIiLCJpYXQiOjE3OTY5NzYxODAsImV4cCI6MTc5Njk3NzA4MH0._L3AqcLT8PxV9mA34UIDyRIcUWwVBYIhXWBsyRCEpcY';

  BuyerRemoteDataSourceImpl({HttpClient? client, UploadService? uploadService})
      : _client = client ?? HttpClient(),
        _uploadService = uploadService ?? UploadService(client: client) {
    _client.connectionTimeout = const Duration(seconds: 15);
  }

  @override
  Future<List<String>> uploadImages({
    required List<UploadFileItem> files,
    String? token,
  }) async {
    return await _uploadService.uploadFiles(
      items: files,
      token: token,
    );
  }

  @override
  Future<DemandPost> createDemand({
    required CreateDemandRequestModel request,
    String? token,
  }) async {
    final endpoint = ApiPath.demands;
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    // Resolve bearer token: explicit param -> StorageService -> default fallback token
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
          final demandMap = decodedJson['data'] is Map<String, dynamic>
              ? decodedJson['data'] as Map<String, dynamic>
              : (decodedJson['demand'] is Map<String, dynamic>
                  ? decodedJson['demand'] as Map<String, dynamic>
                  : decodedJson);

          return DemandPost.fromJson(demandMap);
        } else {
          return DemandPost(
            id: 'd_${DateTime.now().millisecondsSinceEpoch}',
            buyerId: 'buyer_current',
            productName: request.productName,
            quantity: request.quantity,
            callingPrice: request.callingPrice,
            deliveryLocation: request.deliveryLocation,
            expiryTime: request.expiryTime,
            status: DemandStatus.active,
            tradeType: _parseTradeType(request.tradeType),
            imageUrl: request.imageUrl,
          );
        }
      } else if (httpResponse.statusCode == 401) {
        // Attempt to refresh token if available in Hive
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await createDemand(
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
      } else {
        String errorMessage =
            'Failed to create demand (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['message']?.toString() ??
              decodedJson['error']?.toString() ??
              decodedJson['detail']?.toString() ??
              errorMessage;
        } else if (responseBody.isNotEmpty) {
          errorMessage = responseBody;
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
      final err =
          'Cannot connect to server at ${uri.host}:${uri.port} ($e). Please check if backend is running.';
      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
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

  @override
  Future<List<DemandPost>> getMyDemands({
    int page = 1,
    int limit = 10,
    String? search,
    String? productName,
    double? minPrice,
    double? maxPrice,
    String? tradeType,
    String? status,
    String? token,
  }) async {
    final endpoint = ApiPath.myDemands;
    final baseUri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    final queryParameters = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };

    if (search != null && search.isNotEmpty) {
      queryParameters['search'] = search;
    }
    if (productName != null && productName.isNotEmpty) {
      queryParameters['product_name'] = productName;
    }
    if (minPrice != null) {
      final minStr = minPrice.truncateToDouble() == minPrice
          ? minPrice.toInt().toString()
          : minPrice.toString();
      queryParameters['minPrice'] = minStr;
      queryParameters['min_price'] = minStr;
    }
    if (maxPrice != null) {
      final maxStr = maxPrice.truncateToDouble() == maxPrice
          ? maxPrice.toInt().toString()
          : maxPrice.toString();
      queryParameters['maxPrice'] = maxStr;
      queryParameters['max_price'] = maxStr;
    }
    if (tradeType != null && tradeType.isNotEmpty) {
      queryParameters['tradeType'] = tradeType;
      queryParameters['trade_type'] = tradeType;
    }
    if (status != null && status.isNotEmpty) {
      queryParameters['status'] = status;
    }

    final uri = baseUri.replace(queryParameters: queryParameters);

    // Resolve bearer token: explicit param -> StorageService (no stale fallback)
    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }

    final headers = <String, String>{
      'accept': '*/*',
      if (resolvedToken != null && resolvedToken.isNotEmpty)
        'Authorization': 'Bearer $resolvedToken',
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

        final List<DemandPost> demands = [];
        if (decodedJson is Map<String, dynamic>) {
          final data = decodedJson['data'];
          if (data is List) {
            for (final item in data) {
              if (item is Map<String, dynamic>) {
                demands.add(DemandPost.fromJson(item));
              }
            }
          } else if (decodedJson['demands'] is List) {
            for (final item in decodedJson['demands']) {
              if (item is Map<String, dynamic>) {
                demands.add(DemandPost.fromJson(item));
              }
            }
          }
        } else if (decodedJson is List) {
          for (final item in decodedJson) {
            if (item is Map<String, dynamic>) {
              demands.add(DemandPost.fromJson(item));
            }
          }
        }
        return demands;
      } else if (httpResponse.statusCode == 401) {
        // Attempt to refresh token if a refresh token is saved in Hive
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await getMyDemands(
              page: page,
              limit: limit,
              search: search,
              productName: productName,
              minPrice: minPrice,
              maxPrice: maxPrice,
              tradeType: tradeType,
              status: status,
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
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw Exception(errorMessage);
      } else {
        String errorMessage =
            'Failed to fetch demands (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['message']?.toString() ??
              decodedJson['error']?.toString() ??
              decodedJson['detail']?.toString() ??
              errorMessage;
        } else if (responseBody.isNotEmpty) {
          errorMessage = responseBody;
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
      final err =
          'Cannot connect to server at ${uri.host}:${uri.port} ($e). Please check if backend is running.';
      ApiLogger.logError(
        method: 'GET',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          duration: stopwatch.elapsed,
          error: e,
        );
      }
      rethrow;
    }
  }

  @override
  Future<List<DemandPost>> getDemands({
    int? page,
    int? limit,
    String? tradeType,
    String? status,
    String? search,
    String? token,
  }) async {
    final endpoint = ApiPath.demands;
    final baseUri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    final queryParameters = <String, String>{};

    if (page != null) {
      queryParameters['page'] = page.toString();
    }
    if (limit != null) {
      queryParameters['limit'] = limit.toString();
    }
    if (tradeType != null && tradeType.isNotEmpty) {
      queryParameters['tradeType'] = tradeType;
      queryParameters['trade_type'] = tradeType;
    }
    if (status != null && status.isNotEmpty) {
      queryParameters['status'] = status;
    }
    if (search != null && search.isNotEmpty) {
      queryParameters['search'] = search;
    }

    final uri = queryParameters.isEmpty
        ? baseUri
        : baseUri.replace(queryParameters: queryParameters);

    // Resolve bearer token: explicit parameter -> StorageService (optional for public GET)
    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }

    final headers = <String, String>{
      'accept': '*/*',
      if (resolvedToken != null && resolvedToken.isNotEmpty)
        'Authorization': 'Bearer $resolvedToken',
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
      stopwatch.stop();

      final responseBody = await httpResponse.transform(utf8.decoder).join();

      dynamic decodedJson;
      try {
        decodedJson = jsonDecode(responseBody);
      } catch (_) {
        decodedJson = null;
      }

      if (httpResponse.statusCode == 200) {
        ApiLogger.logResponse(
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );

        final List<dynamic> items;
        if (decodedJson is Map<String, dynamic>) {
          if (decodedJson['data'] is List) {
            items = decodedJson['data'] as List<dynamic>;
          } else if (decodedJson['demands'] is List) {
            items = decodedJson['demands'] as List<dynamic>;
          } else {
            items = [];
          }
        } else if (decodedJson is List) {
          items = decodedJson;
        } else {
          items = [];
        }

        return items
            .map((item) => DemandPost.fromJson(item as Map<String, dynamic>))
            .toList();
      } else if (httpResponse.statusCode == 401) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await getDemands(
              page: page,
              limit: limit,
              tradeType: tradeType,
              status: status,
              search: search,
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
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw Exception(errorMessage);
      } else {
        String errorMessage =
            'Failed to fetch demands (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['message']?.toString() ??
              decodedJson['error']?.toString() ??
              decodedJson['detail']?.toString() ??
              errorMessage;
        } else if (responseBody.isNotEmpty) {
          errorMessage = responseBody;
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
      final err =
          'Cannot connect to server at ${uri.host}:${uri.port} ($e). Please check if backend is running.';
      ApiLogger.logError(
        method: 'GET',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          duration: stopwatch.elapsed,
          error: e,
        );
      }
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

  @override
  Future<Bid> createBid({
    required CreateBidRequestModel request,
    String? token,
  }) async {
    final endpoint = ApiPath.bids;
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    // Resolve bearer token: explicit param -> StorageService -> default fallback token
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
      'Content-Type': 'application/json',
    };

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
          final bidMap = decodedJson['data'] is Map<String, dynamic>
              ? decodedJson['data'] as Map<String, dynamic>
              : (decodedJson['bid'] is Map<String, dynamic>
                  ? decodedJson['bid'] as Map<String, dynamic>
                  : decodedJson);
          return Bid.fromJson(bidMap);
        } else {
          return Bid(
            id: 'b_${DateTime.now().millisecondsSinceEpoch}',
            productId: request.productId,
            buyerId: '395e2439-099f-41da-a739-019f5a08e504',
            amount: request.amount,
            createdAt: DateTime.now(),
          );
        }
      } else if (httpResponse.statusCode == 401) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await createBid(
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
      } else {
        String errorMessage =
            'Failed to place bid (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['message']?.toString() ??
              decodedJson['error']?.toString() ??
              decodedJson['detail']?.toString() ??
              errorMessage;
        } else if (responseBody.isNotEmpty) {
          errorMessage = responseBody;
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
      final err =
          'Cannot connect to server at ${uri.host}:${uri.port} ($e). Please check if backend is running.';
      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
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

  @override
  Future<List<Product>> getAvailableProducts({
    int page = 1,
    int limit = 20,
    String? category,
    String? search,
    String? token,
  }) async {
    final endpoint = ApiPath.products;
    final baseUri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    final queryParameters = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (category != null && category.isNotEmpty && category != 'All') {
      queryParameters['category'] = category;
    }
    if (search != null && search.isNotEmpty) {
      queryParameters['search'] = search;
    }

    final uri = baseUri.replace(queryParameters: queryParameters);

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

    ApiLogger.logRequest(
      method: 'GET',
      uri: uri,
      headers: headers,
    );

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

        final List<Product> products = [];
        if (decodedJson is Map<String, dynamic>) {
          final data = decodedJson['data'] ?? decodedJson['products'];
          if (data is List) {
            for (final item in data) {
              if (item is Map<String, dynamic>) {
                products.add(Product.fromJson(item));
              }
            }
          }
        } else if (decodedJson is List) {
          for (final item in decodedJson) {
            if (item is Map<String, dynamic>) {
              products.add(Product.fromJson(item));
            }
          }
        }
        return products;
      } else {
        throw Exception('Failed to fetch available products (${httpResponse.statusCode})');
      }
    } catch (e) {
      stopwatch.stop();
      rethrow;
    }
  }

  @override
  Future<Product?> getProductById({
    required String id,
    String? token,
  }) async {
    final endpoint = ApiPath.productById(id);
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

    ApiLogger.logRequest(
      method: 'GET',
      uri: uri,
      headers: headers,
    );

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
          final productMap = decodedJson['data'] is Map<String, dynamic>
              ? decodedJson['data'] as Map<String, dynamic>
              : (decodedJson['product'] is Map<String, dynamic>
                  ? decodedJson['product'] as Map<String, dynamic>
                  : decodedJson);
          return Product.fromJson(productMap);
        }
        return null;
      } else {
        return null;
      }
    } catch (e) {
      stopwatch.stop();
      return null;
    }
  }

  @override
  Future<List<Bid>> getBidsByProductId({
    required String productId,
    String? token,
  }) async {
    final endpoint = ApiPath.bidsByProduct(productId);
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    // Resolve bearer token when available (bids/product is also publicly readable)
    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = await StorageService().getAccessToken();
    }

    final headers = <String, String>{
      'accept': '*/*',
      if (resolvedToken != null && resolvedToken.isNotEmpty)
        'Authorization': 'Bearer $resolvedToken',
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

        final List<Bid> bids = [];
        if (decodedJson is Map<String, dynamic>) {
          final data = decodedJson['data'] ?? decodedJson['bids'] ?? decodedJson['result'];
          if (data is List) {
            for (final item in data) {
              if (item is Map<String, dynamic>) {
                bids.add(Bid.fromJson(item));
              }
            }
          }
        } else if (decodedJson is List) {
          for (final item in decodedJson) {
            if (item is Map<String, dynamic>) {
              bids.add(Bid.fromJson(item));
            }
          }
        }
        return bids;
      } else if (httpResponse.statusCode == 401) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await getBidsByProductId(
              productId: productId,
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
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw Exception(errorMessage);
      } else {
        String errorMessage =
            'Failed to fetch product bids (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['message']?.toString() ??
              decodedJson['error']?.toString() ??
              decodedJson['detail']?.toString() ??
              errorMessage;
        } else if (responseBody.isNotEmpty) {
          errorMessage = responseBody;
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
      final err =
          'Cannot connect to server at ${uri.host}:${uri.port} ($e). Please check if backend is running.';
      ApiLogger.logError(
        method: 'GET',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          duration: stopwatch.elapsed,
          error: e,
        );
      }
      rethrow;
    }
  }

  @override
  Future<List<Negotiation>> getMyNegotiations({
    String? token,
  }) async {
    return await _fetchNegotiationsList(
      endpoint: ApiPath.myNegotiations,
      token: token,
      fallbackToken: defaultFallbackToken,
    );
  }

  @override
  Future<List<Negotiation>> getNegotiationsByProductId({
    required String productId,
    String? token,
  }) async {
    return await _fetchNegotiationsList(
      endpoint: ApiPath.negotiationsByProduct(productId),
      token: token,
      fallbackToken: defaultProductNegotiationsToken,
    );
  }

  Future<List<Negotiation>> _fetchNegotiationsList({
    required String endpoint,
    String? token,
    required String fallbackToken,
    bool allowRetry = true,
  }) async {
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = await StorageService().getAccessToken();
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = fallbackToken;
    }

    final headers = {
      'accept': '*/*',
      'Authorization': 'Bearer $resolvedToken',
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

        final List<Negotiation> list = [];
        if (decodedJson is Map<String, dynamic>) {
          final data = decodedJson['data'] ??
              decodedJson['negotiations'] ??
              decodedJson['result'];
          if (data is List) {
            for (final item in data) {
              if (item is Map<String, dynamic>) {
                list.add(Negotiation.fromJson(item));
              }
            }
          }
        } else if (decodedJson is List) {
          for (final item in decodedJson) {
            if (item is Map<String, dynamic>) {
              list.add(Negotiation.fromJson(item));
            }
          }
        }
        return list;
      } else if (httpResponse.statusCode == 401 && allowRetry) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await _fetchNegotiationsList(
              endpoint: endpoint,
              token: refreshedToken,
              fallbackToken: fallbackToken,
              allowRetry: false,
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
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );
        throw Exception(errorMessage);
      } else {
        String errorMessage =
            'Failed to fetch negotiations (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['message']?.toString() ??
              decodedJson['error']?.toString() ??
              decodedJson['detail']?.toString() ??
              errorMessage;
        } else if (responseBody.isNotEmpty) {
          errorMessage = responseBody;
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
      final err =
          'Cannot connect to server at ${uri.host}:${uri.port} ($e). Please check if backend is running.';
      ApiLogger.logError(
        method: 'GET',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          duration: stopwatch.elapsed,
          error: e,
        );
      }
      rethrow;
    }
  }

  @override
  Future<List<Bid>> getMyBids({
    String? token,
  }) async {
    final endpoint = ApiPath.myBids;
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    // Resolve bearer token: explicit param -> StorageService -> default fallback token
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

    ApiLogger.logRequest(
      method: 'GET',
      uri: uri,
      headers: headers,
    );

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

        final List<Bid> bids = [];
        if (decodedJson is Map<String, dynamic>) {
          final data = decodedJson['data'] ?? decodedJson['bids'] ?? decodedJson['result'];
          if (data is List) {
            for (final item in data) {
              if (item is Map<String, dynamic>) {
                bids.add(Bid.fromJson(item));
              }
            }
          }
        } else if (decodedJson is List) {
          for (final item in decodedJson) {
            if (item is Map<String, dynamic>) {
              bids.add(Bid.fromJson(item));
            }
          }
        }
        return bids;
      } else if (httpResponse.statusCode == 401) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await getMyBids(token: refreshedToken);
          }
        }

        String errorMessage = 'Unauthorized or token expired';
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
      } else {
        String errorMessage =
            'Failed to fetch my bids (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['message']?.toString() ??
              decodedJson['error']?.toString() ??
              decodedJson['detail']?.toString() ??
              errorMessage;
        } else if (responseBody.isNotEmpty) {
          errorMessage = responseBody;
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
      final err =
          'Cannot connect to server at ${uri.host}:${uri.port} ($e). Please check if backend is running.';
      ApiLogger.logError(
        method: 'GET',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          duration: stopwatch.elapsed,
          error: e,
        );
      }
      rethrow;
    }
  }

  TradeType _parseTradeType(String type) {
    switch (type.toLowerCase()) {
      case 'auction':
        return TradeType.auction;
      case 'both':
        return TradeType.both;
      case 'negotiation':
      default:
        return TradeType.negotiation;
    }
  }

  /// Submits an offer on an active demand post using POST /api/v1/demands/{demandId}/offer
  @override
  Future<DemandOffer> submitDemandOffer({
    required String demandId,
    required CreateDemandOfferRequestModel request,
    String? token,
  }) async {
    final endpoint = ApiPath.demandOffer(demandId);
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    // Resolve bearer token: explicit param -> StorageService -> defaultDemandOfferToken
    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultDemandOfferToken;
    }

    final headers = <String, String>{
      'accept': '*/*',
      'Content-Type': 'application/json',
    };
    if (resolvedToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $resolvedToken';
    }

    final requestBody = request.toJson();

    ApiLogger.logRequest(
      method: 'POST',
      uri: uri,
      headers: headers,
      body: requestBody,
    );

    try {
      final httpRequest = await _client.postUrl(uri);
      headers.forEach((key, value) {
        httpRequest.headers.set(key, value);
      });

      final bodyBytes = utf8.encode(jsonEncode(requestBody));
      httpRequest.contentLength = bodyBytes.length;
      httpRequest.add(bodyBytes);
      final httpResponse = await httpRequest.close();
      final responseBody = await httpResponse.transform(utf8.decoder).join();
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
              method: 'POST',
              uri: uri,
              headers: retryHeaders,
              body: requestBody,
            );

            final retryRequest = await _client.postUrl(uri);
            retryHeaders.forEach((key, value) {
              retryRequest.headers.set(key, value);
            });
            retryRequest.contentLength = bodyBytes.length;
            retryRequest.add(bodyBytes);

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
                method: 'POST',
                uri: uri,
                statusCode: retryResponse.statusCode,
                duration: stopwatch.elapsed,
                body: retryDecoded ?? retryBody,
              );

              final data = retryDecoded is Map<String, dynamic> &&
                      retryDecoded.containsKey('data')
                  ? retryDecoded['data']
                  : retryDecoded;
              return DemandOffer.fromJson(data as Map<String, dynamic>);
            }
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

        final data = decodedJson is Map<String, dynamic> &&
                decodedJson.containsKey('data')
            ? decodedJson['data']
            : decodedJson;
        return DemandOffer.fromJson(data as Map<String, dynamic>);
      } else {
        String errorMessage =
            'Failed to submit demand offer (Status code ${httpResponse.statusCode})';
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
      final err = 'Cannot connect to server at ${uri.host}:${uri.port} ($e)';
      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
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

  /// Fetches offers submitted for a demand using GET /api/v1/demands/{demandId}/offers
  @override
  Future<List<DemandOffer>> getDemandOffers({
    required String demandId,
    String? token,
  }) async {
    final endpoint = ApiPath.demandOffers(demandId);
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    // Resolve bearer token: explicit param -> StorageService
    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }

    final headers = <String, String>{
      'accept': '*/*',
    };
    if (resolvedToken != null && resolvedToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $resolvedToken';
    }

    ApiLogger.logRequest(
      method: 'GET',
      uri: uri,
      headers: headers,
    );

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

        final List<DemandOffer> offers = [];
        if (decodedJson is Map<String, dynamic>) {
          final data = decodedJson['data'] ?? decodedJson['offers'] ?? decodedJson['result'];
          if (data is List) {
            for (final item in data) {
              if (item is Map<String, dynamic>) {
                offers.add(DemandOffer.fromJson(item));
              }
            }
          }
        } else if (decodedJson is List) {
          for (final item in decodedJson) {
            if (item is Map<String, dynamic>) {
              offers.add(DemandOffer.fromJson(item));
            }
          }
        }
        return offers;
      } else if (httpResponse.statusCode == 401) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await getDemandOffers(
              demandId: demandId,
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
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw Exception(errorMessage);
      } else {
        String errorMessage =
            'Failed to fetch demand offers (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['message']?.toString() ??
              decodedJson['error']?.toString() ??
              decodedJson['detail']?.toString() ??
              errorMessage;
        } else if (responseBody.isNotEmpty) {
          errorMessage = responseBody;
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
      if (e is! Exception) {
        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          duration: stopwatch.elapsed,
          error: e,
        );
      }
      rethrow;
    }
  }

  /// Fetches details for a single demand using GET /api/v1/demands/{demandId}
  @override
  Future<DemandPost> getDemandById({
    required String demandId,
    String? token,
  }) async {
    final endpoint = ApiPath.demandById(demandId);
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    // Resolve bearer token: explicit param -> StorageService
    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }

    final headers = <String, String>{
      'accept': '*/*',
    };
    if (resolvedToken != null && resolvedToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $resolvedToken';
    }

    ApiLogger.logRequest(
      method: 'GET',
      uri: uri,
      headers: headers,
    );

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
          final data = decodedJson['data'] is Map<String, dynamic>
              ? decodedJson['data'] as Map<String, dynamic>
              : (decodedJson['demand'] is Map<String, dynamic>
                  ? decodedJson['demand'] as Map<String, dynamic>
                  : decodedJson);
          return DemandPost.fromJson(data);
        }
        throw Exception('Unexpected response format when fetching demand details');
      } else if (httpResponse.statusCode == 401) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await getDemandById(
              demandId: demandId,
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
          method: 'GET',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw Exception(errorMessage);
      } else {
        String errorMessage =
            'Failed to fetch demand details (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['message']?.toString() ??
              decodedJson['error']?.toString() ??
              decodedJson['detail']?.toString() ??
              errorMessage;
        } else if (responseBody.isNotEmpty) {
          errorMessage = responseBody;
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
      if (e is! Exception) {
        ApiLogger.logError(
          method: 'GET',
          uri: uri,
          duration: stopwatch.elapsed,
          error: e,
        );
      }
      rethrow;
    }
  }

  /// Accepts an offer on a demand post using POST /api/v1/demands/{demandId}/offers/{offerId}/accept
  @override
  Future<AcceptDemandOfferResult> acceptDemandOffer({
    required String demandId,
    required String offerId,
    String? token,
  }) async {
    final endpoint = ApiPath.acceptDemandOffer(demandId, offerId);
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    // Resolve bearer token: explicit param -> StorageService -> defaultAcceptOfferToken -> defaultFallbackToken
    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultAcceptOfferToken;
    }

    final headers = <String, String>{
      'accept': '*/*',
    };
    if (resolvedToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $resolvedToken';
    }

    ApiLogger.logRequest(
      method: 'POST',
      uri: uri,
      headers: headers,
      body: '',
    );

    try {
      final httpRequest = await _client.postUrl(uri);
      headers.forEach((key, value) => httpRequest.headers.set(key, value));
      httpRequest.write('');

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
          return AcceptDemandOfferResult.fromJson(decodedJson);
        }
        return AcceptDemandOfferResult(
          success: true,
          message: 'Offer accepted successfully.',
          demandId: demandId,
          offerId: offerId,
          status: 'fulfilled',
        );
      } else if (httpResponse.statusCode == 401) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await acceptDemandOffer(
              demandId: demandId,
              offerId: offerId,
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
      } else {
        String errorMessage =
            'Failed to accept demand offer (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['message']?.toString() ??
              decodedJson['error']?.toString() ??
              decodedJson['detail']?.toString() ??
              errorMessage;
        } else if (responseBody.isNotEmpty) {
          errorMessage = responseBody;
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
      final err = 'Cannot connect to server at ${uri.host}:${uri.port} ($e)';
      ApiLogger.logError(
        method: 'POST',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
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

  @override
  Future<DemandPost> updateDemand({
    required String demandId,
    required UpdateDemandRequestModel request,
    String? token,
  }) async {
    final endpoint = ApiPath.demandById(demandId);
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = await StorageService().getAccessToken();
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultUpdateDeleteDemandToken;
    }

    final headers = {
      'accept': '*/*',
      'Authorization': 'Bearer $resolvedToken',
      'Content-Type': 'application/json',
    };

    final requestPayload = request.toJson();

    ApiLogger.logRequest(
      method: 'PATCH',
      uri: uri,
      headers: headers,
      body: requestPayload,
    );

    try {
      final httpRequest = await _client.patchUrl(uri);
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
          method: 'PATCH',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );

        if (decodedJson is Map<String, dynamic>) {
          final demandMap = decodedJson['data'] is Map<String, dynamic>
              ? decodedJson['data'] as Map<String, dynamic>
              : (decodedJson['demand'] is Map<String, dynamic>
                  ? decodedJson['demand'] as Map<String, dynamic>
                  : decodedJson);

          return DemandPost.fromJson(demandMap);
        }

        return DemandPost(
          id: demandId,
          buyerId: 'buyer_current',
          productName: request.productName,
          quantity: request.quantity,
          callingPrice: request.callingPrice,
          deliveryLocation: request.deliveryLocation,
          expiryTime: request.expiryTime,
          status: request.status.toLowerCase() == 'fulfilled'
              ? DemandStatus.fulfilled
              : (request.status.toLowerCase() == 'expired'
                  ? DemandStatus.expired
                  : DemandStatus.active),
          tradeType: _parseTradeType(request.tradeType),
          imageUrl: request.imageUrl,
        );
      } else if (httpResponse.statusCode == 401) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await updateDemand(
              demandId: demandId,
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
          method: 'PATCH',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw Exception(errorMessage);
      } else {
        String errorMessage =
            'Failed to update demand (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['message']?.toString() ??
              decodedJson['error']?.toString() ??
              decodedJson['detail']?.toString() ??
              errorMessage;
        } else if (responseBody.isNotEmpty) {
          errorMessage = responseBody;
        }

        ApiLogger.logError(
          method: 'PATCH',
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
        method: 'PATCH',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
        ApiLogger.logError(
          method: 'PATCH',
          uri: uri,
          duration: stopwatch.elapsed,
          error: e,
        );
      }
      rethrow;
    }
  }

  @override
  Future<bool> deleteDemand({
    required String demandId,
    String? token,
  }) async {
    final endpoint = ApiPath.demandById(demandId);
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = await StorageService().getAccessToken();
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultUpdateDeleteDemandToken;
    }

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
      final httpRequest = await _client.deleteUrl(uri);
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

      if (httpResponse.statusCode == 200 ||
          httpResponse.statusCode == 201 ||
          httpResponse.statusCode == 204) {
        ApiLogger.logResponse(
          method: 'DELETE',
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
            return await deleteDemand(
              demandId: demandId,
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
          method: 'DELETE',
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          error: errorMessage,
          body: decodedJson ?? responseBody,
        );

        throw Exception(errorMessage);
      } else {
        String errorMessage =
            'Failed to delete demand (Status code ${httpResponse.statusCode})';
        if (decodedJson is Map<String, dynamic>) {
          errorMessage = decodedJson['message']?.toString() ??
              decodedJson['error']?.toString() ??
              decodedJson['detail']?.toString() ??
              errorMessage;
        } else if (responseBody.isNotEmpty) {
          errorMessage = responseBody;
        }

        ApiLogger.logError(
          method: 'DELETE',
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
        method: 'DELETE',
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      stopwatch.stop();
      if (e is! Exception) {
        ApiLogger.logError(
          method: 'DELETE',
          uri: uri,
          duration: stopwatch.elapsed,
          error: e,
        );
      }
      rethrow;
    }
  }

  @override
  Future<Negotiation> createNegotiation({
    required CreateNegotiationRequestModel request,
    String? token,
  }) async {
    return await _sendNegotiationRequest(
      method: 'POST',
      endpoint: ApiPath.negotiations,
      body: request.toJson(),
      token: token,
      defaultErrorMessage: 'Failed to create negotiation',
    );
  }

  @override
  Future<Negotiation> getNegotiationById({
    required String negotiationId,
    String? token,
  }) async {
    return await _sendNegotiationRequest(
      method: 'GET',
      endpoint: ApiPath.negotiationById(negotiationId),
      fallbackId: negotiationId,
      fallbackToken: defaultProductNegotiationsToken,
      token: token,
      defaultErrorMessage: 'Failed to fetch negotiation details',
    );
  }

  @override
  Future<Negotiation> submitNegotiationOffer({
    required String negotiationId,
    required double amount,
    double? quantity,
    String? note,
    String? token,
  }) async {
    final payload = <String, dynamic>{
      'amount': amount % 1 == 0 ? amount.toInt() : amount,
      if (quantity != null && quantity > 0)
        'quantity': quantity % 1 == 0 ? quantity.toInt() : quantity,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    };
    return await _sendNegotiationRequest(
      method: 'POST',
      endpoint: ApiPath.negotiationOffer(negotiationId),
      body: payload,
      fallbackId: negotiationId,
      fallbackStatus: NegotiationStatus.countered,
      token: token,
      defaultErrorMessage: 'Failed to submit counter offer',
    );
  }

  @override
  Future<Negotiation> acceptNegotiation({
    required String negotiationId,
    String? token,
  }) async {
    return await _sendNegotiationRequest(
      method: 'PATCH',
      endpoint: ApiPath.acceptNegotiation(negotiationId),
      fallbackId: negotiationId,
      fallbackStatus: NegotiationStatus.accepted,
      token: token,
      defaultErrorMessage: 'Failed to accept negotiation',
    );
  }

  @override
  Future<Negotiation> rejectNegotiation({
    required String negotiationId,
    String? token,
  }) async {
    return await _sendNegotiationRequest(
      method: 'PATCH',
      endpoint: ApiPath.rejectNegotiation(negotiationId),
      fallbackId: negotiationId,
      fallbackStatus: NegotiationStatus.rejected,
      token: token,
      defaultErrorMessage: 'Failed to reject negotiation',
    );
  }

  Future<Negotiation> _sendNegotiationRequest({
    required String method,
    required String endpoint,
    Map<String, dynamic>? body,
    String? fallbackId,
    NegotiationStatus? fallbackStatus,
    String? fallbackToken,
    String? token,
    required String defaultErrorMessage,
    bool allowRetry = true,
  }) async {
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = fallbackToken ?? defaultFallbackToken;
    }

    final headers = <String, String>{
      'accept': '*/*',
      if (body != null) 'Content-Type': 'application/json',
      if (resolvedToken.isNotEmpty) 'Authorization': 'Bearer $resolvedToken',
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

      if (httpResponse.statusCode >= 200 && httpResponse.statusCode < 300) {
        ApiLogger.logResponse(
          method: method,
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );

        Map<String, dynamic>? negotiationMap;
        if (decodedJson is Map<String, dynamic>) {
          final inner = decodedJson['data'] ??
              decodedJson['negotiation'] ??
              decodedJson['result'];
          if (inner is Map<String, dynamic>) {
            negotiationMap = inner;
          } else if (decodedJson.containsKey('id') ||
              decodedJson.containsKey('_id') ||
              decodedJson.containsKey('status')) {
            negotiationMap = decodedJson;
          }
        }

        if (negotiationMap != null &&
            (negotiationMap.containsKey('id') ||
                negotiationMap.containsKey('_id') ||
                negotiationMap.containsKey('status'))) {
          final parsed = Negotiation.fromJson(negotiationMap);
          if (fallbackId != null &&
              parsed.id.startsWith('n_') &&
              negotiationMap['id'] == null &&
              negotiationMap['_id'] == null) {
            return parsed.copyWith(id: fallbackId);
          }
          return parsed;
        }

        return Negotiation(
          id: fallbackId ?? 'n_${DateTime.now().millisecondsSinceEpoch}',
          productId: body?['productId']?.toString() ?? '',
          demandId: body?['demandId']?.toString(),
          buyerId: body?['buyerId']?.toString() ?? '',
          farmerId: body?['farmerId']?.toString() ?? '',
          status: fallbackStatus ?? NegotiationStatus.pending,
          offerPrice: (body?['amount'] as num?)?.toDouble(),
          initialAmount: (body?['initialAmount'] as num?)?.toDouble(),
          quantity: (body?['quantity'] as num?)?.toDouble(),
          message: body?['note']?.toString(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
      } else if (httpResponse.statusCode == 401 && allowRetry) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await _sendNegotiationRequest(
              method: method,
              endpoint: endpoint,
              body: body,
              fallbackId: fallbackId,
              fallbackStatus: fallbackStatus,
              token: refreshedToken,
              defaultErrorMessage: defaultErrorMessage,
              allowRetry: false,
            );
          }
        }
      }

      String errorMessage =
          '$defaultErrorMessage (Status code ${httpResponse.statusCode})';
      if (decodedJson is Map<String, dynamic>) {
        errorMessage = decodedJson['message']?.toString() ??
            decodedJson['error']?.toString() ??
            decodedJson['detail']?.toString() ??
            errorMessage;
      } else if (responseBody.isNotEmpty) {
        errorMessage = responseBody;
      }

      ApiLogger.logError(
        method: method,
        uri: uri,
        statusCode: httpResponse.statusCode,
        duration: stopwatch.elapsed,
        error: errorMessage,
        body: decodedJson ?? responseBody,
      );

      throw Exception(errorMessage);
    } on SocketException catch (e) {
      stopwatch.stop();
      final err = 'Cannot connect to server at ${uri.host}:${uri.port} ($e)';
      ApiLogger.logError(
        method: method,
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    } catch (e) {
      if (stopwatch.isRunning) stopwatch.stop();
      if (e is! Exception) {
        ApiLogger.logError(
          method: method,
          uri: uri,
          duration: stopwatch.elapsed,
          error: e,
        );
      }
      rethrow;
    }
  }

  Future<dynamic> _sendGenericJsonRequest({
    required String method,
    required String endpoint,
    Map<String, dynamic>? body,
    String? token,
    required String defaultErrorMessage,
    bool allowRetry = true,
  }) async {
    final uri = Uri.parse(endpoint);
    final stopwatch = Stopwatch()..start();

    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }

    final headers = <String, String>{
      'accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (resolvedToken != null && resolvedToken.isNotEmpty)
        'Authorization': 'Bearer $resolvedToken',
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

      if (httpResponse.statusCode >= 200 && httpResponse.statusCode < 300) {
        ApiLogger.logResponse(
          method: method,
          uri: uri,
          statusCode: httpResponse.statusCode,
          duration: stopwatch.elapsed,
          body: decodedJson ?? responseBody,
        );
        return decodedJson ?? responseBody;
      } else if (httpResponse.statusCode == 401 && allowRetry) {
        final refreshToken = await StorageService().getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshedToken = await _attemptRefreshToken(refreshToken);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            return await _sendGenericJsonRequest(
              method: method,
              endpoint: endpoint,
              body: body,
              token: refreshedToken,
              defaultErrorMessage: defaultErrorMessage,
              allowRetry: false,
            );
          }
        }
      }

      String errorMessage =
          '$defaultErrorMessage (Status code ${httpResponse.statusCode})';
      if (decodedJson is Map<String, dynamic>) {
        errorMessage = decodedJson['message']?.toString() ??
            decodedJson['error']?.toString() ??
            decodedJson['detail']?.toString() ??
            errorMessage;
      } else if (responseBody.isNotEmpty) {
        errorMessage = responseBody;
      }

      ApiLogger.logError(
        method: method,
        uri: uri,
        statusCode: httpResponse.statusCode,
        duration: stopwatch.elapsed,
        error: errorMessage,
        body: decodedJson ?? responseBody,
      );
      throw Exception(errorMessage);
    } on SocketException catch (e) {
      stopwatch.stop();
      final err = 'Cannot connect to server at ${uri.host}:${uri.port} ($e)';
      ApiLogger.logError(
        method: method,
        uri: uri,
        duration: stopwatch.elapsed,
        error: err,
      );
      throw Exception(err);
    }
  }

  @override
  Future<bool> cancelAuctionBid({
    required String productId,
    String? token,
  }) async {
    await _sendGenericJsonRequest(
      method: 'POST',
      endpoint: ApiPath.cancelAuctionBid(productId),
      token: token,
      defaultErrorMessage: 'Failed to cancel bid',
    );
    return true;
  }

  @override
  Future<Map<String, dynamic>> closeAuction({
    required String productId,
    String? token,
  }) async {
    final decoded = await _sendGenericJsonRequest(
      method: 'POST',
      endpoint: ApiPath.closeAuction(productId),
      token: token,
      defaultErrorMessage: 'Failed to close auction',
    );
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return {'success': true};
  }

  @override
  Future<Bid?> getAuctionWinner({
    required String productId,
    String? token,
  }) async {
    final decoded = await _sendGenericJsonRequest(
      method: 'GET',
      endpoint: ApiPath.productBidWinner(productId),
      token: token,
      defaultErrorMessage: 'Failed to fetch auction winner',
    );
    if (decoded is Map<String, dynamic>) {
      final inner = decoded['data'] ?? decoded['winner'] ?? decoded['bid'] ?? decoded;
      if (inner is Map<String, dynamic> &&
          (inner.containsKey('id') || inner.containsKey('amount'))) {
        return Bid.fromJson(inner);
      }
    }
    return null;
  }

  @override
  Future<List<DirectoryUser>> getDirectoryUsers({
    required bool fetchBuyers,
    String? search,
    String? district,
    bool? isVerified,
    int page = 1,
    int limit = 20,
    String? token,
  }) async {
    final baseUri = Uri.parse(
      fetchBuyers ? ApiPath.usersBuyers : ApiPath.usersFarmers,
    );
    final params = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (district != null && district.trim().isNotEmpty)
        'district': district.trim(),
      if (isVerified != null) 'isVerified': isVerified.toString(),
    };
    final decoded = await _sendGenericJsonRequest(
      method: 'GET',
      endpoint: baseUri.replace(queryParameters: params).toString(),
      token: token,
      defaultErrorMessage: fetchBuyers
          ? 'Failed to load buyers directory'
          : 'Failed to load farmers directory',
    );
    final List<dynamic> items;
    if (decoded is List) {
      items = decoded;
    } else if (decoded is Map<String, dynamic>) {
      dynamic candidate = decoded['data'] ??
          decoded['users'] ??
          decoded['buyers'] ??
          decoded['farmers'] ??
          decoded['items'];
      if (candidate is Map) {
        candidate = candidate['data'] ??
            candidate['users'] ??
            candidate['buyers'] ??
            candidate['farmers'] ??
            candidate['items'] ??
            candidate['results'];
      }
      items = candidate is List ? candidate : const [];
    } else {
      items = const [];
    }
    return items
        .whereType<Map>()
        .map(
          (item) => DirectoryUser.fromJson(
            Map<String, dynamic>.from(item),
            fallbackRole: fetchBuyers ? UserRole.buyer : UserRole.farmer,
          ),
        )
        .toList();
  }
}
