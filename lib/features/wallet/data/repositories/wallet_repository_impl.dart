import '../../../../core/models/models.dart';
import '../../domain/repositories/wallet_repository.dart';
import '../datasources/wallet_remote_data_source.dart';
import '../models/deposit_request_model.dart';
import '../models/withdraw_request_model.dart';

class WalletRepositoryImpl implements WalletRepository {
  final WalletRemoteDataSource remoteDataSource;

  WalletRepositoryImpl({WalletRemoteDataSource? remoteDataSource})
      : remoteDataSource = remoteDataSource ?? WalletRemoteDataSourceImpl();

  @override
  Future<WalletBalance> getBalance({String? token}) async {
    return await remoteDataSource.getBalance(token: token);
  }

  @override
  Future<Transaction> deposit({
    required DepositRequestModel request,
    String? token,
  }) async {
    return await remoteDataSource.deposit(request: request, token: token);
  }

  @override
  Future<Transaction> withdraw({
    required WithdrawRequestModel request,
    String? token,
  }) async {
    return await remoteDataSource.withdraw(request: request, token: token);
  }

  @override
  Future<List<Transaction>> getTransactions({
    String? type,
    int page = 1,
    int limit = 10,
    String? token,
  }) async {
    return await remoteDataSource.getTransactions(
      type: type,
      page: page,
      limit: limit,
      token: token,
    );
  }

  @override
  Future<List<EscrowRecord>> getEscrows({String? token}) async {
    return await remoteDataSource.getEscrows(token: token);
  }

  @override
  Future<EscrowRecord> getEscrowById({
    required String escrowId,
    String? token,
  }) async {
    return await remoteDataSource.getEscrowById(
      escrowId: escrowId,
      token: token,
    );
  }

  @override
  Future<OrdersPageResult> getMyOrders({
    String status = 'all',
    int page = 1,
    int limit = 10,
    String? token,
  }) async {
    return await remoteDataSource.getMyOrders(
      status: status,
      page: page,
      limit: limit,
      token: token,
    );
  }

  @override
  Future<Order> getOrderById({
    required String orderId,
    String? token,
  }) async {
    return await remoteDataSource.getOrderById(
      orderId: orderId,
      token: token,
    );
  }

  @override
  Future<Order> dispatchOrder({
    required String orderId,
    String? token,
  }) async {
    return await remoteDataSource.dispatchOrder(
      orderId: orderId,
      token: token,
    );
  }

  @override
  Future<Order> deliverOrder({
    required String orderId,
    String? token,
  }) async {
    return await remoteDataSource.deliverOrder(
      orderId: orderId,
      token: token,
    );
  }

  @override
  Future<Order> cancelOrder({
    required String orderId,
    String? token,
  }) async {
    return await remoteDataSource.cancelOrder(
      orderId: orderId,
      token: token,
    );
  }

  @override
  Future<Order> rejectOrder({
    required String orderId,
    String? token,
  }) async {
    return await remoteDataSource.rejectOrder(
      orderId: orderId,
      token: token,
    );
  }

  @override
  Future<Order> disputeOrder({
    required String orderId,
    String? reason,
    String? token,
  }) async {
    return await remoteDataSource.disputeOrder(
      orderId: orderId,
      reason: reason,
      token: token,
    );
  }

  @override
  Future<Map<String, dynamic>?> getOrderInvoice({
    required String orderId,
    String? token,
  }) async {
    return await remoteDataSource.getOrderInvoice(
      orderId: orderId,
      token: token,
    );
  }
}
