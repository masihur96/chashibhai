import 'package:flutter/material.dart';
import '../../../../core/models/models.dart';
import '../../../../services/notification_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../data/models/deposit_request_model.dart';
import '../../data/models/withdraw_request_model.dart';
import '../../data/repositories/wallet_repository_impl.dart';
import '../../domain/repositories/wallet_repository.dart';

class OrderProvider extends ChangeNotifier {
  final WalletRepository _walletRepository;

  OrderProvider({WalletRepository? walletRepository})
      : _walletRepository = walletRepository ?? WalletRepositoryImpl();

  List<Order> _orders = [];
  Order? _selectedOrder;
  List<Transaction> _transactions = [];
  WalletBalance? _walletBalance;
  List<EscrowRecord> _escrows = [];
  EscrowRecord? _selectedEscrow;

  bool _isOrdersLoading = false;
  bool _isOrderDetailLoading = false;
  bool _isOrderActionLoading = false;
  bool _isBalanceLoading = false;
  bool _isTransactionsLoading = false;
  bool _isEscrowsLoading = false;
  bool _isEscrowDetailLoading = false;
  bool _isSubmitting = false;

  String? _ordersError;
  String? _orderDetailError;
  String? _orderActionError;
  String? _walletError;
  String? _transactionsError;
  String? _escrowError;

  String _selectedOrderStatus = 'all';
  int _ordersPage = 1;
  int _ordersTotal = 0;
  int _ordersTotalPages = 1;

  String _selectedTxType = 'all';
  int _currentPage = 1;
  bool _hasMoreTransactions = false;

  List<Order> get orders => _orders;
  Order? get selectedOrder => _selectedOrder;
  List<Transaction> get transactions => _transactions;
  WalletBalance? get walletBalance => _walletBalance;
  List<EscrowRecord> get escrows => _escrows;
  EscrowRecord? get selectedEscrow => _selectedEscrow;

  bool get isOrdersLoading => _isOrdersLoading;
  bool get isOrderDetailLoading => _isOrderDetailLoading;
  bool get isOrderActionLoading => _isOrderActionLoading;
  bool get isBalanceLoading => _isBalanceLoading;
  bool get isTransactionsLoading => _isTransactionsLoading;
  bool get isEscrowsLoading => _isEscrowsLoading;
  bool get isEscrowDetailLoading => _isEscrowDetailLoading;
  bool get isSubmitting => _isSubmitting;

  String? get ordersError => _ordersError;
  String? get orderDetailError => _orderDetailError;
  String? get orderActionError => _orderActionError;
  String? get walletError => _walletError;
  String? get transactionsError => _transactionsError;
  String? get escrowError => _escrowError;

  String get selectedOrderStatus => _selectedOrderStatus;
  int get ordersPage => _ordersPage;
  int get ordersTotal => _ordersTotal;
  int get ordersTotalPages => _ordersTotalPages;
  bool get hasMoreOrders => _ordersPage < _ordersTotalPages;

  String get selectedTxType => _selectedTxType;
  int get currentPage => _currentPage;
  bool get hasMoreTransactions => _hasMoreTransactions;

  double get totalEscrowAmount {
    if (_walletBalance != null && _walletBalance!.lockedBalance > 0) {
      return _walletBalance!.lockedBalance;
    }
    return _escrows.fold(0.0, (sum, e) => sum + e.amount);
  }

  void setOrders(List<Order> orders) {
    _orders = orders;
    notifyListeners();
  }

  void setTransactions(List<Transaction> transactions) {
    _transactions = transactions;
    notifyListeners();
  }

  /// Fetches the authenticated user's orders via GET /api/v1/orders/my
  Future<List<Order>> fetchMyOrders({
    String? status,
    int page = 1,
    int limit = 10,
    bool append = false,
    String? token,
  }) async {
    final normalizedStatus =
        (status ?? _selectedOrderStatus).trim().toLowerCase();
    _selectedOrderStatus =
        normalizedStatus.isEmpty ? 'all' : normalizedStatus;
    _ordersPage = page;
    _isOrdersLoading = true;
    _ordersError = null;
    notifyListeners();

    try {
      final result = await _walletRepository.getMyOrders(
        status: _selectedOrderStatus,
        page: page,
        limit: limit,
        token: token,
      );
      _ordersTotal = result.meta.total;
      _ordersTotalPages = result.meta.totalPages;
      _ordersPage = result.meta.page;

      if (append && page > 1) {
        final existingIds = _orders.map((o) => o.id).toSet();
        _orders = [
          ..._orders,
          ...result.orders.where((o) => !existingIds.contains(o.id)),
        ];
      } else {
        _orders = result.orders;
      }

      _isOrdersLoading = false;
      notifyListeners();
      return _orders;
    } catch (e) {
      _isOrdersLoading = false;
      _ordersError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return _orders;
    }
  }

  Order _mergeOrderWithExisting(Order incoming, Order? existing) {
    if (existing == null) return incoming;
    return incoming.copyWith(
      supplyId: incoming.supplyId ?? existing.supplyId,
      demandId: incoming.demandId ?? existing.demandId,
      buyerId: incoming.buyerId.isNotEmpty ? incoming.buyerId : existing.buyerId,
      farmerId:
          incoming.farmerId.isNotEmpty ? incoming.farmerId : existing.farmerId,
      finalPrice:
          incoming.finalPrice > 0 ? incoming.finalPrice : existing.finalPrice,
      quantity: incoming.quantity > 0 ? incoming.quantity : existing.quantity,
      commission:
          incoming.commission > 0 ? incoming.commission : existing.commission,
      totalAmount: incoming.totalAmount ?? existing.totalAmount,
      createdAt: incoming.createdAt ?? existing.createdAt,
      product: incoming.product ?? existing.product,
      buyer: incoming.buyer ?? existing.buyer,
      farmer: incoming.farmer ?? existing.farmer,
    );
  }

  void _upsertOrderInList(Order updated) {
    _selectedOrder = updated;
    final idx = _orders.indexWhere((o) => o.id == updated.id);
    if (idx != -1) {
      _orders = [
        ..._orders.sublist(0, idx),
        updated,
        ..._orders.sublist(idx + 1),
      ];
    }
  }

  Order? _findExistingOrder(String orderId) {
    if (_selectedOrder?.id == orderId) return _selectedOrder;
    for (final o in _orders) {
      if (o.id == orderId) return o;
    }
    return null;
  }

  /// Fetches live order details via GET /api/v1/orders/{id}
  Future<Order?> fetchOrderById({
    required String orderId,
    String? token,
  }) async {
    _isOrderDetailLoading = true;
    _orderDetailError = null;
    notifyListeners();

    try {
      final fetched = await _walletRepository.getOrderById(
        orderId: orderId,
        token: token,
      );
      final merged = _mergeOrderWithExisting(
        fetched,
        _findExistingOrder(orderId),
      );
      _upsertOrderInList(merged);
      _isOrderDetailLoading = false;
      notifyListeners();
      return merged;
    } catch (e) {
      _isOrderDetailLoading = false;
      _orderDetailError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  Future<Order> _performOrderAction({
    required String orderId,
    required Future<Order> Function() action,
  }) async {
    _isOrderActionLoading = true;
    _orderActionError = null;
    notifyListeners();

    try {
      final updated = await action();
      final merged = _mergeOrderWithExisting(
        updated,
        _findExistingOrder(orderId),
      );
      _upsertOrderInList(merged);
      _isOrderActionLoading = false;
      notifyListeners();
      return merged;
    } catch (e) {
      _isOrderActionLoading = false;
      _orderActionError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Marks an order as dispatched via PATCH /api/v1/orders/{id}/dispatch
  Future<Order> dispatchOrder({
    required String orderId,
    String? token,
    AuthProvider? authProvider,
  }) async {
    final updated = await _performOrderAction(
      orderId: orderId,
      action: () => _walletRepository.dispatchOrder(
        orderId: orderId,
        token: token,
      ),
    );
    fetchWalletBalance(token: token, authProvider: authProvider).ignore();
    if (updated.buyerId.isNotEmpty) {
      final itemLabel = updated.product?.productName ?? 'your order';
      NotificationService()
          .sendPushNotification(
            title: 'Order Dispatched 🚚',
            body: 'Your order for $itemLabel is on the way!',
            userId: updated.buyerId,
            data: {'type': 'order', 'orderId': updated.id},
            authToken: token,
          )
          .ignore();
    }
    return updated;
  }

  List<String> _resolveOrderCounterparties(
    Order order, {
    String? actorUserId,
    String? recipientUserId,
    bool defaultToFarmer = true,
  }) {
    final explicit = recipientUserId?.trim() ?? '';
    if (explicit.isNotEmpty) return [explicit];

    final actor = actorUserId?.trim() ?? '';
    if (actor.isNotEmpty) {
      if (actor == order.farmerId) {
        return order.buyerId.isNotEmpty ? [order.buyerId] : const [];
      }
      if (actor == order.buyerId) {
        return order.farmerId.isNotEmpty ? [order.farmerId] : const [];
      }
      return <String>{
        if (order.buyerId.isNotEmpty) order.buyerId,
        if (order.farmerId.isNotEmpty) order.farmerId,
      }.toList();
    }

    if (defaultToFarmer) {
      if (order.farmerId.isNotEmpty) return [order.farmerId];
      return order.buyerId.isNotEmpty ? [order.buyerId] : const [];
    }
    if (order.buyerId.isNotEmpty) return [order.buyerId];
    return order.farmerId.isNotEmpty ? [order.farmerId] : const [];
  }

  /// Marks an order as delivered via PATCH /api/v1/orders/{id}/deliver
  Future<Order> deliverOrder({
    required String orderId,
    String? actorUserId,
    String? recipientUserId,
    String? token,
    AuthProvider? authProvider,
  }) async {
    final updated = await _performOrderAction(
      orderId: orderId,
      action: () => _walletRepository.deliverOrder(
        orderId: orderId,
        token: token,
      ),
    );
    fetchWalletBalance(token: token, authProvider: authProvider).ignore();
    final targets = _resolveOrderCounterparties(
      updated,
      actorUserId: actorUserId,
      recipientUserId: recipientUserId,
      defaultToFarmer: true,
    );
    final itemLabel = updated.product?.productName ?? 'the order';
    for (final targetUserId in targets) {
      NotificationService()
          .sendPushNotification(
            title: 'Order Delivered ✅',
            body: 'Order for $itemLabel has been delivered.',
            userId: targetUserId,
            data: {'type': 'order', 'orderId': updated.id},
            authToken: token,
          )
          .ignore();
    }
    return updated;
  }

  /// Cancels an order via PATCH /api/v1/orders/{id}/cancel
  Future<Order> cancelOrder({
    required String orderId,
    String? actorUserId,
    String? recipientUserId,
    String? token,
    AuthProvider? authProvider,
  }) async {
    final updated = await _performOrderAction(
      orderId: orderId,
      action: () => _walletRepository.cancelOrder(
        orderId: orderId,
        token: token,
      ),
    );
    fetchWalletBalance(token: token, authProvider: authProvider).ignore();
    final targets = _resolveOrderCounterparties(
      updated,
      actorUserId: actorUserId,
      recipientUserId: recipientUserId,
      defaultToFarmer: true,
    );
    final itemLabel = updated.product?.productName ?? 'the order';
    for (final targetUserId in targets) {
      NotificationService()
          .sendPushNotification(
            title: 'Order Cancelled ❌',
            body: 'Order for $itemLabel was cancelled.',
            userId: targetUserId,
            data: {'type': 'order', 'orderId': updated.id},
            authToken: token,
          )
          .ignore();
    }
    return updated;
  }

  /// Rejects an order via PATCH /api/v1/orders/{id}/reject
  Future<Order> rejectOrder({
    required String orderId,
    String? actorUserId,
    String? recipientUserId,
    String? token,
    AuthProvider? authProvider,
  }) async {
    final updated = await _performOrderAction(
      orderId: orderId,
      action: () => _walletRepository.rejectOrder(
        orderId: orderId,
        token: token,
      ),
    );
    fetchWalletBalance(token: token, authProvider: authProvider).ignore();
    final targets = _resolveOrderCounterparties(
      updated,
      actorUserId: actorUserId,
      recipientUserId: recipientUserId,
      defaultToFarmer: false,
    );
    final itemLabel = updated.product?.productName ?? 'the order';
    for (final targetUserId in targets) {
      NotificationService()
          .sendPushNotification(
            title: 'Order Rejected ❌',
            body: 'Order for $itemLabel was rejected.',
            userId: targetUserId,
            data: {'type': 'order', 'orderId': updated.id},
            authToken: token,
          )
          .ignore();
    }
    return updated;
  }

  /// Opens a delivery/order dispute via POST /api/v1/orders/{id}/dispute
  Future<Order> disputeOrder({
    required String orderId,
    String? reason,
    String? actorUserId,
    String? token,
  }) async {
    final updated = await _performOrderAction(
      orderId: orderId,
      action: () => _walletRepository.disputeOrder(
        orderId: orderId,
        reason: reason,
        token: token,
      ),
    );
    final targets = _resolveOrderCounterparties(
      updated,
      actorUserId: actorUserId,
      defaultToFarmer: true,
    );
    for (final targetUserId in targets) {
      NotificationService()
          .sendPushNotification(
            title: 'Order Dispute Opened ⚠️',
            body:
                'A dispute has been opened for order #${orderId.length > 8 ? orderId.substring(0, 8) : orderId}. Escrow is held pending review.',
            userId: targetUserId,
            data: {'type': 'order', 'orderId': updated.id},
            authToken: token,
          )
          .ignore();
    }
    return updated;
  }

  /// Fetches structured invoice data from GET /api/v1/orders/{id}/invoice
  Future<Map<String, dynamic>?> fetchOrderInvoice({
    required String orderId,
    String? token,
  }) async {
    try {
      return await _walletRepository.getOrderInvoice(
        orderId: orderId,
        token: token,
      );
    } catch (_) {
      return null;
    }
  }

  /// Optimistically reserves [amount] from available balance into reserved balance
  /// when a bid is placed, before the authoritative backend refresh completes.
  void reserveBidAmount({
    required double amount,
    AuthProvider? authProvider,
  }) {
    if (amount <= 0) return;
    final currentAvailable =
        _walletBalance?.availableBalance ?? authProvider?.walletBalance ?? 0.0;
    final currentReserved = _walletBalance?.reservedBalance ?? 0.0;
    final currentLocked = _walletBalance?.lockedBalance ?? 0.0;
    final newAvailable =
        (currentAvailable - amount).clamp(0.0, double.infinity);
    final newReserved = currentReserved + amount;
    _walletBalance = WalletBalance(
      availableBalance: newAvailable,
      reservedBalance: newReserved,
      lockedBalance: currentLocked,
      totalBalance: _walletBalance?.totalBalance ??
          (newAvailable + newReserved + currentLocked),
      pendingDeposits: _walletBalance?.pendingDeposits ?? 0.0,
      pendingWithdrawals: _walletBalance?.pendingWithdrawals ?? 0.0,
      totalDeposited: _walletBalance?.totalDeposited ?? 0.0,
      totalWithdrawn: _walletBalance?.totalWithdrawn ?? 0.0,
      withdrawableBalance: _walletBalance?.withdrawableBalance,
      pendingEarnings: _walletBalance?.pendingEarnings,
      status: _walletBalance?.status ?? 'active',
      currency: _walletBalance?.currency ?? 'BDT',
    );
    authProvider?.updateWalletBalance(newAvailable);
    notifyListeners();
  }

  /// Fetches wallet balance via GET /api/v1/wallet/balance
  Future<WalletBalance?> fetchWalletBalance({
    String? token,
    AuthProvider? authProvider,
  }) async {
    _isBalanceLoading = true;
    _walletError = null;
    notifyListeners();

    try {
      final balance = await _walletRepository.getBalance(token: token);
      _walletBalance = balance;
      authProvider?.updateWalletBalance(balance.availableBalance);
      _isBalanceLoading = false;
      notifyListeners();
      return balance;
    } catch (e) {
      _isBalanceLoading = false;
      _walletError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  /// Deposits funds via POST /api/v1/wallet/deposit
  Future<Transaction> depositFunds({
    required DepositRequestModel request,
    String? token,
    AuthProvider? authProvider,
  }) async {
    _isSubmitting = true;
    _walletError = null;
    notifyListeners();

    try {
      final tx = await _walletRepository.deposit(request: request, token: token);
      _transactions = [tx, ..._transactions];

      // Optimistically update local balance then sync with server balance
      final prevAvailable =
          _walletBalance?.availableBalance ?? authProvider?.walletBalance ?? 0.0;
      final newAvailable = tx.balanceAfter ?? (prevAvailable + request.amount);
      _walletBalance = WalletBalance(
        availableBalance: newAvailable,
        lockedBalance: _walletBalance?.lockedBalance ?? 0.0,
        currency: _walletBalance?.currency ?? 'BDT',
      );
      authProvider?.updateWalletBalance(newAvailable);

      _isSubmitting = false;
      notifyListeners();
      // Refresh authoritative balance from server in background
      await fetchWalletBalance(token: token, authProvider: authProvider);
      return tx;
    } catch (e) {
      _isSubmitting = false;
      _walletError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Requests withdrawal via POST /api/v1/wallet/withdraw
  Future<Transaction> withdrawFunds({
    required WithdrawRequestModel request,
    String? token,
    AuthProvider? authProvider,
  }) async {
    _isSubmitting = true;
    _walletError = null;
    notifyListeners();

    try {
      final tx = await _walletRepository.withdraw(request: request, token: token);
      _transactions = [tx, ..._transactions];

      final prevAvailable =
          _walletBalance?.availableBalance ?? authProvider?.walletBalance ?? 0.0;
      final newAvailable =
          tx.balanceAfter ?? (prevAvailable - request.amount).clamp(0.0, double.infinity);
      _walletBalance = WalletBalance(
        availableBalance: newAvailable,
        lockedBalance: _walletBalance?.lockedBalance ?? 0.0,
        currency: _walletBalance?.currency ?? 'BDT',
      );
      authProvider?.updateWalletBalance(newAvailable);

      _isSubmitting = false;
      notifyListeners();
      await fetchWalletBalance(token: token, authProvider: authProvider);
      return tx;
    } catch (e) {
      _isSubmitting = false;
      _walletError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Fetches wallet transactions via GET /api/v1/wallet/transactions
  Future<List<Transaction>> fetchTransactions({
    String? type,
    int page = 1,
    int limit = 10,
    bool append = false,
    String? token,
  }) async {
    final normalizedType = (type ?? _selectedTxType).toLowerCase();
    _selectedTxType = normalizedType;
    _currentPage = page;
    _isTransactionsLoading = true;
    _transactionsError = null;
    notifyListeners();

    try {
      final fetched = await _walletRepository.getTransactions(
        type: normalizedType == 'all' ? null : normalizedType,
        page: page,
        limit: limit,
        token: token,
      );
      _hasMoreTransactions = fetched.length >= limit;
      if (append && page > 1) {
        final existingIds = _transactions.map((t) => t.id).toSet();
        _transactions = [
          ..._transactions,
          ...fetched.where((t) => !existingIds.contains(t.id)),
        ];
      } else {
        _transactions = fetched;
      }
      _isTransactionsLoading = false;
      notifyListeners();
      return _transactions;
    } catch (e) {
      _isTransactionsLoading = false;
      _transactionsError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return _transactions;
    }
  }

  /// Fetches active escrows via GET /api/v1/wallet/escrow
  Future<List<EscrowRecord>> fetchEscrows({String? token}) async {
    _isEscrowsLoading = true;
    _escrowError = null;
    notifyListeners();

    try {
      final fetched = await _walletRepository.getEscrows(token: token);
      _escrows = fetched;
      _isEscrowsLoading = false;
      notifyListeners();
      return _escrows;
    } catch (e) {
      _isEscrowsLoading = false;
      _escrowError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return _escrows;
    }
  }

  /// Fetches escrow lock details & transactions via GET /api/v1/wallet/escrow/{id}
  Future<EscrowRecord?> fetchEscrowById({
    required String escrowId,
    String? token,
  }) async {
    _isEscrowDetailLoading = true;
    _escrowError = null;
    notifyListeners();

    try {
      final detail = await _walletRepository.getEscrowById(
        escrowId: escrowId,
        token: token,
      );
      _selectedEscrow = detail;
      final idx = _escrows.indexWhere((e) => e.id == detail.id);
      if (idx != -1) {
        _escrows[idx] = detail;
      }
      _isEscrowDetailLoading = false;
      notifyListeners();
      return detail;
    } catch (e) {
      _isEscrowDetailLoading = false;
      _escrowError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }
}
