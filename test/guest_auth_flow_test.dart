import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:chashibhai/core/models/mock_data.dart';
import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/core/services/upload_service.dart';
import 'package:chashibhai/features/account/presentation/state/app_state_provider.dart';
import 'package:chashibhai/features/account/presentation/state/review_provider.dart';
import 'package:chashibhai/features/auth/presentation/state/auth_provider.dart';
import 'package:chashibhai/features/auth/presentation/widgets/auth_dialog.dart';
import 'package:chashibhai/features/buyer/data/models/create_bid_request_model.dart';
import 'package:chashibhai/features/buyer/data/models/create_demand_offer_request_model.dart';
import 'package:chashibhai/features/buyer/data/models/create_demand_request_model.dart';
import 'package:chashibhai/features/buyer/data/models/create_negotiation_request_model.dart';
import 'package:chashibhai/features/buyer/data/models/update_demand_request_model.dart';
import 'package:chashibhai/features/buyer/domain/repositories/buyer_repository.dart';
import 'package:chashibhai/features/buyer/presentation/state/demand_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/negotiation_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/product_provider.dart';
import 'package:chashibhai/features/buyer/presentation/views/buyer_home.dart';
import 'package:chashibhai/features/buyer/presentation/views/post_demand_screen.dart';
import 'package:chashibhai/features/buyer/presentation/views/product_details.dart';
import 'package:chashibhai/features/farmer/data/models/create_product_request_model.dart';
import 'package:chashibhai/features/farmer/data/models/update_product_request_model.dart';
import 'package:chashibhai/features/farmer/domain/repositories/farmer_repository.dart';
import 'package:chashibhai/features/farmer/presentation/views/add_product_screen.dart';
import 'package:chashibhai/features/farmer/presentation/views/demand_details_screen.dart';
import 'package:chashibhai/features/farmer/presentation/views/farmer_dashboard.dart';
import 'package:chashibhai/features/farmer/presentation/views/product_detail_screen.dart';
import 'package:chashibhai/features/group/presentation/state/group_provider.dart';
import 'package:chashibhai/features/notification/presentation/state/notification_provider.dart';
import 'package:chashibhai/features/wallet/presentation/state/order_provider.dart';
import 'package:chashibhai/main.dart';

class _TestBuyerRepo implements BuyerRepository {
  @override
  Future<List<DemandPost>> getDemands({
    int? page,
    int? limit,
    String? tradeType,
    String? status,
    String? search,
    String? token,
  }) async =>
      MockData.demoDemands;

  @override
  Future<List<Product>> getAvailableProducts({
    int page = 1,
    int limit = 20,
    String? category,
    String? search,
    String? token,
  }) async =>
      MockData.demoProducts;

  @override
  Future<Product?> getProductById({required String id, String? token}) async =>
      MockData.demoProducts.firstWhere(
        (p) => p.id == id,
        orElse: () => MockData.demoProducts.first,
      );

  @override
  Future<List<Bid>> getBidsByProductId({
    required String productId,
    String? token,
  }) async =>
      MockData.demoBids.where((b) => b.productId == productId).toList();

  @override
  Future<AcceptDemandOfferResult> acceptDemandOffer({
    required String demandId,
    required String offerId,
    String? token,
  }) async =>
      throw UnimplementedError();

  @override
  Future<Bid> createBid({
    required CreateBidRequestModel request,
    String? token,
  }) async =>
      throw UnimplementedError();

  @override
  Future<DemandPost> createDemand({
    required CreateDemandRequestModel request,
    String? token,
  }) async =>
      throw UnimplementedError();

  @override
  Future<bool> deleteDemand({required String demandId, String? token}) async =>
      true;

  @override
  Future<DemandPost> getDemandById({
    required String demandId,
    String? token,
  }) async =>
      MockData.demoDemands.first;

  @override
  Future<List<DemandOffer>> getDemandOffers({
    required String demandId,
    String? token,
  }) async =>
      [];

  @override
  Future<List<Bid>> getMyBids({String? token}) async => [];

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
  }) async =>
      [];

  @override
  Future<List<Negotiation>> getMyNegotiations({String? token}) async => [];

  @override
  Future<List<Negotiation>> getNegotiationsByProductId({
    required String productId,
    String? token,
  }) async =>
      [];

  @override
  Future<Negotiation> createNegotiation({
    required CreateNegotiationRequestModel request,
    String? token,
  }) async =>
      throw UnimplementedError();

  @override
  Future<Negotiation> getNegotiationById({
    required String negotiationId,
    String? token,
  }) async =>
      throw UnimplementedError();

  @override
  Future<Negotiation> submitNegotiationOffer({
    required String negotiationId,
    required double amount,
    double? quantity,
    String? note,
    String? token,
  }) async =>
      throw UnimplementedError();

  @override
  Future<Negotiation> acceptNegotiation({
    required String negotiationId,
    String? token,
  }) async =>
      throw UnimplementedError();

  @override
  Future<Negotiation> rejectNegotiation({
    required String negotiationId,
    String? token,
  }) async =>
      throw UnimplementedError();

  @override
  Future<DemandOffer> submitDemandOffer({
    required String demandId,
    required CreateDemandOfferRequestModel request,
    String? token,
  }) async =>
      throw UnimplementedError();

  @override
  Future<DemandPost> updateDemand({
    required String demandId,
    required UpdateDemandRequestModel request,
    String? token,
  }) async =>
      throw UnimplementedError();

  @override
  Future<List<String>> uploadImages({
    required List<UploadFileItem> files,
    String? token,
  }) async =>
      [];
}

class _TestFarmerRepo implements FarmerRepository {
  @override
  Future<Product> addProduct({
    required CreateProductRequestModel request,
    String? token,
  }) async =>
      throw UnimplementedError();

  @override
  Future<bool> deleteProduct({required String id, String? token}) async => true;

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
      MockData.demoProducts;

  @override
  Future<Product> getProductById({required String id, String? token}) async =>
      MockData.demoProducts.firstWhere(
        (p) => p.id == id,
        orElse: () => MockData.demoProducts.first,
      );

  @override
  Future<Product> updateProduct({
    required String id,
    required UpdateProductRequestModel request,
    String? token,
  }) async =>
      throw UnimplementedError();

  @override
  Future<List<String>> uploadImages({
    required List<UploadFileItem> files,
    String? token,
  }) async =>
      [];
}

Widget _wrapWithProviders({
  required Widget child,
  AuthProvider? authProvider,
}) {
  final buyerRepo = _TestBuyerRepo();
  final farmerRepo = _TestFarmerRepo();

  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(
        value: authProvider ?? AuthProvider(),
      ),
      ChangeNotifierProvider<ProductProvider>(
        create: (_) => ProductProvider(
          buyerRepository: buyerRepo,
          farmerRepository: farmerRepo,
        ),
      ),
      ChangeNotifierProvider<DemandProvider>(
        create: (_) => DemandProvider(buyerRepository: buyerRepo),
      ),
      ChangeNotifierProvider<GroupProvider>(create: (_) => GroupProvider()),
      ChangeNotifierProvider<OrderProvider>(create: (_) => OrderProvider()),
      ChangeNotifierProvider<AppStateProvider>(
        create: (_) => AppStateProvider(),
      ),
      ChangeNotifierProvider<ReviewProvider>(create: (_) => ReviewProvider()),
      ChangeNotifierProvider<NegotiationProvider>(
        create: (_) => NegotiationProvider(),
      ),
      ChangeNotifierProvider<NotificationProvider>(
        create: (_) => NotificationProvider(),
      ),
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  testWidgets(
    'Initial AuthWrapper opens Buyer & Seller marketplace without AuthDialog',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrapWithProviders(child: const AuthWrapper()));
      await tester.pumpAndSettle();

      // Should NOT start with AuthDialog open
      expect(find.byType(AuthDialog), findsNothing);
      // Should start on BuyerHomeScreen inside RoleWrapper
      expect(find.byType(BuyerHomeScreen), findsOneWidget);
      // Buyer & Seller switcher should be visible
      expect(find.text('Buyer'), findsWidgets);
      expect(find.text('Seller'), findsWidgets);
      // Demands and Products should be displayed in detail
      expect(find.text('Buyer Demands'), findsOneWidget);
      expect(find.text('Potatoes (Diamant)'), findsOneWidget);
      expect(find.text('Fresh Diamond Potatoes'), findsWidgets);
    },
  );

  testWidgets(
    'Switching to Seller UI shows Seller products and Buyer demands without auth',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrapWithProviders(child: const AuthWrapper()));
      await tester.pumpAndSettle();

      // Switch to Seller UI
      await tester.tap(find.text('Seller').first);
      await tester.pumpAndSettle();

      expect(find.byType(FarmerDashboard), findsOneWidget);
      expect(find.text('Seller Products'), findsOneWidget);
      expect(find.text('Buyer Demands'), findsOneWidget);
      expect(find.text('Fresh Diamond Potatoes'), findsWidgets);
      expect(find.text('Potatoes (Diamant)'), findsWidgets);
    },
  );

  testWidgets(
    'Guest can view product and demand details without login, and actions prompt Login/Register',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrapWithProviders(child: const AuthWrapper()));
      await tester.pumpAndSettle();

      // 1. Tapping Call Price (Demand) as guest prompts Login or Register Required
      await tester.tap(find.text('Call Price (Demand)'));
      await tester.pumpAndSettle();
      expect(find.text('Login or Register Required'), findsOneWidget);
      expect(find.byType(PostDemandScreen), findsNothing);

      // Dismiss prompt
      await tester.tap(find.text('Continue Browsing'));
      await tester.pumpAndSettle();

      // 2. Tapping Quick Bid as guest prompts Login or Register Required
      await tester.tap(find.text('Quick Bid ৳55'));
      await tester.pumpAndSettle();
      expect(find.text('Login or Register Required'), findsOneWidget);

      // Dismiss prompt
      await tester.tap(find.text('Continue Browsing'));
      await tester.pumpAndSettle();

      // 3. Tapping a product opens ProductDetailsScreen without login
      await tester.tap(find.text('Fresh Diamond Potatoes').first);
      await tester.pumpAndSettle();
      expect(find.byType(ProductDetailsScreen), findsOneWidget);
      expect(find.text('Base / Minimum Price'), findsOneWidget);

      // Tapping Place Bid inside details opens AuthDialog directly
      await tester.tap(find.text('Place Bid'));
      await tester.pumpAndSettle();
      expect(find.byType(AuthDialog), findsOneWidget);
      expect(find.text('Login or Register Required'), findsOneWidget);

      // Use Buyer dev shortcut inside AuthDialog to log in and return to ProductDetailsScreen
      await tester.tap(
        find.descendant(of: find.byType(AuthDialog), matching: find.text('Buyer')),
      );
      await tester.pumpAndSettle();

      // Now Bid modal opens automatically after returning authenticated as Buyer!
      expect(find.text('Place Your Bid'), findsOneWidget);
    },
  );

  testWidgets(
    'Seller actions prompt Login/Register for guest and allow authenticated Seller',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authProvider = AuthProvider();
      await tester.pumpWidget(
        _wrapWithProviders(
          authProvider: authProvider,
          child: const FarmerDashboard(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Tapping Add Product as guest prompts Login or Register Required
      await tester.tap(find.text('Add Product'));
      await tester.pumpAndSettle();
      expect(find.text('Login or Register Required'), findsOneWidget);
      expect(find.byType(AddProductScreen), findsNothing);

      // Dismiss prompt
      await tester.tap(find.text('Continue Browsing'));
      await tester.pumpAndSettle();

      // 2. Open DemandDetailsScreen as guest -> details & Offer to Supply visible
      final demandFinder = find.text('Potatoes (Diamant)').first;
      await tester.ensureVisible(demandFinder);
      await tester.pumpAndSettle();
      await tester.tap(demandFinder);
      await tester.pumpAndSettle();
      expect(find.byType(DemandDetailsScreen), findsOneWidget);
      expect(find.text('Offer to Supply'), findsOneWidget);

      // Tapping Offer to Supply as guest prompts Login or Register Required
      await tester.tap(find.text('Offer to Supply'));
      await tester.pumpAndSettle();
      expect(find.text('Login or Register Required'), findsOneWidget);
      await tester.tap(find.text('Continue Browsing'));
      await tester.pumpAndSettle();

      // Pop back to FarmerDashboard
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      // 3. Open ProductDetailScreen as guest -> Edit Listing prompts auth
      final prodFinder = find.text('Fresh Diamond Potatoes').first;
      await tester.ensureVisible(prodFinder);
      await tester.pumpAndSettle();
      await tester.tap(prodFinder);
      await tester.pumpAndSettle();
      expect(find.byType(ProductDetailScreen), findsOneWidget);

      await tester.tap(find.text('Edit Listing'));
      await tester.pumpAndSettle();
      expect(find.text('Login or Register Required'), findsOneWidget);
    },
  );

  testWidgets(
    'Authenticated Buyer trying Seller action is prompted for Seller account',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authProvider = AuthProvider()
        ..setCurrentUser(MockData.currentUser) // Role: UserRole.buyer
        ..setBrowseRole(UserRole.farmer);

      await tester.pumpWidget(
        _wrapWithProviders(
          authProvider: authProvider,
          child: const RoleWrapper(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FarmerDashboard), findsOneWidget);

      // Buyer tries to Add Product in Seller UI -> prompted for Seller account
      await tester.tap(find.text('Add Product'));
      await tester.pumpAndSettle();
      expect(find.text('Seller (Farmer) Account Required'), findsOneWidget);
    },
  );
}
