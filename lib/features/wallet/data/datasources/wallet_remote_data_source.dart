import 'dart:convert';
import 'dart:io';

import '../../../../configs/network/api_logger.dart';
import '../../../../core/constants/api_path.dart';
import '../../../../core/models/models.dart';
import '../../../../core/services/token_refresh_service.dart';
import '../../../../core/utils/storage_service.dart';
import '../models/deposit_request_model.dart';
import '../models/withdraw_request_model.dart';

abstract class WalletRemoteDataSource {
  Future<WalletBalance> getBalance({String? token});

  Future<Transaction> deposit({
    required DepositRequestModel request,
    String? token,
  });

  Future<Transaction> withdraw({
    required WithdrawRequestModel request,
    String? token,
  });

  Future<List<Transaction>> getTransactions({
    String? type,
    int page = 1,
    int limit = 10,
    String? token,
  });

  Future<List<EscrowRecord>> getEscrows({String? token});

  Future<EscrowRecord> getEscrowById({
    required String escrowId,
    String? token,
  });

  Future<OrdersPageResult> getMyOrders({
    String status = 'all',
    int page = 1,
    int limit = 10,
    String? token,
  });

  Future<Order> getOrderById({
    required String orderId,
    String? token,
  });

  Future<Order> placeOrder({
    required String orderId,
    String? token,
  });

  Future<Order> dispatchOrder({
    required String orderId,
    String? token,
  });

  Future<Order> deliverOrder({
    required String orderId,
    String? token,
  });

  Future<Order> cancelOrder({
    required String orderId,
    String? token,
  });

  Future<Order> disputeOrder({
    required String orderId,
    String? reason,
    String? token,
  });

  Future<Map<String, dynamic>?> getOrderInvoice({
    required String orderId,
    String? token,
  });
}

class WalletRemoteDataSourceImpl implements WalletRemoteDataSource {
  final HttpClient _client;

  /// Default my-orders bearer token from user curl specification
  static const String defaultMyOrdersToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIwN2M4NGQ5OS02N2Q5LTRlYTMtOGM0Yi05NDY3Nzk4NzBjZjIiLCJwaG9uZSI6Ijg4MDE0MDcwNzAzMTIiLCJlbWFpbCI6IiIsInJvbGUiOiJmYXJtZXIiLCJpYXQiOjE3OTY5NzYxODAsImV4cCI6MTc5Njk3NzA4MH0._L3AqcLT8PxV9mA34UIDyRIcUWwVBYIhXWBsyRCEpcY';

  WalletRemoteDataSourceImpl({HttpClient? client})
      : _client = client ??
            (HttpClient()
              ..connectionTimeout = const Duration(seconds: 15)
              ..badCertificateCallback =
                  (X509Certificate cert, String host, int port) => true);

  @override
  Future<WalletBalance> getBalance({String? token}) async {
    final decoded = await _sendRequest(
      method: 'GET',
      endpoint: ApiPath.walletBalance,
      token: token,
      acceptHeader: 'application/json',
      defaultErrorMessage: 'Failed to fetch wallet balance',
    );
    final dataMap = _extractMap(decoded, keys: const ['data', 'wallet', 'balance']);
    return WalletBalance.fromJson(dataMap ?? const {});
  }

  @override
  Future<Transaction> deposit({
    required DepositRequestModel request,
    String? token,
  }) async {
    final body = request.toJson();
    final decoded = await _sendRequest(
      method: 'POST',
      endpoint: ApiPath.walletDeposit,
      body: body,
      token: token,
      acceptHeader: 'application/json',
      defaultErrorMessage: 'Failed to deposit funds',
    );
    final txMap = _extractMap(decoded, keys: const ['data', 'transaction', 'result']);
    if (txMap != null && (txMap.containsKey('id') || txMap.containsKey('amount'))) {
      return Transaction.fromJson(txMap);
    }
    return Transaction(
      id: 'dep_${DateTime.now().millisecondsSinceEpoch}',
      userId: '',
      type: TransactionType.deposit,
      amount: request.amount,
      createdAt: DateTime.now(),
      paymentMethod: request.paymentMethod,
      referenceId: request.referenceId,
      note: request.note,
      status: 'completed',
    );
  }

  @override
  Future<Transaction> withdraw({
    required WithdrawRequestModel request,
    String? token,
  }) async {
    final body = request.toJson();
    final decoded = await _sendRequest(
      method: 'POST',
      endpoint: ApiPath.walletWithdraw,
      body: body,
      token: token,
      acceptHeader: 'application/json',
      defaultErrorMessage: 'Failed to submit withdrawal request',
    );
    final txMap = _extractMap(decoded, keys: const ['data', 'transaction', 'result']);
    if (txMap != null && (txMap.containsKey('id') || txMap.containsKey('amount'))) {
      return Transaction.fromJson(txMap);
    }
    return Transaction(
      id: 'wdr_${DateTime.now().millisecondsSinceEpoch}',
      userId: '',
      type: TransactionType.withdrawal,
      amount: request.amount,
      createdAt: DateTime.now(),
      paymentMethod: request.paymentMethod,
      note: request.note,
      status: 'pending',
    );
  }

  @override
  Future<List<Transaction>> getTransactions({
    String? type,
    int page = 1,
    int limit = 10,
    String? token,
  }) async {
    final decoded = await _sendRequest(
      method: 'GET',
      endpoint: ApiPath.walletTransactions(
        type: type,
        page: page,
        limit: limit,
      ),
      token: token,
      acceptHeader: 'application/json',
      defaultErrorMessage: 'Failed to fetch wallet transactions',
    );
    final list = _extractList(
      decoded,
      keys: const ['data', 'transactions', 'items', 'results'],
    );
    return list.map(Transaction.fromJson).toList();
  }

  @override
  Future<List<EscrowRecord>> getEscrows({String? token}) async {
    final decoded = await _sendRequest(
      method: 'GET',
      endpoint: ApiPath.walletEscrow,
      token: token,
      acceptHeader: 'application/json',
      defaultErrorMessage: 'Failed to fetch active escrows',
    );
    final list = _extractList(
      decoded,
      keys: const ['data', 'escrows', 'items', 'results'],
    );
    return list.map(EscrowRecord.fromJson).toList();
  }

  @override
  Future<EscrowRecord> getEscrowById({
    required String escrowId,
    String? token,
  }) async {
    final decoded = await _sendRequest(
      method: 'GET',
      endpoint: ApiPath.walletEscrowById(escrowId),
      token: token,
      acceptHeader: '*/*',
      defaultErrorMessage: 'Failed to fetch escrow details',
    );
    final map = _extractMap(decoded, keys: const ['data', 'escrow', 'result']);
    if (map != null) {
      // Handle payload where { data: { escrow: {...}, transactions: [...] } }
      if (map['escrow'] is Map) {
        final merged = Map<String, dynamic>.from(map['escrow'] as Map);
        merged['transactions'] ??=
            map['transactions'] ?? map['history'] ?? map['transactionHistory'];
        return EscrowRecord.fromJson(merged);
      }
      return EscrowRecord.fromJson(map);
    }
    return EscrowRecord(
      id: escrowId,
      orderId: '',
      amount: 0.0,
      status: 'unknown',
    );
  }

  Future<String> _resolveOrderToken(String? token) async {
    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultMyOrdersToken;
    }
    return resolvedToken;
  }

  @override
  Future<OrdersPageResult> getMyOrders({
    String status = 'all',
    int page = 1,
    int limit = 10,
    String? token,
  }) async {
    final resolvedToken = await _resolveOrderToken(token);

    final decoded = await _sendRequest(
      method: 'GET',
      endpoint: ApiPath.myOrders(
        status: status,
        page: page,
        limit: limit,
      ),
      token: resolvedToken,
      acceptHeader: '*/*',
      defaultErrorMessage: 'Failed to fetch orders',
    );

    final list = _extractList(
      decoded,
      keys: const ['data', 'orders', 'items', 'results'],
    );
    final orders = list.map(Order.fromJson).toList();

    OrdersPaginationMeta meta = OrdersPaginationMeta(
      page: page,
      limit: limit,
      total: orders.length,
      totalPages: 1,
    );
    if (decoded is Map<String, dynamic> && decoded['meta'] is Map) {
      meta = OrdersPaginationMeta.fromJson(
        Map<String, dynamic>.from(decoded['meta'] as Map),
      );
    }

    return OrdersPageResult(orders: orders, meta: meta);
  }

  @override
  Future<Order> getOrderById({
    required String orderId,
    String? token,
  }) async {
    final resolvedToken = await _resolveOrderToken(token);
    final decoded = await _sendRequest(
      method: 'GET',
      endpoint: ApiPath.orderById(orderId),
      token: resolvedToken,
      acceptHeader: '*/*',
      defaultErrorMessage: 'Failed to fetch order details',
    );
    final map = _extractMap(decoded, keys: const ['data', 'order', 'result']);
    if (map != null && map.isNotEmpty) {
      return Order.fromJson(map);
    }
    throw Exception('Order details not found');
  }

  Future<Order> _patchOrderAction({
    required String endpoint,
    required String orderId,
    required OrderStatus fallbackStatus,
    required String fallbackRawStatus,
    required String defaultErrorMessage,
    String? token,
  }) async {
    final resolvedToken = await _resolveOrderToken(token);
    final decoded = await _sendRequest(
      method: 'PATCH',
      endpoint: endpoint,
      token: resolvedToken,
      acceptHeader: '*/*',
      defaultErrorMessage: defaultErrorMessage,
    );
    final map = _extractMap(decoded, keys: const ['data', 'order', 'result']);
    if (map != null &&
        (map.containsKey('id') ||
            map.containsKey('_id') ||
            map.containsKey('status'))) {
      final parsed = Order.fromJson(map);
      if (parsed.id.isEmpty) {
        return parsed.copyWith(id: orderId);
      }
      return parsed;
    }
    return Order(
      id: orderId,
      buyerId: '',
      farmerId: '',
      finalPrice: 0,
      quantity: 0,
      commission: 0,
      status: fallbackStatus,
      rawStatus: fallbackRawStatus,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<Order> placeOrder({
    required String orderId,
    String? token,
  }) async {
    try {
      return await _patchOrderAction(
        endpoint: ApiPath.placeOrder(orderId),
        orderId: orderId,
        fallbackStatus: OrderStatus.pending,
        fallbackRawStatus: 'pending',
        defaultErrorMessage: 'Failed to mark order as placed',
        token: token,
      );
    } catch (_) {
      final resolvedToken = await _resolveOrderToken(token);
      final decoded = await _sendRequest(
        method: 'PATCH',
        endpoint: ApiPath.orderById(orderId),
        body: const {'status': 'pending'},
        token: resolvedToken,
        acceptHeader: '*/*',
        defaultErrorMessage: 'Failed to mark order as placed',
      );
      final map = _extractMap(decoded, keys: const ['data', 'order', 'result']);
      if (map != null &&
          (map.containsKey('id') ||
              map.containsKey('_id') ||
              map.containsKey('status'))) {
        final parsed = Order.fromJson(map);
        return parsed.id.isEmpty ? parsed.copyWith(id: orderId) : parsed;
      }
      return Order(
        id: orderId,
        buyerId: '',
        farmerId: '',
        finalPrice: 0,
        quantity: 0,
        commission: 0,
        status: OrderStatus.pending,
        rawStatus: 'pending',
        updatedAt: DateTime.now(),
      );
    }
  }

  @override
  Future<Order> dispatchOrder({
    required String orderId,
    String? token,
  }) async {
    return await _patchOrderAction(
      endpoint: ApiPath.dispatchOrder(orderId),
      orderId: orderId,
      fallbackStatus: OrderStatus.dispatched,
      fallbackRawStatus: 'dispatched',
      defaultErrorMessage: 'Failed to mark order as dispatched',
      token: token,
    );
  }

  @override
  Future<Order> deliverOrder({
    required String orderId,
    String? token,
  }) async {
    try {
      return await _patchOrderAction(
        endpoint: ApiPath.deliverOrder(orderId),
        orderId: orderId,
        fallbackStatus: OrderStatus.delivered,
        fallbackRawStatus: 'delivered',
        defaultErrorMessage: 'Failed to mark order as delivered',
        token: token,
      );
    } catch (_) {
      final resolvedToken = await _resolveOrderToken(token);
      final decoded = await _sendRequest(
        method: 'POST',
        endpoint: ApiPath.confirmOrderDelivery(orderId),
        token: resolvedToken,
        acceptHeader: '*/*',
        defaultErrorMessage: 'Failed to confirm order delivery',
      );
      final map = _extractMap(decoded, keys: const ['data', 'order', 'result']);
      if (map != null &&
          (map.containsKey('id') ||
              map.containsKey('_id') ||
              map.containsKey('status'))) {
        final parsed = Order.fromJson(map);
        return parsed.id.isEmpty ? parsed.copyWith(id: orderId) : parsed;
      }
      return Order(
        id: orderId,
        buyerId: '',
        farmerId: '',
        finalPrice: 0,
        quantity: 0,
        commission: 0,
        status: OrderStatus.delivered,
        rawStatus: 'delivered',
        updatedAt: DateTime.now(),
      );
    }
  }

  @override
  Future<Order> cancelOrder({
    required String orderId,
    String? token,
  }) async {
    return await _patchOrderAction(
      endpoint: ApiPath.cancelOrder(orderId),
      orderId: orderId,
      fallbackStatus: OrderStatus.cancelled,
      fallbackRawStatus: 'cancelled',
      defaultErrorMessage: 'Failed to cancel order',
      token: token,
    );
  }

  @override
  Future<Order> disputeOrder({
    required String orderId,
    String? reason,
    String? token,
  }) async {
    final resolvedToken = await _resolveOrderToken(token);
    final decoded = await _sendRequest(
      method: 'POST',
      endpoint: ApiPath.disputeOrder(orderId),
      body: reason != null && reason.trim().isNotEmpty
          ? {'reason': reason.trim()}
          : null,
      token: resolvedToken,
      acceptHeader: '*/*',
      defaultErrorMessage: 'Failed to open order dispute',
    );
    final map = _extractMap(decoded, keys: const ['data', 'order', 'result']);
    if (map != null &&
        (map.containsKey('id') ||
            map.containsKey('_id') ||
            map.containsKey('status'))) {
      final parsed = Order.fromJson(map);
      return parsed.id.isEmpty ? parsed.copyWith(id: orderId) : parsed;
    }
    return Order(
      id: orderId,
      buyerId: '',
      farmerId: '',
      finalPrice: 0,
      quantity: 0,
      commission: 0,
      status: OrderStatus.pending,
      rawStatus: 'disputed',
      escrowStatus: 'DISPUTED',
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<Map<String, dynamic>?> getOrderInvoice({
    required String orderId,
    String? token,
  }) async {
    final resolvedToken = await _resolveOrderToken(token);
    final decoded = await _sendRequest(
      method: 'GET',
      endpoint: ApiPath.orderInvoice(orderId),
      token: resolvedToken,
      acceptHeader: 'application/json',
      defaultErrorMessage: 'Failed to fetch invoice',
    );
    return _extractMap(decoded, keys: const ['data', 'invoice', 'result']);
  }

  Map<String, dynamic>? _extractMap(
    dynamic decoded, {
    required List<String> keys,
  }) {
    if (decoded is! Map<String, dynamic>) return null;
    for (final key in keys) {
      final candidate = decoded[key];
      if (candidate is Map<String, dynamic>) return candidate;
      if (candidate is Map) return Map<String, dynamic>.from(candidate);
    }
    return decoded;
  }

  List<Map<String, dynamic>> _extractList(
    dynamic decoded, {
    required List<String> keys,
  }) {
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (decoded is Map<String, dynamic>) {
      for (final key in keys) {
        final val = decoded[key];
        if (val is List) {
          return val
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        if (val is Map) {
          for (final nestedKey in const ['items', 'transactions', 'escrows', 'data', 'rows']) {
            final nested = val[nestedKey];
            if (nested is List) {
              return nested
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList();
            }
          }
        }
      }
    }
    return const [];
  }

  Future<dynamic> _sendRequest({
    required String method,
    required String endpoint,
    Map<String, dynamic>? body,
    String? token,
    String acceptHeader = 'application/json',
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
      'accept': acceptHeader,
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
        final bytes = utf8.encode(jsonEncode(body));
        httpRequest.contentLength = bytes.length;
        httpRequest.add(bytes);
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
        String? refreshToken;
        try {
          refreshToken = await StorageService().getRefreshToken();
        } catch (_) {}
        if (refreshToken != null && refreshToken.isNotEmpty) {
          try {
            final refreshed = await TokenRefreshManager().refresh(
              explicitRefreshToken: refreshToken,
              client: _client,
            );
            if (refreshed != null && refreshed.isNotEmpty) {
              return await _sendRequest(
                method: method,
                endpoint: endpoint,
                body: body,
                token: refreshed,
                acceptHeader: acceptHeader,
                defaultErrorMessage: defaultErrorMessage,
                allowRetry: false,
              );
            }
          } catch (_) {}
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
}
