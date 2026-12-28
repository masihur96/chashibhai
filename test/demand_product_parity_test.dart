import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/core/presentation/views/unified_marketplace_screen.dart';
import 'package:chashibhai/core/presentation/widgets/app_shimmer.dart';
import 'package:chashibhai/features/account/presentation/state/app_state_provider.dart';
import 'package:chashibhai/features/account/presentation/state/review_provider.dart';
import 'package:chashibhai/features/auth/presentation/state/auth_provider.dart';
import 'package:chashibhai/features/buyer/domain/repositories/buyer_repository.dart';
import 'package:chashibhai/features/buyer/presentation/state/demand_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/negotiation_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/product_provider.dart';
import 'package:chashibhai/features/buyer/presentation/views/directory_screen.dart';
import 'package:chashibhai/features/farmer/domain/repositories/farmer_repository.dart';
import 'package:chashibhai/features/farmer/presentation/views/demand_details_screen.dart';
import 'package:chashibhai/features/group/domain/repositories/group_repository.dart';
import 'package:chashibhai/features/group/presentation/state/group_provider.dart';
import 'package:chashibhai/features/notification/presentation/state/notification_provider.dart';
import 'package:chashibhai/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:chashibhai/features/wallet/presentation/state/order_provider.dart';

class _ParityBuyerRepo implements BuyerRepository {
  String? capturedProductName;
  double? capturedMinPrice;
  double? capturedMaxPrice;
  String? capturedTradeType;
  String? capturedStatus;

  final List<DemandOffer> offers;
  final List<Negotiation> negotiations;
  final List<DirectoryUser> directoryUsers;

  _ParityBuyerRepo({
    this.offers = const [],
    this.negotiations = const [],
    this.directoryUsers = const [],
  });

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
    capturedProductName = productName;
    capturedMinPrice = minPrice;
    capturedMaxPrice = maxPrice;
    capturedTradeType = tradeType;
    capturedStatus = status;
    return const [];
  }

  @override
  Future<DemandPost> getDemandById({
    required String demandId,
    String? token,
  }) async {
    return DemandPost(
      id: demandId,
      buyerId: 'buyer-1',
      productName: 'Fresh Red Onions',
      quantity: 500,
      callingPrice: 45,
      deliveryLocation: 'Karwan Bazar, Dhaka',
      expiryTime: DateTime.now().add(const Duration(days: 5)),
      status: DemandStatus.active,
      tradeType: TradeType.both,
      imageUrl: '',
      buyerName: 'Karim Traders',
      buyerDistrict: 'Dhaka',
      buyerPhone: '01700000000',
      offersCount: offers.length,
    );
  }

  @override
  Future<List<DemandOffer>> getDemandOffers({
    required String demandId,
    String? token,
  }) async {
    return offers;
  }

  @override
  Future<List<Negotiation>> getMyNegotiations({String? token}) async {
    return negotiations;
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
    return directoryUsers;
  }

  @override
  Future<List<Product>> getAvailableProducts({
    int page = 1,
    int limit = 20,
    String? category,
    String? search,
    String? token,
  }) async =>
      const [];

  @override
  Future<List<DemandPost>> getDemands({
    int? page,
    int? limit,
    String? tradeType,
    String? status,
    String? search,
    String? token,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubFarmerRepo implements FarmerRepository {
  @override
  Future<List<Product>> getMyProducts({
    int page = 1,
    int limit = 10,
    String? status,
    String? category,
    String? tradeType,
    double? minPrice,
    double? maxPrice,
    String? search,
    String? token,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubGroupRepo implements GroupRepository {
  @override
  Future<List<BuyingGroup>> getGroups({
    String? status,
    String? category,
    String? search,
    int page = 1,
    int limit = 20,
    String? token,
  }) async =>
      const [];

  @override
  Future<List<BuyingGroup>> getMyGroups({String? token}) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubWalletRepo implements WalletRepository {
  @override
  Future<WalletBalance> getBalance({String? token}) async =>
      const WalletBalance(
        availableBalance: 5000,
        reservedBalance: 0,
        lockedBalance: 0,
        totalBalance: 5000,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('fetchMyDemands does not send hardcoded Potato/price/tradeType filters by default', () async {
    final repo = _ParityBuyerRepo();
    final provider = DemandProvider(buyerRepository: repo);

    await provider.fetchMyDemands(token: 'test-token');

    expect(repo.capturedProductName, isNull);
    expect(repo.capturedMinPrice, isNull);
    expect(repo.capturedMaxPrice, isNull);
    expect(repo.capturedTradeType, isNull);
    expect(repo.capturedStatus, isNull);
  });

  test('NegotiationProvider.getDemandNegotiations filters negotiations by demandId', () async {
    final neg1 = Negotiation(
      id: 'n1',
      productId: '',
      demandId: 'd-target',
      buyerId: 'b1',
      farmerId: 'f1',
      status: NegotiationStatus.pending,
      offerPrice: 44,
      createdAt: DateTime(2026, 1, 1),
    );
    final neg2 = Negotiation(
      id: 'n2',
      productId: 'p1',
      demandId: null,
      buyerId: 'b1',
      farmerId: 'f2',
      status: NegotiationStatus.pending,
      offerPrice: 50,
      createdAt: DateTime(2026, 1, 2),
    );
    final repo = _ParityBuyerRepo(negotiations: [neg1, neg2]);
    final provider = NegotiationProvider(buyerRepository: repo);

    await provider.fetchMyNegotiations(token: 'tok');

    final matched = provider.getDemandNegotiations('d-target');
    expect(matched.length, 1);
    expect(matched.first.id, 'n1');
  });

  testWidgets('DemandDetailsScreen renders Product-parity Trading Options and actions for Farmer', (tester) async {
    final demand = DemandPost(
      id: 'd-100',
      buyerId: 'buyer-1',
      productName: 'Fresh Red Onions',
      quantity: 500,
      callingPrice: 45,
      deliveryLocation: 'Karwan Bazar, Dhaka',
      expiryTime: DateTime.now().add(const Duration(days: 5)),
      status: DemandStatus.active,
      tradeType: TradeType.both,
      imageUrl: '',
      buyerName: 'Karim Traders',
      buyerDistrict: 'Dhaka',
      offersCount: 2,
    );

    final repo = _ParityBuyerRepo();
    final demandProvider = DemandProvider(buyerRepository: repo);
    final negotiationProvider = NegotiationProvider(buyerRepository: repo);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => AppStateProvider()),
          ChangeNotifierProvider(create: (_) => ReviewProvider()),
          ChangeNotifierProvider<DemandProvider>.value(value: demandProvider),
          ChangeNotifierProvider<NegotiationProvider>.value(
            value: negotiationProvider,
          ),
          ChangeNotifierProvider(
            create: (_) => OrderProvider(walletRepository: _StubWalletRepo()),
          ),
        ],
        child: MaterialApp(
          home: DemandDetailsScreen(demand: demand),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Fresh Red Onions'), findsOneWidget);
    expect(find.text('Trading Options'), findsOneWidget);
    expect(find.text('Buyer Information'), findsOneWidget);
    expect(find.text('Negotiate'), findsOneWidget);
    expect(find.text('Offer to Supply'), findsOneWidget);
  });

  testWidgets('DirectoryScreen renders verified farmers from API', (tester) async {
    final repo = _ParityBuyerRepo(
      directoryUsers: const [
        DirectoryUser(
          id: 'f1',
          name: 'Rahim Agro Farm',
          phone: '01711111111',
          role: UserRole.farmer,
          rating: 4.8,
          isVerified: true,
          district: 'Bogura',
        ),
      ],
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => ReviewProvider()),
          ChangeNotifierProvider(
            create: (_) => DemandProvider(buyerRepository: repo),
          ),
        ],
        child: const MaterialApp(
          home: DirectoryScreen(showBuyers: false),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Verified Farmers'), findsOneWidget);
    expect(find.text('Rahim Agro Farm'), findsOneWidget);
    expect(find.text('Bogura'), findsOneWidget);
  });

  testWidgets('UnifiedMarketplaceScreen hides Quick Hub & Profile nav tab for guest and updates center FAB by role', (tester) async {
    Future<void> pumpMarketplace(AuthProvider authProvider) async {
      final buyerRepo = _ParityBuyerRepo();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider(create: (_) => AppStateProvider()),
            ChangeNotifierProvider(create: (_) => ReviewProvider()),
            ChangeNotifierProvider(
              create: (_) => ProductProvider(
                farmerRepository: _StubFarmerRepo(),
                buyerRepository: buyerRepo,
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => DemandProvider(buyerRepository: buyerRepo),
            ),
            ChangeNotifierProvider(
              create: (_) => NegotiationProvider(buyerRepository: buyerRepo),
            ),
            ChangeNotifierProvider(
              create: (_) => GroupProvider(groupRepository: _StubGroupRepo()),
            ),
            ChangeNotifierProvider(
              create: (_) => OrderProvider(walletRepository: _StubWalletRepo()),
            ),
            ChangeNotifierProvider(create: (_) => NotificationProvider()),
          ],
          child: const MaterialApp(home: UnifiedMarketplaceScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    // 1. Guest state: no Profile in bottom nav, no Quick Hub shortcuts, Login FAB in center
    final guestAuth = AuthProvider();
    await pumpMarketplace(guestAuth);
    expect(find.text('Profile'), findsNothing);
    expect(find.text('My Demands'), findsNothing);
    expect(find.text('My Bids'), findsNothing);
    expect(find.byIcon(Icons.login_rounded), findsWidgets);

    // 2. Buyer state: Quick Hub visible, Add Demand icon (post_add_rounded) in center FAB
    final buyerAuth = AuthProvider()
      ..setCurrentUser(
        AppUser(
          id: 'b1',
          name: 'Buyer One',
          role: UserRole.buyer,
          phone: '01700000001',
        ),
      );
    await pumpMarketplace(buyerAuth);
    expect(find.text('My Demands'), findsOneWidget);
    expect(find.byIcon(Icons.post_add_rounded), findsOneWidget);

    // 3. Farmer state: Quick Hub visible, Add Product icon (add_box_rounded) in center FAB
    final farmerAuth = AuthProvider()
      ..setCurrentUser(
        AppUser(
          id: 'f1',
          name: 'Farmer One',
          role: UserRole.farmer,
          phone: '01700000002',
        ),
      );
    await pumpMarketplace(farmerAuth);
    expect(find.byIcon(Icons.add_box_rounded), findsOneWidget);
  });

  testWidgets('All layout-matched shimmer loaders render cleanly without overflow', (tester) async {
    final shimmers = <Widget>[
      const ProductGridShimmer(itemCount: 4, shrinkWrap: true),
      const ProductGridShimmer(itemCount: 4, shrinkWrap: true, showBidButton: true),
      const DemandHorizontalShimmer(itemCount: 2),
      const GroupHorizontalShimmer(itemCount: 2),
      const BidListShimmer(itemCount: 2),
      const NegotiationListShimmer(itemCount: 2),
      const TransactionListShimmer(itemCount: 2),
      const EscrowListShimmer(itemCount: 2),
      const DetailPageShimmer(),
    ];

    for (final widget in shimmers) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: widget),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(AppShimmer), findsWidgets);
    }

    for (final fullList in const <Widget>[
      DemandListShimmer(itemCount: 2),
      OrderListShimmer(itemCount: 2),
      DemandOffersShimmer(),
      DirectoryListShimmer(itemCount: 3),
      NotificationListShimmer(itemCount: 3),
    ]) {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: fullList)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(AppShimmer), findsWidgets);
    }
  });
}
