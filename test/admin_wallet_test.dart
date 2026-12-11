import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chashibhai/features/account/presentation/state/app_state_provider.dart';
import 'package:chashibhai/features/admin/data/datasources/admin_remote_data_source.dart';
import 'package:chashibhai/features/admin/data/models/admin_dashboard_model.dart';
import 'package:chashibhai/features/admin/data/models/admin_user_model.dart';
import 'package:chashibhai/features/admin/data/models/admin_wallet_model.dart';
import 'package:chashibhai/features/admin/presentation/providers/admin_dashboard_provider.dart';
import 'package:chashibhai/features/admin/presentation/providers/admin_wallet_provider.dart';
import 'package:chashibhai/features/admin/presentation/views/admin_dashboard_screen.dart';
import 'package:chashibhai/features/admin/presentation/views/admin_wallet_screen.dart';
import 'package:chashibhai/features/auth/presentation/state/auth_provider.dart';
import 'package:chashibhai/features/wallet/presentation/state/order_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _MockHttpHeaders implements HttpHeaders {
  final Map<String, String> storage;
  _MockHttpHeaders(this.storage);

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    storage[name.toLowerCase()] = value.toString();
  }

  @override
  int contentLength = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final String responseBody;

  _MockHttpClientResponse(this.statusCode, this.responseBody);

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream.value(utf8.encode(responseBody)).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _CapturedHttpRequest implements HttpClientRequest {
  final String methodName;
  final Uri requestUri;
  final Map<String, String> requestHeaders = {};
  final List<int> bodyBytes = [];
  final Future<HttpClientResponse> Function(_CapturedHttpRequest req) handler;

  _CapturedHttpRequest(this.methodName, this.requestUri, this.handler);

  @override
  HttpHeaders get headers => _MockHttpHeaders(requestHeaders);

  @override
  set contentLength(int value) {}

  @override
  void add(List<int> data) {
    bodyBytes.addAll(data);
  }

  @override
  Future<HttpClientResponse> close() => handler(this);

  String get bodyString => utf8.decode(bodyBytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClient implements HttpClient {
  final List<_CapturedHttpRequest> requests = [];
  final Future<HttpClientResponse> Function(_CapturedHttpRequest req) handler;

  _MockHttpClient(this.handler);

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    final req = _CapturedHttpRequest(method, url, handler);
    requests.add(req);
    return req;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeAdminRemoteDataSource implements AdminRemoteDataSource {
  String lastWalletStatus = '';
  String lastRequestType = '';
  String lastRequestStatus = '';
  String? lastRequestUserId;
  String? lastRequestSearch;
  String? lastVerifiedId;
  String? lastVerifiedStatus;
  String? lastVerifiedTxId;
  String? lastVerifiedNote;
  String? lastFetchedDetailsId;

  final List<AdminUserWalletModel> wallets = [
    AdminUserWalletModel(
      id: 'w-1',
      userId: 'user-101',
      userName: 'Karim Uddin',
      userPhone: '01711112222',
      userRole: 'farmer',
      isUserVerified: true,
      availableBalance: 25000,
      lockedBalance: 5000,
      totalBalance: 30000,
      status: 'active',
    ),
    AdminUserWalletModel(
      id: 'w-2',
      userId: 'user-102',
      userName: 'Rahim Traders',
      userPhone: '01811113333',
      userRole: 'buyer',
      isUserVerified: false,
      availableBalance: 12000,
      lockedBalance: 0,
      totalBalance: 12000,
      status: 'frozen',
    ),
  ];

  final List<AdminWalletRequestModel> requests = [
    AdminWalletRequestModel(
      id: 'req-1',
      userId: 'user-101',
      walletId: 'w-1',
      userName: 'Karim Uddin',
      userPhone: '01711112222',
      userRole: 'farmer',
      type: 'withdrawal',
      status: 'pending',
      amount: 8500,
      paymentMethod: 'bKash',
      accountNumber: '01711112222',
      transactionId: null,
      userNote: 'Harvest payout',
      createdAt: DateTime(2026, 12, 10, 10, 30),
    ),
    AdminWalletRequestModel(
      id: 'req-2',
      userId: 'user-102',
      walletId: 'w-2',
      userName: 'Rahim Traders',
      userPhone: '01811113333',
      userRole: 'buyer',
      type: 'deposit',
      status: 'approved',
      amount: 15000,
      paymentMethod: 'Nagad',
      accountNumber: '01811113333',
      transactionId: 'NAGAD-889900',
      adminNote: 'Verified deposit',
      createdAt: DateTime(2026, 12, 9, 14, 15),
    ),
  ];

  @override
  Future<AdminDashboardModel> getDashboardData({String? token}) async {
    return const AdminDashboardModel(
      totalUsers: 40,
      totalFarmers: 22,
      totalBuyers: 18,
      activeProducts: 15,
      activeOrders: 6,
      totalRevenue: 45200,
      pendingKyc: 3,
      activeEscrow: 18500,
    );
  }

  @override
  Future<AdminWalletsResponseModel> getWallets({
    String status = 'active',
    int page = 1,
    int limit = 20,
    String? token,
  }) async {
    lastWalletStatus = status;
    final filtered = status == 'all'
        ? wallets
        : wallets.where((w) => w.status == status).toList();
    return AdminWalletsResponseModel(
      wallets: filtered,
      summary: AdminWalletsSummaryModel(
        totalWallets: filtered.length,
        totalAvailableBalance: filtered.fold(0, (s, w) => s + w.availableBalance),
        totalLockedBalance: filtered.fold(0, (s, w) => s + w.lockedBalance),
        totalBalance: filtered.fold(0, (s, w) => s + w.totalBalance),
        activeCount: wallets.where((w) => !w.isFrozen).length,
        frozenCount: wallets.where((w) => w.isFrozen).length,
      ),
      total: filtered.length,
      page: page,
      limit: limit,
      totalPages: 1,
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
    lastRequestType = type;
    lastRequestStatus = status;
    lastRequestUserId = userId;
    lastRequestSearch = search;

    var filtered = requests.toList();
    if (type != 'all') {
      filtered = filtered.where((r) => r.type == type).toList();
    }
    if (status != 'all') {
      filtered = filtered.where((r) => r.status == status).toList();
    }
    if (userId != null && userId.isNotEmpty) {
      filtered = filtered.where((r) => r.userId == userId).toList();
    }
    if (search != null && search.isNotEmpty) {
      final q = search.toLowerCase();
      filtered = filtered
          .where(
            (r) =>
                (r.transactionId?.toLowerCase().contains(q) ?? false) ||
                (r.accountNumber?.toLowerCase().contains(q) ?? false),
          )
          .toList();
    }

    return AdminWalletRequestsResponseModel(
      requests: filtered,
      total: filtered.length,
      page: page,
      limit: limit,
      totalPages: 1,
      pendingCount: requests.where((r) => r.isPending).length,
    );
  }

  @override
  Future<AdminWalletRequestModel> getWalletRequestById({
    required String requestId,
    String? token,
  }) async {
    lastFetchedDetailsId = requestId;
    final found = requests.firstWhere((r) => r.id == requestId);
    return found.copyWith(balanceBefore: 30000, balanceAfter: 21500);
  }

  @override
  Future<AdminWalletRequestModel?> verifyWalletRequest({
    required String requestId,
    required String status,
    String? transactionId,
    String? adminNote,
    String? token,
  }) async {
    lastVerifiedId = requestId;
    lastVerifiedStatus = status;
    lastVerifiedTxId = transactionId;
    lastVerifiedNote = adminNote;
    final idx = requests.indexWhere((r) => r.id == requestId);
    if (idx != -1) {
      requests[idx] = requests[idx].copyWith(
        status: status,
        transactionId: transactionId,
        adminNote: adminNote,
        verifiedAt: DateTime.now(),
      );
      return requests[idx];
    }
    return null;
  }

  @override
  Future<bool> banUser({
    required String userId,
    required bool isBanned,
    String? reason,
    String? token,
  }) async => true;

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
  }) async => const AdminUsersResponseModel(users: []);

  @override
  Future<bool> verifyUser({
    required String userId,
    required bool isVerified,
    String? reason,
    String? token,
  }) async => true;
}

void main() {
  group('AdminRemoteDataSource wallet endpoints', () {
    test('calls exact GET/PATCH paths, query parameters, and payloads', () async {
      final client = _MockHttpClient((req) async {
        final path = req.requestUri.path;
        if (path == '/api/v1/admin/wallets') {
          return _MockHttpClientResponse(
            200,
            jsonEncode({
              'data': [
                {
                  'id': 'w1',
                  'userId': 'u1',
                  'userName': 'Farmer Ali',
                  'phone': '01700000000',
                  'role': 'farmer',
                  'availableBalance': 1500,
                  'lockedBalance': 500,
                  'status': 'active',
                },
              ],
              'meta': {'total': 1, 'page': 1, 'limit': 20, 'totalPages': 1},
            }),
          );
        }
        if (path == '/api/v1/admin/wallet/requests') {
          return _MockHttpClientResponse(
            200,
            jsonEncode({
              'data': [
                {
                  'id': 'req-123',
                  'userId': 'u1',
                  'type': 'withdrawal',
                  'status': 'pending',
                  'amount': 500,
                  'paymentMethod': 'bKash',
                  'accountNumber': '01700000000',
                  'user': {'name': 'Farmer Ali', 'phone': '01700000000'},
                },
              ],
              'meta': {'total': 1, 'page': 1, 'limit': 20, 'totalPages': 1},
            }),
          );
        }
        if (path == '/api/v1/admin/wallet/requests/ddsd') {
          return _MockHttpClientResponse(
            200,
            jsonEncode({
              'data': {
                'id': 'ddsd',
                'userId': 'u1',
                'type': 'deposit',
                'status': 'pending',
                'amount': 2000,
                'paymentMethod': 'bKash',
                'transactionId': 'TRX-99',
              },
            }),
          );
        }
        if (path == '/api/v1/admin/wallet/requests/esrer/verify') {
          return _MockHttpClientResponse(
            200,
            jsonEncode({
              'data': {
                'id': 'esrer',
                'userId': 'u1',
                'type': 'withdrawal',
                'status': 'approved',
                'amount': 500,
                'transactionId': 'BKASH-PAYOUT-12345',
                'adminNote': 'Verified with bKash statement.',
              },
            }),
          );
        }
        return _MockHttpClientResponse(404, '{}');
      });

      final ds = AdminRemoteDataSourceImpl(client: client);

      final walletsRes = await ds.getWallets(
        status: 'active',
        page: 1,
        limit: 20,
        token: 'test-token',
      );
      expect(walletsRes.wallets.length, 1);
      expect(walletsRes.wallets.first.availableBalance, 1500);
      expect(walletsRes.wallets.first.lockedBalance, 500);
      expect(walletsRes.wallets.first.totalBalance, 2000);
      expect(client.requests[0].requestUri.queryParameters, {
        'status': 'active',
        'page': '1',
        'limit': '20',
      });

      final requestsRes = await ds.getWalletRequests(
        type: 'all',
        status: 'all',
        userId: 'ffgfg',
        search: 'fgdf',
        page: 1,
        limit: 20,
        token: 'test-token',
      );
      expect(requestsRes.requests.length, 1);
      expect(requestsRes.requests.first.id, 'req-123');
      expect(client.requests[1].requestUri.queryParameters, {
        'type': 'all',
        'status': 'all',
        'userId': 'ffgfg',
        'search': 'fgdf',
        'page': '1',
        'limit': '20',
      });

      final detail = await ds.getWalletRequestById(
        requestId: 'ddsd',
        token: 'test-token',
      );
      expect(detail.id, 'ddsd');
      expect(detail.transactionId, 'TRX-99');

      final verified = await ds.verifyWalletRequest(
        requestId: 'esrer',
        status: 'approved',
        transactionId: 'BKASH-PAYOUT-12345',
        adminNote: 'Verified with bKash statement.',
        token: 'test-token',
      );
      expect(verified?.status, 'approved');
      expect(client.requests[3].methodName, 'PATCH');
      expect(jsonDecode(client.requests[3].bodyString), {
        'status': 'approved',
        'transactionId': 'BKASH-PAYOUT-12345',
        'adminNote': 'Verified with bKash statement.',
      });
    });
  });

  group('AdminWalletScreen widget flow', () {
    testWidgets(
      'displays KPIs, wallets, requests, request details, and verifies request',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final fakeDs = _FakeAdminRemoteDataSource();
        final dashboardProvider = AdminDashboardProvider(dataSource: fakeDs);
        final walletProvider = AdminWalletProvider(dataSource: fakeDs);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => AuthProvider()),
              ChangeNotifierProvider(create: (_) => AppStateProvider()),
              ChangeNotifierProvider(create: (_) => OrderProvider()),
              ChangeNotifierProvider.value(value: dashboardProvider),
              ChangeNotifierProvider.value(value: walletProvider),
            ],
            child: const MaterialApp(home: AdminWalletScreen()),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Treasury & Wallet Control'), findsOneWidget);
        expect(find.text('Active Escrow Float'), findsOneWidget);
        expect(find.text('Karim Uddin'), findsOneWidget);
        expect(fakeDs.lastWalletStatus, 'active');

        // Switch to Wallet Requests tab
        await tester.tap(find.text('Wallet Requests'));
        await tester.pumpAndSettle();

        expect(find.text('Deposit & Withdrawal Requests'), findsOneWidget);
        expect(find.text('bKash'), findsOneWidget);
        expect(find.text('Verify'), findsOneWidget);

        // Open Request Details dialog (GET /admin/wallet/requests/{id})
        await tester.tap(find.text('Details').first);
        await tester.pumpAndSettle();

        expect(find.text('Wallet Request Details'), findsOneWidget);
        expect(fakeDs.lastFetchedDetailsId, 'req-1');

        // Click Approve from inside details modal to open Verify dialog
        await tester.tap(find.text('Approve'));
        await tester.pumpAndSettle();

        expect(find.text('Verify Wallet Request'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextField, 'e.g. BKASH-PAYOUT-12345'),
          'BKASH-PAYOUT-12345',
        );
        await tester.tap(find.text('Confirm Approval'));
        await tester.pumpAndSettle();

        expect(fakeDs.lastVerifiedId, 'req-1');
        expect(fakeDs.lastVerifiedStatus, 'approved');
        expect(fakeDs.lastVerifiedTxId, 'BKASH-PAYOUT-12345');
      },
    );
  });

  group('AdminDashboardScreen with wallet info', () {
    testWidgets(
      'displays KPI metrics, wallet treasury summary, recent requests, and tab navigation',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final fakeDs = _FakeAdminRemoteDataSource();
        final dashboardProvider = AdminDashboardProvider(dataSource: fakeDs);
        final walletProvider = AdminWalletProvider(dataSource: fakeDs);
        int? navigatedIndex;

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => AuthProvider()),
              ChangeNotifierProvider(create: (_) => AppStateProvider()),
              ChangeNotifierProvider.value(value: dashboardProvider),
              ChangeNotifierProvider.value(value: walletProvider),
            ],
            child: MaterialApp(
              home: AdminDashboardScreen(
                onNavigateToTab: (idx) => navigatedIndex = idx,
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Executive Dashboard'), findsOneWidget);
        expect(find.text('Wallet Treasury & Liquidity'), findsOneWidget);
        expect(find.text('Admin Wallet'), findsOneWidget);
        expect(find.text('Available User Float'), findsOneWidget);
        expect(find.text('Combined Wallet Pool'), findsOneWidget);
        expect(find.text('Recent Wallet Requests'), findsOneWidget);
        expect(find.text('Karim Uddin • WITHDRAWAL'), findsOneWidget);
        expect(find.text('1 Pending Requests'), findsOneWidget);

        await tester.tap(find.text('Manage Wallets'));
        await tester.pumpAndSettle();

        expect(navigatedIndex, 5);
      },
    );
  });
}
