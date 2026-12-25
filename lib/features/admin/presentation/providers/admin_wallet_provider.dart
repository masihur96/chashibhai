import 'package:flutter/material.dart';

import '../../../../services/notification_service.dart';
import '../../data/datasources/admin_remote_data_source.dart';
import '../../data/models/admin_wallet_model.dart';

class AdminWalletProvider extends ChangeNotifier {
  final AdminRemoteDataSource _dataSource;

  AdminWalletProvider({AdminRemoteDataSource? dataSource})
    : _dataSource = dataSource ?? AdminRemoteDataSourceImpl();

  // ── User Wallets State ────────────────────────────────────────────────────
  List<AdminUserWalletModel> _wallets = [];
  AdminWalletsSummaryModel _walletsSummary = const AdminWalletsSummaryModel();
  int _walletsTotal = 0;
  int _walletsPage = 1;
  int _walletsLimit = 20;
  int _walletsTotalPages = 1;
  String _walletStatus = 'active'; // 'active' | 'frozen' | 'all'
  bool _isLoadingWallets = false;
  String? _walletsError;

  // ── Wallet Requests State ─────────────────────────────────────────────────
  List<AdminWalletRequestModel> _requests = [];
  int _requestsTotal = 0;
  int _requestsPage = 1;
  int _requestsLimit = 20;
  int _requestsTotalPages = 1;
  int _pendingRequestsCount = 0;
  String _requestType = 'all'; // 'all' | 'deposit' | 'withdrawal'
  String _requestStatus = 'all'; // 'all' | 'pending' | 'approved' | 'rejected'
  String _requestUserId = '';
  String _requestSearch = '';
  bool _isLoadingRequests = false;
  String? _requestsError;

  // ── Selected Request Details & Verification State ─────────────────────────
  AdminWalletRequestModel? _selectedRequest;
  bool _isLoadingDetails = false;
  String? _detailsError;
  bool _isVerifying = false;
  String? _verifyError;

  DateTime? _lastUpdated;

  // ── Getters ───────────────────────────────────────────────────────────────
  List<AdminUserWalletModel> get wallets => _wallets;
  AdminWalletsSummaryModel get walletsSummary => _walletsSummary;
  int get walletsTotal => _walletsTotal;
  int get walletsPage => _walletsPage;
  int get walletsLimit => _walletsLimit;
  int get walletsTotalPages => _walletsTotalPages;
  String get walletStatus => _walletStatus;
  bool get isLoadingWallets => _isLoadingWallets;
  String? get walletsError => _walletsError;

  List<AdminWalletRequestModel> get requests => _requests;
  int get requestsTotal => _requestsTotal;
  int get requestsPage => _requestsPage;
  int get requestsLimit => _requestsLimit;
  int get requestsTotalPages => _requestsTotalPages;
  int get pendingRequestsCount => _pendingRequestsCount;
  String get requestType => _requestType;
  String get requestStatus => _requestStatus;
  String get requestUserId => _requestUserId;
  String get requestSearch => _requestSearch;
  bool get isLoadingRequests => _isLoadingRequests;
  String? get requestsError => _requestsError;

  bool get hasActiveRequestFilters =>
      _requestType != 'all' ||
      _requestStatus != 'all' ||
      _requestUserId.trim().isNotEmpty ||
      _requestSearch.trim().isNotEmpty;

  AdminWalletRequestModel? get selectedRequest => _selectedRequest;
  bool get isLoadingDetails => _isLoadingDetails;
  String? get detailsError => _detailsError;
  bool get isVerifying => _isVerifying;
  String? get verifyError => _verifyError;
  DateTime? get lastUpdated => _lastUpdated;

  // ── Combined Refresh ──────────────────────────────────────────────────────

  Future<void> refreshAll({String? token}) async {
    await Future.wait([
      fetchWallets(token: token, isRefresh: true),
      fetchWalletRequests(token: token, isRefresh: true),
    ]);
  }

  // ── User Wallets Actions ──────────────────────────────────────────────────

  Future<void> fetchWallets({String? token, bool isRefresh = false}) async {
    _isLoadingWallets = true;
    _walletsError = null;
    notifyListeners();

    try {
      final res = await _dataSource.getWallets(
        status: _walletStatus,
        page: _walletsPage,
        limit: _walletsLimit,
        token: token,
      );
      _wallets = res.wallets;
      _walletsSummary = res.summary;
      _walletsTotal = res.total;
      _walletsPage = res.page;
      _walletsLimit = res.limit;
      _walletsTotalPages = res.totalPages;
      _lastUpdated = DateTime.now();
      _walletsError = null;
    } catch (e) {
      _walletsError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoadingWallets = false;
      notifyListeners();
    }
  }

  void setWalletStatus(String status, {String? token}) {
    final normalized = status.toLowerCase();
    if (_walletStatus != normalized) {
      _walletStatus = normalized;
      _walletsPage = 1;
      fetchWallets(token: token);
    }
  }

  void setWalletsPage(int page, {String? token}) {
    if (page >= 1 && page <= _walletsTotalPages && page != _walletsPage) {
      _walletsPage = page;
      fetchWallets(token: token);
    }
  }

  // ── Wallet Requests Actions ───────────────────────────────────────────────

  Future<void> fetchWalletRequests({
    String? token,
    bool isRefresh = false,
  }) async {
    _isLoadingRequests = true;
    _requestsError = null;
    notifyListeners();

    try {
      final res = await _dataSource.getWalletRequests(
        type: _requestType,
        status: _requestStatus,
        userId: _requestUserId,
        search: _requestSearch,
        page: _requestsPage,
        limit: _requestsLimit,
        token: token,
      );
      _requests = res.requests;
      _requestsTotal = res.total;
      _requestsPage = res.page;
      _requestsLimit = res.limit;
      _requestsTotalPages = res.totalPages;
      if (!hasActiveRequestFilters || _requestStatus == 'pending') {
        _pendingRequestsCount = res.pendingCount;
      }
      _lastUpdated = DateTime.now();
      _requestsError = null;
    } catch (e) {
      _requestsError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoadingRequests = false;
      notifyListeners();
    }
  }

  void setRequestType(String type, {String? token}) {
    final normalized = type.toLowerCase();
    if (_requestType != normalized) {
      _requestType = normalized;
      _requestsPage = 1;
      fetchWalletRequests(token: token);
    }
  }

  void setRequestStatus(String status, {String? token}) {
    final normalized = status.toLowerCase();
    if (_requestStatus != normalized) {
      _requestStatus = normalized;
      _requestsPage = 1;
      fetchWalletRequests(token: token);
    }
  }

  void setRequestUserId(String? userId, {String? token}) {
    final trimmed = userId?.trim() ?? '';
    if (_requestUserId != trimmed) {
      _requestUserId = trimmed;
      _requestsPage = 1;
      fetchWalletRequests(token: token);
    }
  }

  void setRequestSearch(String search, {String? token}) {
    final trimmed = search.trim();
    if (_requestSearch != trimmed) {
      _requestSearch = trimmed;
      _requestsPage = 1;
      fetchWalletRequests(token: token);
    }
  }

  void resetRequestFilters({String? token}) {
    _requestType = 'all';
    _requestStatus = 'all';
    _requestUserId = '';
    _requestSearch = '';
    _requestsPage = 1;
    fetchWalletRequests(token: token);
  }

  void setRequestsPage(int page, {String? token}) {
    if (page >= 1 && page <= _requestsTotalPages && page != _requestsPage) {
      _requestsPage = page;
      fetchWalletRequests(token: token);
    }
  }

  // ── Request Details & Verification ────────────────────────────────────────

  Future<void> fetchRequestDetails(
    String requestId, {
    AdminWalletRequestModel? initialRequest,
    String? token,
  }) async {
    _selectedRequest = initialRequest;
    _isLoadingDetails = true;
    _detailsError = null;
    notifyListeners();

    try {
      final detailed = await _dataSource.getWalletRequestById(
        requestId: requestId,
        token: token,
      );
      _selectedRequest = detailed;
      final idx = _requests.indexWhere((r) => r.id == detailed.id);
      if (idx != -1) {
        _requests[idx] = detailed;
      }
      _detailsError = null;
    } catch (e) {
      _detailsError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoadingDetails = false;
      notifyListeners();
    }
  }

  Future<bool> verifyRequest({
    required String requestId,
    required String status,
    String? transactionId,
    String? adminNote,
    String? token,
  }) async {
    _isVerifying = true;
    _verifyError = null;
    notifyListeners();

    try {
      final updated = await _dataSource.verifyWalletRequest(
        requestId: requestId,
        status: status,
        transactionId: transactionId,
        adminNote: adminNote,
        token: token,
      );

      final idx = _requests.indexWhere((r) => r.id == requestId);
      if (idx != -1) {
        final wasPending = _requests[idx].isPending;
        _requests[idx] =
            updated ??
            _requests[idx].copyWith(
              status: status.toLowerCase(),
              transactionId:
                  transactionId != null && transactionId.trim().isNotEmpty
                  ? transactionId.trim()
                  : null,
              adminNote: adminNote != null && adminNote.trim().isNotEmpty
                  ? adminNote.trim()
                  : null,
              verifiedAt: DateTime.now(),
              updatedAt: DateTime.now(),
            );
        if (wasPending && _pendingRequestsCount > 0) {
          _pendingRequestsCount--;
        }
      }

      if (_selectedRequest?.id == requestId) {
        _selectedRequest =
            updated ??
            _selectedRequest!.copyWith(
              status: status.toLowerCase(),
              transactionId:
                  transactionId != null && transactionId.trim().isNotEmpty
                  ? transactionId.trim()
                  : null,
              adminNote: adminNote != null && adminNote.trim().isNotEmpty
                  ? adminNote.trim()
                  : null,
              verifiedAt: DateTime.now(),
              updatedAt: DateTime.now(),
            );
      }

      _verifyError = null;
      _isVerifying = false;
      notifyListeners();

      final resolvedReq = idx != -1
          ? _requests[idx]
          : (_selectedRequest?.id == requestId ? _selectedRequest : updated);
      if (resolvedReq != null && resolvedReq.userId.isNotEmpty) {
        final isApproved = status.trim().toLowerCase() == 'approved';
        final reqLabel = resolvedReq.isDeposit ? 'Deposit' : 'Withdrawal';
        final amtLabel = resolvedReq.amount.toStringAsFixed(
          resolvedReq.amount % 1 == 0 ? 0 : 2,
        );
        final note = adminNote?.trim() ?? '';
        final noteSuffix = (!isApproved && note.isNotEmpty) ? ' Reason: $note' : '';
        NotificationService()
            .sendPushNotification(
              title: isApproved
                  ? '$reqLabel Approved ✅'
                  : '$reqLabel Rejected ❌',
              body: isApproved
                  ? 'Your $reqLabel request of ৳$amtLabel has been approved and reflected in your wallet.'
                  : 'Your $reqLabel request of ৳$amtLabel was rejected.$noteSuffix',
              userId: resolvedReq.userId,
              data: {
                'type': 'wallet_recharge',
                'path': '/wallet',
                'requestId': requestId,
                'status': status.toLowerCase(),
              },
              authToken: token,
            )
            .ignore();
      }

      // Refresh wallets & requests in background so balances & filters stay in sync
      fetchWallets(token: token, isRefresh: true);
      return true;
    } catch (e) {
      _verifyError = e.toString().replaceFirst('Exception: ', '');
      _isVerifying = false;
      notifyListeners();
      return false;
    }
  }
}
