import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/core/presentation/widgets/product_image_view.dart';
import 'package:chashibhai/core/presentation/widgets/reviews_list_sheet.dart';
import 'package:chashibhai/features/account/presentation/state/review_provider.dart';
import 'package:chashibhai/features/auth/presentation/state/auth_provider.dart';
import 'package:chashibhai/features/buyer/domain/repositories/buyer_repository.dart';
import 'package:chashibhai/features/buyer/presentation/state/demand_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/product_provider.dart';
import 'package:chashibhai/features/buyer/presentation/views/product_details.dart';
import 'package:chashibhai/features/farmer/domain/repositories/farmer_repository.dart';
import 'package:chashibhai/features/order/domain/repositories/review_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeFarmerRepository extends Fake implements FarmerRepository {
  Product? productByIdResult;
  String? lastFetchedId;

  @override
  Future<Product> getProductById({required String id, String? token}) async {
    lastFetchedId = id;
    return productByIdResult!;
  }
}

class _FakeBuyerRepository extends Fake implements BuyerRepository {
  @override
  Future<List<Bid>> getBidsByProductId({
    required String productId,
    String? token,
  }) async => [];
}

class _FakeReviewRepository extends Fake implements ReviewRepository {
  final List<Review> userReviews;
  bool getReviewsByOrderCalled = false;
  String? lastFetchedUserId;

  _FakeReviewRepository({this.userReviews = const []});

  @override
  Future<List<Review>> getReviewsByUser({
    required String userId,
    String? token,
  }) async {
    lastFetchedUserId = userId;
    return userReviews;
  }

  @override
  Future<List<Review>> getReviewsByOrder({
    required String orderId,
    String? token,
  }) async {
    getReviewsByOrderCalled = true;
    return [];
  }
}

void main() {
  const sampleAvatarUrl =
      'https://nimydnehbwyorkpefbgr.supabase.co/storage/v1/object/public/product-images/products/3aafad88-7518-407a-96a2-e27b7bab8b25-1795876682899.webp';
  const sampleProductImageUrl =
      'https://nimydnehbwyorkpefbgr.supabase.co/storage/v1/object/public/product-images/products/275e6dff-a416-4126-92db-e8eba8e6331b-1796888100962.png';

  Map<String, dynamic> buildSampleApiPayload({dynamic rating = 0}) => {
    'success': true,
    'data': {
      'id': '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
      'farmerId': '07c84d99-67d9-4ea3-8c4b-946779870cf2',
      'productName': 'Shalgom',
      'quantity': 300,
      'unit': 'KG',
      'minimumPrice': 35,
      'tradeType': 'negotiation',
      'category': 'vegetables',
      'status': 'active',
      'startTime': '2026-12-10T02:00:00+00:00',
      'endTime': '2026-12-23T14:00:00+00:00',
      'imageUrl': sampleProductImageUrl,
      'image_url': sampleProductImageUrl,
      'imageUrls': [sampleProductImageUrl],
      'image_urls': [sampleProductImageUrl],
      'createdAt': '2026-12-10T07:35:03.405101+00:00',
      'farmer': {
        'id': '07c84d99-67d9-4ea3-8c4b-946779870cf2',
        'name': 'Karim kaka',
        'phone': '+8801407070312',
        'rating': rating,
        'avatarUrl': sampleAvatarUrl,
        'district': 'Bogura',
      },
    },
  };

  group('Product farmer info parsing & ProductDetailsScreen UI', () {
    test('Product.fromJson parses nested farmer fields including zero rating', () {
      final data =
          buildSampleApiPayload(rating: 0)['data'] as Map<String, dynamic>;
      final product = Product.fromJson(data);

      expect(product.id, '0d35b4ed-4f94-435e-afab-f0e45ac2866e');
      expect(product.farmerId, '07c84d99-67d9-4ea3-8c4b-946779870cf2');
      expect(product.productName, 'Shalgom');
      expect(product.tradeType, TradeType.negotiation);
      expect(product.farmerName, 'Karim kaka');
      expect(product.farmerPhone, '+8801407070312');
      expect(product.farmerRating, 0.0);
      expect(product.farmerAvatarUrl, sampleAvatarUrl);
      expect(product.farmerDistrict, 'Bogura');

      final roundTripped = Product.fromJson(product.toJson());
      expect(roundTripped.farmerName, 'Karim kaka');
      expect(roundTripped.farmerPhone, '+8801407070312');
      expect(roundTripped.farmerRating, 0.0);
      expect(roundTripped.farmerAvatarUrl, sampleAvatarUrl);
      expect(roundTripped.farmerDistrict, 'Bogura');
    });

    testWidgets(
      'ProductDetailsScreen displays farmer name, district, phone, avatar and rating',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final data =
            buildSampleApiPayload(rating: 0)['data'] as Map<String, dynamic>;
        final product = Product.fromJson(data);

        final fakeFarmerRepo = _FakeFarmerRepository();
        final fakeBuyerRepo = _FakeBuyerRepository();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => AuthProvider()),
              ChangeNotifierProvider(
                create: (_) => DemandProvider(buyerRepository: fakeBuyerRepo),
              ),
              ChangeNotifierProvider(
                create: (_) => ProductProvider(
                  farmerRepository: fakeFarmerRepo,
                  buyerRepository: fakeBuyerRepo,
                ),
              ),
              ChangeNotifierProvider(create: (_) => ReviewProvider()),
            ],
            child: MaterialApp(home: ProductDetailsScreen(product: product)),
          ),
        );

        await tester.pump();

        expect(find.text('Farmer Information'), findsOneWidget);
        expect(find.text('Karim kaka'), findsOneWidget);
        expect(find.text('Bogura'), findsOneWidget);
        expect(find.text('+8801407070312'), findsOneWidget);
        expect(find.text('0.0'), findsOneWidget);
        expect(find.text('0.0 • No reviews yet'), findsOneWidget);

        final avatarView = tester.widgetList<ProductImageView>(
          find.byType(ProductImageView),
        );
        expect(
          avatarView.any((w) => w.imageUrl == sampleAvatarUrl),
          isTrue,
        );
      },
    );

    testWidgets(
      'ProductDetailsScreen displays server non-zero farmer rating and fetches missing farmer details by id',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final initialProduct = Product(
          id: '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
          farmerId: '07c84d99-67d9-4ea3-8c4b-946779870cf2',
          productName: 'Shalgom',
          imageUrl: sampleProductImageUrl,
          quantity: 300,
          minimumPrice: 35,
          tradeType: TradeType.negotiation,
          startTime: DateTime(2026, 12, 10),
          endTime: DateTime(2026, 12, 23),
          category: 'vegetables',
        );

        final hydratedProduct = Product.fromJson(
          buildSampleApiPayload(rating: 4.8)['data'] as Map<String, dynamic>,
        );

        final fakeFarmerRepo = _FakeFarmerRepository()
          ..productByIdResult = hydratedProduct;
        final fakeBuyerRepo = _FakeBuyerRepository();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => AuthProvider()),
              ChangeNotifierProvider(
                create: (_) => DemandProvider(buyerRepository: fakeBuyerRepo),
              ),
              ChangeNotifierProvider(
                create: (_) => ProductProvider(
                  farmerRepository: fakeFarmerRepo,
                  buyerRepository: fakeBuyerRepo,
                ),
              ),
              ChangeNotifierProvider(create: (_) => ReviewProvider()),
            ],
            child: MaterialApp(
              home: ProductDetailsScreen(product: initialProduct),
            ),
          ),
        );

        await tester.pump();
        await tester.pump();

        expect(
          fakeFarmerRepo.lastFetchedId,
          '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
        );
        expect(find.text('Karim kaka'), findsOneWidget);
        expect(find.text('Bogura'), findsOneWidget);
        expect(find.text('+8801407070312'), findsOneWidget);
        expect(find.text('4.8'), findsOneWidget);
        expect(find.text('4.8 • Farmer rating'), findsOneWidget);
      },
    );

    testWidgets(
      'ProductDetailsScreen uses ReviewProvider reviews count & average when available',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final product = Product.fromJson(
          buildSampleApiPayload(rating: 0)['data'] as Map<String, dynamic>,
        );

        final fakeReviewRepo = _FakeReviewRepository(
          userReviews: [
            Review(
              id: 'r1',
              orderId: 'o1',
              reviewerId: 'b1',
              revieweeId: '07c84d99-67d9-4ea3-8c4b-946779870cf2',
              rating: 5,
              comment: 'Fresh produce',
              createdAt: DateTime(2026, 12, 9),
            ),
            Review(
              id: 'r2',
              orderId: 'o2',
              reviewerId: 'b2',
              revieweeId: '07c84d99-67d9-4ea3-8c4b-946779870cf2',
              rating: 4,
              comment: 'Good quality',
              createdAt: DateTime(2026, 12, 10),
            ),
          ],
        );
        final reviewProvider = ReviewProvider(repository: fakeReviewRepo);
        await reviewProvider.fetchReviewsForUser(product.farmerId);

        final fakeFarmerRepo = _FakeFarmerRepository();
        final fakeBuyerRepo = _FakeBuyerRepository();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => AuthProvider()),
              ChangeNotifierProvider(
                create: (_) => DemandProvider(buyerRepository: fakeBuyerRepo),
              ),
              ChangeNotifierProvider(
                create: (_) => ProductProvider(
                  farmerRepository: fakeFarmerRepo,
                  buyerRepository: fakeBuyerRepo,
                ),
              ),
              ChangeNotifierProvider<ReviewProvider>.value(
                value: reviewProvider,
              ),
            ],
            child: MaterialApp(home: ProductDetailsScreen(product: product)),
          ),
        );

        await tester.pump();

        expect(find.text('Karim kaka'), findsOneWidget);
        expect(find.text('4.5'), findsOneWidget);
        expect(find.text('4.5 (2 reviews)'), findsOneWidget);
      },
    );

    testWidgets(
      'ReviewsListSheet with only userId fetches user reviews without calling order reviews endpoint',
      (tester) async {
        final fakeReviewRepo = _FakeReviewRepository(
          userReviews: [
            Review(
              id: 'r1',
              orderId: 'order-123',
              reviewerId: 'u1',
              revieweeId: '07c84d99-67d9-4ea3-8c4b-946779870cf2',
              rating: 5,
              comment: 'Excellent shalgom quality!',
              createdAt: DateTime(2026, 12, 10),
            ),
          ],
        );
        final reviewProvider = ReviewProvider(repository: fakeReviewRepo);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => AuthProvider()),
              ChangeNotifierProvider<ReviewProvider>.value(
                value: reviewProvider,
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: ReviewsListSheet(
                  userId: '07c84d99-67d9-4ea3-8c4b-946779870cf2',
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(fakeReviewRepo.getReviewsByOrderCalled, isFalse);
        expect(
          fakeReviewRepo.lastFetchedUserId,
          '07c84d99-67d9-4ea3-8c4b-946779870cf2',
        );
        expect(
          find.text('/api/v1/reviews/user/07c84d99-67d9-4ea3-8c4b-946779870cf2'),
          findsOneWidget,
        );
        expect(find.text('Verified Trade Reviews'), findsOneWidget);
        expect(find.text('Excellent shalgom quality!'), findsOneWidget);
      },
    );
  });
}
