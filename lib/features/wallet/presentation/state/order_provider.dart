import 'package:flutter/material.dart';
import '../../../../core/models/models.dart';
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
  List<Transaction> _transactions = [];
  WalletBalance? _walletBalance;
  List<EscrowRecord> _escrows = [];
  EscrowRecord? _selectedEscrow;

  bool _isOrdersLoading = false;
  bool _isBalanceLoading = false;
  bool _isTransactionsLoading = false;
  bool _isEscrowsLoading = false;
  bool _isEscrowDetailLoading = false;
  bool _isSubmitting = false;

  String? _ordersError;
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
  List<Transaction> get transactions => _transactions;
  WalletBalance? get walletBalance => _walletBalance;
  List<EscrowRecord> get escrows => _escrows;
  EscrowRecord? get selectedEscrow => _selectedEscrow;

  bool get isOrdersLoading => _isOrdersLoading;
  bool get isBalanceLoading => _isBalanceLoading;
  bool get isTransactionsLoading => _isTransactionsLoading;
  bool get isEscrowsLoading => _isEscrowsLoading;
  bool get isEscrowDetailLoading => _isEscrowDetailLoading;
  bool get isSubmitting => _isSubmitting;

  String? get ordersError => _ordersError;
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
