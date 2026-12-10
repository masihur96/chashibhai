import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/features/auth/presentation/state/auth_provider.dart';
import 'package:chashibhai/features/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:chashibhai/features/wallet/data/models/deposit_request_model.dart';
import 'package:chashibhai/features/wallet/data/models/withdraw_request_model.dart';
import 'package:chashibhai/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:chashibhai/features/wallet/presentation/state/order_provider.dart';
import 'package:chashibhai/features/wallet/presentation/views/deposit_screen.dart';
import 'package:chashibhai/features/wallet/presentation/views/escrow_detail_screen.dart';
import 'package:chashibhai/features/wallet/presentation/views/escrow_screen.dart';
import 'package:chashibhai/features/wallet/presentation/views/transactions_screen.dart';
import 'package:chashibhai/features/wallet/presentation/views/wallet_screen.dart';
import 'package:chashibhai/features/wallet/presentation/views/withdraw_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _MockWalletHttpHeaders implements HttpHeaders {
  final Map<String, String> storage;
  _MockWalletHttpHeaders(this.storage);

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    storage[name.toLowerCase()] = value.toString();
  }

  @override
  int contentLength = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockWalletHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final String responseBody;

  _MockWalletHttpClientResponse(this.statusCode, this.responseBody);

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
  int contentLength = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockWalletHttpClientRequest implements HttpClientRequest {
  final _MockWalletHttpClient parent;
  _MockWalletHttpClientRequest(this.parent);

  @override
  HttpHeaders get headers => _MockWalletHttpHeaders(parent.lastHeaders);

  @override
  void add(List<int> data) {
    parent.lastBody = utf8.decode(data, allowMalformed: true);
  }

  @override
  void write(Object? obj) {
    if (obj != null) parent.lastBody = obj.toString();
  }

  @override
  Future<HttpClientResponse> close() async => _MockWalletHttpClientResponse(
    parent.statusCodeToReturn,
    parent.responseBodyToReturn,
  );

  @override
  int contentLength = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockWalletHttpClient implements HttpClient {
  String? lastMethod;
  Uri? lastUri;
  String? lastBody;
  final Map<String, String> lastHeaders = {};
  int statusCodeToReturn = 200;
  String responseBodyToReturn = '{}';

  @override
  Duration? connectionTimeout;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #openUrl) {
      lastMethod = invocation.positionalArguments[0] as String;
      lastUri = invocation.positionalArguments[1] as Uri;
      lastBody = null;
      lastHeaders.clear();
      return Future.value(_MockWalletHttpClientRequest(this));
    }
    return super.noSuchMethod(invocation);
  }
}

class _FakeWalletRepository extends Fake implements WalletRepository {
  double available = 2500.0;
  double locked = 750.0;
  DepositRequestModel? lastDeposit;
  WithdrawRequestModel? lastWithdraw;
  String? lastTxType;
  String? lastEscrowId;

  final List<Transaction> txs = [
    Transaction(
      id: 'tx_1',
      userId: 'u1',
      type: TransactionType.deposit,
      amount: 1000,
      createdAt: DateTime(2026, 12, 10, 9, 0),
      paymentMethod: 'bkash',
      referenceId: 'TRX987654321',
      note: 'Deposit via bKash',
      status: 'completed',
    ),
  ];

  final List<EscrowRecord> escrowList = [
    EscrowRecord(
      id: 'dffdd',
      orderId: 'ord_101',
      amount: 750,
      status: 'locked',
      productName: 'Bogura Shalgom',
      note: 'Held until delivery',
      createdAt: DateTime(2026, 12, 10),
      transactions: [
        Transaction(
          id: 'tx_esc_1',
          userId: 'u1',
          type: TransactionType.escrow,
          amount: 750,
          createdAt: DateTime(2026, 12, 10),
          note: 'Escrow locked for Order #ord_101',
          status: 'locked',
        ),
      ],
    ),
  ];

  @override
  Future<WalletBalance> getBalance({String? token}) async => WalletBalance(
    availableBalance: available,
    lockedBalance: locked,
  );

  @override
  Future<Transaction> deposit({
    required DepositRequestModel request,
    String? token,
  }) async {
    lastDeposit = request;
    available += request.amount;
    final tx = Transaction(
      id: 'tx_dep_new',
      userId: 'u1',
      type: TransactionType.deposit,
      amount: request.amount,
      createdAt: DateTime.now(),
      paymentMethod: request.paymentMethod,
      referenceId: request.referenceId,
      note: request.note,
      status: 'completed',
      balanceAfter: available,
    );
    txs.insert(0, tx);
    return tx;
  }

  @override
  Future<Transaction> withdraw({
    required WithdrawRequestModel request,
    String? token,
  }) async {
    lastWithdraw = request;
    available -= request.amount;
    final tx = Transaction(
      id: 'tx_wdr_new',
      userId: 'u1',
      type: TransactionType.withdrawal,
      amount: request.amount,
      createdAt: DateTime.now(),
      paymentMethod: request.paymentMethod,
      note: request.note,
      status: 'pending',
      balanceAfter: available,
    );
    txs.insert(0, tx);
    return tx;
  }

  @override
  Future<List<Transaction>> getTransactions({
    String? type,
    int page = 1,
    int limit = 10,
    String? token,
  }) async {
    lastTxType = type;
    if (type == null || type.isEmpty) return List.of(txs);
    return txs.where((t) => t.type.name == type).toList();
  }

  @override
  Future<List<EscrowRecord>> getEscrows({String? token}) async => escrowList;

  @override
  Future<EscrowRecord> getEscrowById({
    required String escrowId,
    String? token,
  }) async {
    lastEscrowId = escrowId;
    return escrowList.firstWhere(
      (e) => e.id == escrowId,
      orElse: () => escrowList.first,
    );
  }
}

class _FakeWalletAuthProvider extends AuthProvider {
  double _balance = 2500.0;

  @override
  bool get isAuthenticated => true;

  @override
  String? get token => 'wallet_test_token';

  @override
  double get walletBalance => _balance;

  @override
  AppUser? get currentUser => AppUser(
    id: 'u1',
    name: 'Wallet Tester',
    role: UserRole.buyer,
    phone: '+8801712345678',
    walletBalance: _balance,
  );

  @override
  void updateWalletBalance(double balance) {
    _balance = balance;
    notifyListeners();
  }
}

void main() {
  group('WalletRemoteDataSourceImpl cURL API tests', () {
    test('executes deposit, withdraw, balance, transactions, escrow, and escrow details cURLs', () async {
      final client = _MockWalletHttpClient();
      final ds = WalletRemoteDataSourceImpl(client: client);

      // 1. POST /api/v1/wallet/deposit
      client.statusCodeToReturn = 201;
      client.responseBodyToReturn = jsonEncode({
        'success': true,
        'data': {
          'id': 'tx_dep_1',
          'userId': 'u1',
          'type': 'deposit',
          'amount': 1000,
          'paymentMethod': 'bkash',
          'referenceId': 'TRX987654321',
          'note': 'Deposit via bKash',
          'status': 'completed',
          'createdAt': '2026-12-10T10:00:00.000Z',
        },
      });
      final depTx = await ds.deposit(
        request: const DepositRequestModel(
          amount: 1000,
          paymentMethod: 'bkash',
          referenceId: 'TRX987654321',
          note: 'Deposit via bKash',
        ),
        token: 'tok',
      );
      expect(client.lastMethod, 'POST');
      expect(client.lastUri.toString(), endsWith('/api/v1/wallet/deposit'));
      final depBody = jsonDecode(client.lastBody!) as Map<String, dynamic>;
      expect(depBody['amount'], 1000);
      expect(depBody['paymentMethod'], 'bkash');
      expect(depBody['referenceId'], 'TRX987654321');
      expect(depBody['note'], 'Deposit via bKash');
      expect(depTx.type, TransactionType.deposit);

      // 2. POST /api/v1/wallet/withdraw
      client.responseBodyToReturn = jsonEncode({
        'success': true,
        'data': {
          'id': 'tx_wdr_1',
          'userId': 'u1',
          'type': 'withdrawal',
          'amount': 500,
          'paymentMethod': 'bkash',
          'note': 'Withdrawal to personal bKash',
          'status': 'pending',
          'createdAt': '2026-12-10T10:05:00.000Z',
        },
      });
      final wdrTx = await ds.withdraw(
        request: const WithdrawRequestModel(
          amount: 500,
          paymentMethod: 'bkash',
          accountNumber: '01712345678',
          note: 'Withdrawal to personal bKash',
        ),
        token: 'tok',
      );
      expect(client.lastMethod, 'POST');
      expect(client.lastUri.toString(), endsWith('/api/v1/wallet/withdraw'));
      final wdrBody = jsonDecode(client.lastBody!) as Map<String, dynamic>;
      expect(wdrBody['amount'], 500);
      expect(wdrBody['paymentMethod'], 'bkash');
      expect(wdrBody['accountNumber'], '01712345678');
      expect(wdrBody['note'], 'Withdrawal to personal bKash');
      expect(wdrTx.type, TransactionType.withdrawal);

      // 3. GET /api/v1/wallet/balance
      client.statusCodeToReturn = 200;
      client.responseBodyToReturn = jsonEncode({
        'success': true,
        'data': {
          'availableBalance': 3500,
          'lockedBalance': 750,
          'totalBalance': 4250,
          'currency': 'BDT',
        },
      });
      final balance = await ds.getBalance(token: 'tok');
      expect(client.lastMethod, 'GET');
      expect(client.lastUri.toString(), endsWith('/api/v1/wallet/balance'));
      expect(balance.availableBalance, 3500.0);
      expect(balance.lockedBalance, 750.0);
      expect(balance.totalBalance, 4250.0);

      // 4. GET /api/v1/wallet/transactions?type=deposit&page=1&limit=10
      client.responseBodyToReturn = jsonEncode({
        'success': true,
        'data': [
          {
            'id': 'tx_1',
            'userId': 'u1',
            'type': 'deposit',
            'amount': 1000,
            'paymentMethod': 'bkash',
            'referenceId': 'TRX987654321',
            'note': 'Deposit via bKash',
            'createdAt': '2026-12-10T10:00:00.000Z',
          },
        ],
      });
      final txs = await ds.getTransactions(
        type: 'deposit',
        page: 1,
        limit: 10,
        token: 'tok',
      );
      expect(client.lastMethod, 'GET');
      expect(
        client.lastUri.toString(),
        endsWith('/api/v1/wallet/transactions?type=deposit&page=1&limit=10'),
      );
      expect(txs.length, 1);
      expect(txs.first.referenceId, 'TRX987654321');

      // 5. GET /api/v1/wallet/escrow
      client.responseBodyToReturn = jsonEncode({
        'success': true,
        'data': [
          {
            'id': 'dffdd',
            'orderId': 'ord_1',
            'amount': 750,
            'status': 'locked',
            'productName': 'Potatoes',
          },
        ],
      });
      final escrows = await ds.getEscrows(token: 'tok');
      expect(client.lastMethod, 'GET');
      expect(client.lastUri.toString(), endsWith('/api/v1/wallet/escrow'));
      expect(escrows.length, 1);
      expect(escrows.first.id, 'dffdd');

      // 6. GET /api/v1/wallet/escrow/dffdd
      client.responseBodyToReturn = jsonEncode({
        'success': true,
        'data': {
          'id': 'dffdd',
          'orderId': 'ord_1',
          'amount': 750,
          'status': 'locked',
          'transactions': [
            {
              'id': 'tx_e1',
              'userId': 'u1',
              'type': 'escrow',
              'amount': 750,
              'note': 'Escrow locked',
              'createdAt': '2026-12-10T10:00:00.000Z',
            },
          ],
        },
      });
      final detail = await ds.getEscrowById(escrowId: 'dffdd', token: 'tok');
      expect(client.lastMethod, 'GET');
      expect(
        client.lastUri.toString(),
        endsWith('/api/v1/wallet/escrow/dffdd'),
      );
      expect(detail.amount, 750.0);
      expect(detail.transactions.length, 1);
    });
  });

  group('Wallet UI Widget Tests', () {
    late _FakeWalletRepository fakeRepo;
    late _FakeWalletAuthProvider fakeAuth;
    late OrderProvider orderProvider;

    setUp(() {
      fakeRepo = _FakeWalletRepository();
      fakeAuth = _FakeWalletAuthProvider();
      orderProvider = OrderProvider(walletRepository: fakeRepo);
    });

    testWidgets('WalletScreen renders live balance, escrow vault, and recent transactions', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: fakeAuth),
            ChangeNotifierProvider<OrderProvider>.value(value: orderProvider),
          ],
          child: const MaterialApp(home: WalletScreen()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('My Wallet'), findsOneWidget);
      expect(find.text('৳2,500.00'), findsOneWidget);
      expect(find.text('৳750.00'), findsOneWidget);
      expect(find.text('৳3,250.00'), findsOneWidget);
      expect(find.text('1 active lock • ৳750.00 locked'), findsOneWidget);
      expect(find.text('Deposit via bKash'), findsOneWidget);
    });

    testWidgets('DepositScreen submits POST /api/v1/wallet/deposit and updates balance', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: fakeAuth),
            ChangeNotifierProvider<OrderProvider>.value(value: orderProvider),
          ],
          child: const MaterialApp(home: DepositScreen()),
        ),
      );

      await tester.enterText(find.byType(TextField).at(0), '1000');
      await tester.enterText(find.byType(TextField).at(1), 'TRX987654321');
      await tester.enterText(find.byType(TextField).at(2), 'Deposit via bKash');
      final depositBtn = find.widgetWithText(ElevatedButton, 'Deposit Funds');
      await tester.ensureVisible(depositBtn);
      await tester.tap(depositBtn);
      await tester.pumpAndSettle();

      expect(fakeRepo.lastDeposit?.amount, 1000.0);
      expect(fakeRepo.lastDeposit?.paymentMethod, 'bkash');
      expect(fakeRepo.lastDeposit?.referenceId, 'TRX987654321');
      expect(fakeRepo.lastDeposit?.note, 'Deposit via bKash');
      expect(fakeAuth.walletBalance, 3500.0);
    });

    testWidgets('WithdrawScreen submits POST /api/v1/wallet/withdraw and updates balance', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: fakeAuth),
            ChangeNotifierProvider<OrderProvider>.value(value: orderProvider),
          ],
          child: const MaterialApp(home: WithdrawScreen()),
        ),
      );

      await tester.enterText(find.byType(TextField).at(0), '500');
      await tester.enterText(find.byType(TextField).at(1), '01712345678');
      await tester.enterText(find.byType(TextField).at(2), 'Withdrawal to personal bKash');
      final withdrawBtn =
          find.widgetWithText(ElevatedButton, 'Submit Withdrawal Request');
      await tester.ensureVisible(withdrawBtn);
      await tester.tap(withdrawBtn);
      await tester.pumpAndSettle();

      expect(fakeRepo.lastWithdraw?.amount, 500.0);
      expect(fakeRepo.lastWithdraw?.accountNumber, '01712345678');
      expect(fakeRepo.lastWithdraw?.note, 'Withdrawal to personal bKash');
      expect(fakeAuth.walletBalance, 2000.0);
    });

    testWidgets('EscrowScreen opens EscrowDetailScreen with transactions', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: fakeAuth),
            ChangeNotifierProvider<OrderProvider>.value(value: orderProvider),
          ],
          child: const MaterialApp(home: EscrowScreen()),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Bogura Shalgom'), findsOneWidget);

      await tester.tap(find.text('Bogura Shalgom'));
      await tester.pumpAndSettle();

      expect(find.byType(EscrowDetailScreen), findsOneWidget);
      expect(fakeRepo.lastEscrowId, 'dffdd');
      expect(find.text('/api/v1/wallet/escrow/dffdd'), findsOneWidget);
      expect(find.text('Escrow locked for Order #ord_101'), findsOneWidget);
    });

    testWidgets('TransactionsScreen loads and filters transactions by type', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: fakeAuth),
            ChangeNotifierProvider<OrderProvider>.value(value: orderProvider),
          ],
          child: const MaterialApp(home: TransactionsScreen()),
        ),
      );

      await tester.pumpAndSettle();
      await tester.tap(find.text('Deposit'));
      await tester.pumpAndSettle();

      expect(fakeRepo.lastTxType, 'deposit');
      expect(find.text('Deposit via bKash'), findsOneWidget);
    });
  });
}
