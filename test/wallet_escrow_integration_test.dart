import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/core/presentation/widgets/escrow_status_widgets.dart';
import 'package:chashibhai/features/account/presentation/state/review_provider.dart';
import 'package:chashibhai/features/auth/presentation/state/auth_provider.dart';
import 'package:chashibhai/features/buyer/domain/repositories/buyer_repository.dart';
import 'package:chashibhai/features/buyer/presentation/state/demand_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/negotiation_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/product_provider.dart';
import 'package:chashibhai/features/buyer/presentation/views/demand_offers_screen.dart';
import 'package:chashibhai/features/buyer/presentation/views/my_bids_screen.dart';
import 'package:chashibhai/features/buyer/presentation/views/negotiation_details_screen.dart';
import 'package:chashibhai/features/buyer/presentation/views/product_details.dart';
import 'package:chashibhai/features/farmer/presentation/views/farmer_earnings_escrow_screen.dart';
import 'package:chashibhai/features/order/presentation/views/order_details_screen.dart';
import 'package:chashibhai/features/wallet/data/models/deposit_request_model.dart';
import 'package:chashibhai/features/wallet/data/models/withdraw_request_model.dart';
import 'package:chashibhai/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:chashibhai/features/wallet/presentation/state/order_provider.dart';
import 'package:chashibhai/features/wallet/presentation/views/transactions_screen.dart';
import 'package:chashibhai/features/wallet/presentation/views/wallet_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class _FakeWalletRepository implements WalletRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  WalletBalance balance = const WalletBalance(
    availableBalance: 30000,
    reservedBalance: 5000,
    lockedBalance: 15000,
    totalBalance: 50000,
  );
  List<Transaction> transactions = [];
  List<EscrowRecord> escrows = [];
  List<Order> orders = [];

  @override
  Future<WalletBalance> getBalance({String? token}) async => balance;

  @override
  Future<List<Transaction>> getTransactions({
    String? type,
    int page = 1,
    int limit = 10,
    String? token,
  }) async {
    if (type == null || type == 'all') return transactions;
    return transactions.where((t) => t.rawType == type || t.type.name == type).toList();
  }

  @override
  Future<List<EscrowRecord>> getEscrows({String? token}) async => escrows;

  @override
  Future<EscrowRecord> getEscrowById({required String escrowId, String? token}) async =>
      escrows.firstWhere((e) => e.id == escrowId);

  @override
  Future<OrdersPageResult> getMyOrders({
    String status = 'all',
    int page = 1,
    int limit = 10,
    String? token,
  }) async =>
      OrdersPageResult(
        orders: orders,
        meta: OrdersPaginationMeta(
          total: orders.length,
          page: 1,
          limit: limit,
          totalPages: 1,
        ),
      );

  @override
  Future<Order> getOrderById({required String orderId, String? token}) async =>
      orders.firstWhere((o) => o.id == orderId);

  @override
  Future<Transaction> deposit({required DepositRequestModel request, String? token}) async =>
      Transaction(
        id: 'tx_dep',
        userId: 'u1',
        type: TransactionType.deposit,
        amount: request.amount,
        createdAt: DateTime.now(),
      );

  @override
  Future<Transaction> withdraw({required WithdrawRequestModel request, String? token}) async =>
      Transaction(
        id: 'tx_wdr',
        userId: 'u1',
        type: TransactionType.withdrawal,
        amount: request.amount,
        createdAt: DateTime.now(),
      );

  @override
  Future<Order> dispatchOrder({required String orderId, String? token}) async {
    final idx = orders.indexWhere((o) => o.id == orderId);
    final updated = (idx != -1 ? orders[idx] : orders.first).copyWith(
      status: OrderStatus.dispatched,
      rawStatus: 'dispatched',
    );
    if (idx != -1) orders[idx] = updated;
    return updated;
  }

  @override
  Future<Order> deliverOrder({required String orderId, String? token}) async {
    final idx = orders.indexWhere((o) => o.id == orderId);
    final updated = (idx != -1 ? orders[idx] : orders.first).copyWith(
      status: OrderStatus.delivered,
      rawStatus: 'delivered',
      escrowStatus: 'RELEASED',
    );
    if (idx != -1) orders[idx] = updated;
    return updated;
  }

  @override
  Future<Order> cancelOrder({required String orderId, String? token}) async {
    final idx = orders.indexWhere((o) => o.id == orderId);
    final updated = (idx != -1 ? orders[idx] : orders.first).copyWith(
      status: OrderStatus.cancelled,
      rawStatus: 'cancelled',
      escrowStatus: 'REFUNDED',
    );
    if (idx != -1) orders[idx] = updated;
    return updated;
  }

  @override
  Future<Order> rejectOrder({required String orderId, String? token}) async {
    final idx = orders.indexWhere((o) => o.id == orderId);
    final updated = (idx != -1 ? orders[idx] : orders.first).copyWith(
      status: OrderStatus.cancelled,
      rawStatus: 'rejected',
      escrowStatus: 'REFUNDED',
    );
    if (idx != -1) orders[idx] = updated;
    return updated;
  }
}

class _FakeBuyerRepository implements BuyerRepository {
  List<Bid> myBids = [];
  List<DemandOffer> demandOffers = [];
  DemandPost? demand;
  Negotiation? negotiation;
  bool failAcceptWithInsufficientBalance = false;

  @override
  Future<List<Bid>> getMyBids({String? token}) async => myBids;

  @override
  Future<List<DemandOffer>> getDemandOffers({required String demandId, String? token}) async =>
      demandOffers;

  @override
  Future<DemandPost> getDemandById({required String demandId, String? token}) async =>
      demand!;

  @override
  Future<List<Negotiation>> getNegotiationsByProductId({
    required String productId,
    String? token,
  }) async =>
      negotiation != null ? [negotiation!] : [];

  @override
  Future<List<Bid>> getBidsByProductId({
    required String productId,
    String? token,
  }) async =>
      [];

  @override
  Future<Negotiation> getNegotiationById({required String negotiationId, String? token}) async =>
      negotiation!;

  @override
  Future<Negotiation> acceptNegotiation({required String negotiationId, String? token}) async {
    if (failAcceptWithInsufficientBalance) {
      throw Exception('Insufficient wallet balance. Please add funds to confirm this order.');
    }
    return negotiation!.copyWith(status: NegotiationStatus.accepted);
  }

  @override
  Future<AcceptDemandOfferResult> acceptDemandOffer({
    required String demandId,
    required String offerId,
    String? token,
  }) async {
    if (failAcceptWithInsufficientBalance) {
      throw Exception('Insufficient wallet balance');
    }
    return AcceptDemandOfferResult(
      success: true,
      message: 'Offer accepted and locked in Escrow!',
      demandId: demandId,
      offerId: offerId,
      status: 'accepted',
      order: {'id': 'ord_99'},
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeProductProvider extends ProductProvider {
  @override
  List<Product> get products => [];
}

class _FakeAuthProvider extends AuthProvider {
  AppUser? _user;
  String? _tok;
  double _bal = 0.0;

  void setTestUser(AppUser user, {String token = 'tok'}) {
    _user = user;
    _tok = token;
    _bal = user.walletBalance;
  }

  @override
  bool get isAuthenticated => _user != null;

  @override
  AppUser? get currentUser => _user;

  @override
  UserRole get userRole => _user?.role ?? UserRole.buyer;

  @override
  String? get token => _tok;

  @override
  double get walletBalance => _bal;

  @override
  void updateWalletBalance(double balance) {
    _bal = balance;
    notifyListeners();
  }
}

Widget _wrapWithProviders({
  required Widget child,
  required AuthProvider authProvider,
  required OrderProvider orderProvider,
  DemandProvider? demandProvider,
  NegotiationProvider? negotiationProvider,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
      ChangeNotifierProvider<OrderProvider>.value(value: orderProvider),
      ChangeNotifierProvider<DemandProvider>.value(
        value: demandProvider ?? DemandProvider(buyerRepository: _FakeBuyerRepository()),
      ),
      ChangeNotifierProvider<NegotiationProvider>.value(
        value: negotiationProvider ??
            NegotiationProvider(buyerRepository: _FakeBuyerRepository()),
      ),
      ChangeNotifierProvider<ProductProvider>.value(value: _FakeProductProvider()),
      ChangeNotifierProvider<ReviewProvider>.value(value: ReviewProvider()),
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  group('Models & Escrow States', () {
    test('WalletBalance parses total, available, reserved, and escrow locked', () {
      final wb = WalletBalance.fromJson({
        'availableBalance': 30000,
        'reservedBalance': 5000,
        'lockedBalance': 15000,
        'totalBalance': 50000,
      });
      expect(wb.availableBalance, 30000);
      expect(wb.reservedBalance, 5000);
      expect(wb.lockedBalance, 15000);
      expect(wb.totalBalance, 50000);
    });

    test('Transaction parses all 8 transaction categories', () {
      final types = {
        'deposit': TransactionType.deposit,
        'bid_reservation': TransactionType.bidReservation,
        'reservation_release': TransactionType.reservationRelease,
        'escrow': TransactionType.escrow,
        'release': TransactionType.release,
        'refund': TransactionType.refund,
        'commission': TransactionType.commission,
        'withdrawal': TransactionType.withdrawal,
      };
      for (final entry in types.entries) {
        final tx = Transaction.fromJson({
          'id': 'tx_${entry.key}',
          'userId': 'u1',
          'type': entry.key,
          'amount': 1000,
          'createdAt': '2026-12-20T10:00:00.000Z',
        });
        expect(tx.type, entry.value);
      }
    });

    test('EscrowPaymentStatus maps all 6 states with required descriptions', () {
      expect(
        EscrowPaymentStatus.fromString('NOT_RESERVED'),
        EscrowPaymentStatus.notReserved,
      );
      expect(
        EscrowPaymentStatus.fromString('RESERVED').description,
        'Your funds are temporarily reserved for this auction bid.',
      );
      expect(
        EscrowPaymentStatus.fromString('LOCKED').description,
        'Your payment is secured in Escrow for this order.',
      );
      expect(
        EscrowPaymentStatus.fromString('RELEASED').description,
        'Payment has been released to the Farmer.',
      );
      expect(
        EscrowPaymentStatus.fromString('REFUNDED').description,
        'Your payment has been refunded.',
      );
      expect(
        EscrowPaymentStatus.fromString('DISPUTED').description,
        'Payment is temporarily held while the dispute is being reviewed.',
      );
    });
  });

  group('Buyer Wallet & Transactions UI', () {
    testWidgets('Buyer Wallet displays Total, Available, Reserved, Escrow Locked and Reservations tab',
        (tester) async {
      final auth = _FakeAuthProvider()
        ..setTestUser(
          AppUser(
            id: 'b1',
            name: 'Buyer One',
            phone: '01700000001',
            role: UserRole.buyer,
            walletBalance: 30000,
          ),
        );
      final repo = _FakeWalletRepository()
        ..transactions = [
          Transaction(
            id: 'tx_1',
            userId: 'b1',
            type: TransactionType.bidReservation,
            amount: 5000,
            createdAt: DateTime(2026, 12, 20),
            referenceId: 'BID-101',
            status: 'completed',
          ),
        ];
      final buyerRepo = _FakeBuyerRepository()
        ..myBids = [
          Bid(
            id: 'bid_1',
            productId: 'prod_1',
            buyerId: 'b1',
            amount: 5000,
            reservedAmount: 5000,
            reservationStatus: 'RESERVED',
            productName: 'Organic Potatoes',
            createdAt: DateTime(2026, 12, 20),
          ),
        ];
      final orderProvider = OrderProvider(walletRepository: repo);
      final demandProvider = DemandProvider(buyerRepository: buyerRepo);

      await tester.pumpWidget(
        _wrapWithProviders(
          child: const WalletScreen(),
          authProvider: auth,
          orderProvider: orderProvider,
          demandProvider: demandProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Available Balance'), findsOneWidget);
      expect(find.text('Total Balance'), findsOneWidget);
      expect(find.text('Reserved'), findsOneWidget);
      expect(find.text('Escrow Locked'), findsOneWidget);
      expect(find.textContaining('30,000.00'), findsWidgets);
      expect(find.textContaining('5,000.00'), findsWidgets);

      // Tap Reservations tab
      await tester.ensureVisible(find.text('Reservations'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reservations'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Organic Potatoes'));
      expect(find.text('Organic Potatoes'), findsOneWidget);
    });

    testWidgets('TransactionsScreen shows all 8 category filters & date filters', (tester) async {
      final repo = _FakeWalletRepository()
        ..transactions = [
          Transaction(
            id: 'tx_r1',
            userId: 'b1',
            type: TransactionType.refund,
            amount: 1200,
            createdAt: DateTime.now(),
            referenceId: 'REF-88',
            status: 'completed',
          ),
        ];
      final auth = AuthProvider();
      final orderProvider = OrderProvider(walletRepository: repo);

      await tester.pumpWidget(
        _wrapWithProviders(
          child: const TransactionsScreen(),
          authProvider: auth,
          orderProvider: orderProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bid Reservation'), findsOneWidget);
      expect(find.text('Reservation Release'), findsOneWidget);
      expect(find.text('Escrow Lock'), findsOneWidget);
      expect(find.text('Escrow Release'), findsOneWidget);
      expect(find.text('Refund'), findsOneWidget);
      expect(find.text('Commission'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);

      // Tap transaction to open Transaction Details sheet
      await tester.tap(find.textContaining('Refund #'));
      await tester.pumpAndSettle();
      expect(find.text('Transaction Details'), findsOneWidget);
      expect(find.text('REF-88'), findsOneWidget);
    });
  });

  group('Auction Outbid & Winning Escrow UI', () {
    testWidgets('MyBidsScreen shows outbid release message and confirmed vs awaiting winning escrow',
        (tester) async {
      final auth = _FakeAuthProvider()
        ..setTestUser(
          AppUser(
            id: 'b1',
            name: 'Buyer One',
            phone: '01700000001',
            role: UserRole.buyer,
            walletBalance: 25000,
          ),
        );
      final buyerRepo = _FakeBuyerRepository()
        ..myBids = [
          Bid(
            id: 'b_outbid',
            productId: 'p1',
            buyerId: 'b1',
            amount: 4000,
            reservedAmount: 4000,
            status: 'outbid',
            isWinning: false,
            productName: 'Red Onions',
            createdAt: DateTime(2026, 12, 20),
          ),
          Bid(
            id: 'b_won_pending',
            productId: 'p2',
            buyerId: 'b1',
            amount: 8000,
            reservedAmount: 8000,
            status: 'won',
            isWinning: true,
            auctionEnded: true,
            reservationStatus: 'RESERVED',
            productName: 'Basmati Rice',
            createdAt: DateTime(2026, 12, 20),
          ),
          Bid(
            id: 'b_won_locked',
            productId: 'p3',
            buyerId: 'b1',
            amount: 9500,
            reservedAmount: 9500,
            status: 'won',
            isWinning: true,
            auctionEnded: true,
            escrowStatus: 'LOCKED',
            orderId: 'ORD-77',
            productName: 'Tomatoes',
            createdAt: DateTime(2026, 12, 20),
          ),
        ];

      await tester.pumpWidget(
        _wrapWithProviders(
          child: const MyBidsScreen(),
          authProvider: auth,
          orderProvider: OrderProvider(walletRepository: _FakeWalletRepository()),
          demandProvider: DemandProvider(buyerRepository: buyerRepo),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Your bid is no longer the highest bid. Your reserved balance'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.textContaining('Awaiting backend confirmation to convert'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining('Awaiting backend confirmation to convert'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.textContaining('Escrow Locked for Order #ORD-77'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining('Escrow Locked for Order #ORD-77'),
        findsOneWidget,
      );
    });
  });

  group('Order Escrow Details & Farmer Earnings UI', () {
    testWidgets('EscrowPaymentDetailsCard hides Farmer Receivable for Buyer and shows it for Farmer',
        (tester) async {
      final order = Order(
        id: 'ord_1',
        buyerId: 'b1',
        farmerId: 'f1',
        finalPrice: 10000,
        quantity: 100,
        commission: 500,
        totalAmount: 10000,
        status: OrderStatus.confirmed,
        escrowStatus: 'LOCKED',
        escrowAmount: 10000,
        transactionReference: 'ESC-123',
        transactionDate: DateTime(2026, 12, 20),
      );
      final fmt = NumberFormat.currency(symbol: '৳', decimalDigits: 2);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EscrowPaymentDetailsCard(
              order: order,
              viewerRole: UserRole.buyer,
              currencyFormat: fmt,
            ),
          ),
        ),
      );
      expect(find.text('LOCKED'), findsOneWidget);
      expect(find.text('Your payment is secured in Escrow for this order.'), findsOneWidget);
      expect(find.text('Farmer Receivable Amount'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EscrowPaymentDetailsCard(
              order: order,
              viewerRole: UserRole.farmer,
              currencyFormat: fmt,
            ),
          ),
        ),
      );
      expect(find.text('Farmer Receivable Amount'), findsOneWidget);
      expect(find.text('৳9,500.00'), findsOneWidget);
    });

    testWidgets('FarmerEarningsEscrowScreen displays withdrawable balance, expected earnings, commission, and orders',
        (tester) async {
      final auth = _FakeAuthProvider()
        ..setTestUser(
          AppUser(
            id: 'f1',
            name: 'Farmer Rahim',
            phone: '01700000002',
            role: UserRole.farmer,
            walletBalance: 12000,
          ),
        );
      final repo = _FakeWalletRepository()
        ..balance = const WalletBalance(
          availableBalance: 12000,
          withdrawableBalance: 12000,
          pendingEarnings: 9500,
        )
        ..orders = [
          Order(
            id: 'ord_1',
            buyerId: 'b1',
            farmerId: 'f1',
            finalPrice: 10000,
            quantity: 100,
            commission: 500,
            totalAmount: 10000,
            status: OrderStatus.confirmed,
            escrowStatus: 'LOCKED',
            product: OrderProductInfo(
              id: 'p1',
              productName: 'Fresh Potatoes',
              unit: 'KG',
              imageUrl: '',
            ),
          ),
        ];

      await tester.pumpWidget(
        _wrapWithProviders(
          child: const FarmerEarningsEscrowScreen(),
          authProvider: auth,
          orderProvider: OrderProvider(walletRepository: repo),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Withdrawable Balance'), findsOneWidget);
      expect(find.text('Expected Earnings (In Escrow)'), findsOneWidget);
      expect(find.text('Commission Details'), findsOneWidget);
      expect(find.text('Escrow Secured'), findsOneWidget);
      expect(find.text('Fresh Potatoes'), findsOneWidget);
      expect(find.text('Reserved'), findsNothing);
    });

    testWidgets('OrderDetailsScreen shows REFUNDED and RELEASED escrow states', (tester) async {
      final auth = _FakeAuthProvider()
        ..setTestUser(
          AppUser(
            id: 'b1',
            name: 'Buyer One',
            phone: '01700000001',
            role: UserRole.buyer,
            walletBalance: 30000,
          ),
        );
      final order = Order(
        id: 'ord_ref',
        buyerId: 'b1',
        farmerId: 'f1',
        finalPrice: 5000,
        quantity: 50,
        commission: 250,
        totalAmount: 5000,
        status: OrderStatus.cancelled,
        escrowStatus: 'REFUNDED',
      );
      final repo = _FakeWalletRepository()..orders = [order];

      await tester.pumpWidget(
        _wrapWithProviders(
          child: OrderDetailsScreen(order: order),
          authProvider: auth,
          orderProvider: OrderProvider(walletRepository: repo),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Escrow Payment Details'), findsOneWidget);
      expect(find.text('REFUNDED'), findsOneWidget);
      expect(find.text('Your payment has been refunded.'), findsOneWidget);
    });

    testWidgets('OrderDetailsScreen shows Confirmed (Placed) timeline and Mark as Dispatched for Farmer/Seller',
        (tester) async {
      final auth = _FakeAuthProvider()
        ..setTestUser(
          AppUser(
            id: 'f1',
            name: 'Farmer Rahim',
            phone: '01700000002',
            role: UserRole.farmer,
            walletBalance: 12000,
          ),
        );
      final order = Order(
        id: 'ord_conf_1',
        buyerId: 'b1',
        farmerId: 'f1',
        finalPrice: 5000,
        quantity: 50,
        commission: 250,
        totalAmount: 5000,
        status: OrderStatus.confirmed,
        rawStatus: 'confirmed',
        escrowStatus: 'LOCKED',
      );
      final repo = _FakeWalletRepository()..orders = [order];

      await tester.pumpWidget(
        _wrapWithProviders(
          child: OrderDetailsScreen(order: order),
          authProvider: auth,
          orderProvider: OrderProvider(walletRepository: repo),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Confirmed (Placed)'), findsOneWidget);
      expect(find.text('Dispatched'), findsOneWidget);
      expect(find.text('Delivered'), findsOneWidget);
      expect(find.text('Placed'), findsNothing);
      expect(find.text('Mark as Dispatched'), findsOneWidget);
      expect(find.text('Reject Order'), findsOneWidget);

      await tester.ensureVisible(find.text('Mark as Dispatched'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark as Dispatched'));
      await tester.pumpAndSettle();

      // Confirm dialog
      await tester.tap(find.text('Mark Dispatched'));
      await tester.pumpAndSettle();

      expect(repo.orders.first.rawStatus, 'dispatched');
      expect(find.text('Mark as Delivered'), findsOneWidget);
    });
  });

  group('Negotiation & Demand Escrow Flows', () {
    testWidgets('NegotiationDetailsScreen shows Insufficient Balance dialog on accept failure',
        (tester) async {
      final auth = _FakeAuthProvider()
        ..setTestUser(
          AppUser(
            id: 'b1',
            name: 'Buyer One',
            phone: '01700000001',
            role: UserRole.buyer,
            walletBalance: 100,
          ),
        );
      final neg = Negotiation(
        id: 'neg_1',
        productId: 'p1',
        buyerId: 'b1',
        farmerId: 'f1',
        offerPrice: 50,
        quantity: 100,
        status: NegotiationStatus.countered,
        counterPrice: 55,
      );
      final buyerRepo = _FakeBuyerRepository()
        ..negotiation = neg
        ..failAcceptWithInsufficientBalance = true;

      await tester.pumpWidget(
        _wrapWithProviders(
          child: NegotiationDetailsScreen(
            negotiationId: 'neg_1',
            initialNegotiation: neg,
          ),
          authProvider: auth,
          orderProvider: OrderProvider(walletRepository: _FakeWalletRepository()),
          negotiationProvider: NegotiationProvider(buyerRepository: buyerRepo),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm Final Acceptance'), findsOneWidget);
      await tester.tap(find.text('Confirm & Accept'));
      await tester.pumpAndSettle();

      expect(
        find.text('Insufficient wallet balance. Please add funds to confirm this order.'),
        findsWidgets,
      );
      expect(find.text('Go to Wallet Deposit'), findsOneWidget);
    });

    testWidgets('DemandOffersScreen shows Available Wallet Balance and Confirm Supplier & Place Order',
        (tester) async {
      final auth = _FakeAuthProvider()
        ..setTestUser(
          AppUser(
            id: 'b1',
            name: 'Buyer One',
            phone: '01700000001',
            role: UserRole.buyer,
            walletBalance: 50000,
          ),
        );
      final demand = DemandPost(
        id: 'dem_1',
        buyerId: 'b1',
        productName: 'Onions',
        quantity: 100,
        callingPrice: 40,
        deliveryLocation: 'Dhaka',
        expiryTime: DateTime.now().add(const Duration(days: 3)),
        status: DemandStatus.active,
        tradeType: TradeType.negotiation,
        imageUrl: '',
        createdAt: DateTime.now(),
      );
      final offer = DemandOffer(
        id: 'off_1',
        demandId: 'dem_1',
        farmerId: 'f1',
        offerPrice: 38,
        createdAt: DateTime.now(),
        farmer: DemandOfferFarmer(
          id: 'f1',
          name: 'Farmer Karim',
          rating: 4.8,
        ),
      );
      final buyerRepo = _FakeBuyerRepository()
        ..demand = demand
        ..demandOffers = [offer];
      final walletRepo = _FakeWalletRepository();

      await tester.pumpWidget(
        _wrapWithProviders(
          child: DemandOffersScreen(demand: demand, demandId: 'dem_1'),
          authProvider: auth,
          orderProvider: OrderProvider(walletRepository: walletRepo),
          demandProvider: DemandProvider(buyerRepository: buyerRepo),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Accept Offer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accept Offer'));
      await tester.pumpAndSettle();

      expect(find.text('Available Wallet Balance'), findsOneWidget);
      expect(find.text('Confirm Supplier & Place Order'), findsOneWidget);
    });

    testWidgets('ProductDetailsScreen hides Negotiate and Counter Offer when negotiation already started',
        (tester) async {
      final auth = _FakeAuthProvider()
        ..setTestUser(
          AppUser(
            id: 'b1',
            name: 'Buyer One',
            phone: '01700000001',
            role: UserRole.buyer,
            walletBalance: 50000,
          ),
        );
      final product = Product(
        id: 'p_neg_1',
        farmerId: 'f1',
        productName: 'Fresh Cabbage',
        imageUrl: '',
        quantity: 100,
        unit: 'KG',
        minimumPrice: 30,
        tradeType: TradeType.negotiation,
        startTime: DateTime.now().subtract(const Duration(hours: 1)),
        endTime: DateTime.now().add(const Duration(days: 2)),
        category: 'Vegetables',
      );
      final neg = Negotiation(
        id: 'neg_active_1',
        productId: 'p_neg_1',
        buyerId: 'b1',
        farmerId: 'f1',
        offerPrice: 28,
        quantity: 100,
        status: NegotiationStatus.pending,
      );
      final buyerRepo = _FakeBuyerRepository()..negotiation = neg;

      await tester.pumpWidget(
        _wrapWithProviders(
          child: ProductDetailsScreen(product: product),
          authProvider: auth,
          orderProvider: OrderProvider(walletRepository: _FakeWalletRepository()),
          demandProvider: DemandProvider(buyerRepository: buyerRepo),
          negotiationProvider: NegotiationProvider(buyerRepository: buyerRepo),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Negotiate'), findsNothing);
      expect(find.text('Counter Offer'), findsNothing);
    });
  });
}
