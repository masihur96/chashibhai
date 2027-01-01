import '../../../../core/models/models.dart';
import '../../data/models/deposit_request_model.dart';
import '../../data/models/withdraw_request_model.dart';

abstract class WalletRepository {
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

  Future<Order> rejectOrder({
    required String orderId,
    String? token,
  }) async =>
      throw UnimplementedError();

  Future<Order> disputeOrder({
    required String orderId,
    String? reason,
    String? token,
  }) async =>
      throw UnimplementedError();

  Future<Map<String, dynamic>?> getOrderInvoice({
    required String orderId,
    String? token,
  }) async =>
      null;
}
