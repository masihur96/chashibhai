import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/features/account/presentation/state/review_provider.dart';
import 'package:chashibhai/features/auth/presentation/state/auth_provider.dart';
import 'package:chashibhai/features/buyer/data/datasources/buyer_remote_data_source.dart';
import 'package:chashibhai/features/buyer/data/models/create_negotiation_request_model.dart';
import 'package:chashibhai/features/buyer/domain/repositories/buyer_repository.dart';
import 'package:chashibhai/features/buyer/domain/usecases/get_my_negotiations_usecase.dart';
import 'package:chashibhai/features/buyer/presentation/state/demand_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/negotiation_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/product_provider.dart';
import 'package:chashibhai/features/buyer/presentation/views/negotiation_details_screen.dart';
import 'package:chashibhai/features/buyer/presentation/views/negotiations_list_screen.dart';
import 'package:chashibhai/features/buyer/presentation/views/product_details.dart';
import 'package:chashibhai/features/farmer/domain/repositories/farmer_repository.dart';
import 'package:chashibhai/features/wallet/presentation/state/order_provider.dart';
import 'package:chashibhai/features/wallet/presentation/views/deposit_screen.dart';
import 'package:chashibhai/features/wallet/presentation/views/wallet_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _MockNegotiationHttpHeaders implements HttpHeaders {
  final Map<String, String> storage;
  _MockNegotiationHttpHeaders(this.storage);

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    storage[name.toLowerCase()] = value.toString();
  }

  @override
  int contentLength = 0;

  Encoding encoding = utf8;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockNegotiationHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final String responseBody;

  _MockNegotiationHttpClientResponse(this.statusCode, this.responseBody);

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

  Encoding encoding = utf8;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockNegotiationHttpClientRequest implements HttpClientRequest {
  final _MockNegotiationHttpClient parent;

  _MockNegotiationHttpClientRequest(this.parent);

  @override
  HttpHeaders get headers => _MockNegotiationHttpHeaders(parent.lastHeaders);

  @override
  void add(List<int> data) {
    parent.lastBody = utf8.decode(data, allowMalformed: true);
  }

  @override
  void write(Object? obj) {
    if (obj != null) {
      parent.lastBody = obj.toString();
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    return _MockNegotiationHttpClientResponse(
      parent.statusCodeToReturn,
      parent.responseBodyToReturn,
    );
  }

  @override
  int contentLength = 0;

  @override
  Encoding encoding = utf8;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockNegotiationHttpClient implements HttpClient {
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
      return Future.value(_MockNegotiationHttpClientRequest(this));
    }
    if (invocation.memberName == #getUrl) {
      lastMethod = 'GET';
      lastUri = invocation.positionalArguments[0] as Uri;
      lastBody = null;
      lastHeaders.clear();
      return Future.value(_MockNegotiationHttpClientRequest(this));
    }
    return super.noSuchMethod(invocation);
  }
}

class TestNegotiationsMockRepository extends Fake implements BuyerRepository {
  String? lastToken;
  CreateNegotiationRequestModel? lastCreateRequest;
  String? lastDetailId;
  String? lastProductNegotiationsId;
  String? lastOfferNegotiationId;
  double? lastOfferAmount;
  double? lastOfferQuantity;
  String? lastOfferNote;
  String? lastAcceptedId;
  String? lastRejectedId;
  Exception? acceptErrorToThrow;

  final List<Negotiation> mockList = [
    Negotiation(
      id: 'neg_test_01',
      productId: 'p3',
      productName: 'Vine Ripened Tomatoes',
      productImageUrl: 'assets/images/tomato.png',
      farmerId: 'f1',
      farmerName: 'Farmer Abdul',
      buyerId: '395e2439-099f-41da-a739-019f5a08e504',
      buyerName: 'Masihur Rahman',
      offerPrice: 72.0,
      initialAmount: 72.0,
      counterPrice: 75.0,
      status: NegotiationStatus.countered,
      message: 'Can we settle on ৳72 for 150 KG?',
      offers: [
        NegotiationOffer(
          id: 'off_1',
          negotiationId: 'neg_test_01',
          senderId: 'f1',
          senderName: 'Farmer Abdul',
          senderRole: 'farmer',
          amount: 75.0,
          note: 'Can do 75 BDT/kg.',
          createdAt: DateTime(2026, 12, 10, 10, 0),
        ),
      ],
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    Negotiation(
      id: 'neg_test_02',
      productId: 'p1',
      productName: 'Organic Potatoes',
      productImageUrl: 'assets/images/potato.png',
      farmerId: 'f1',
      farmerName: 'Farmer Abdul',
      buyerId: '395e2439-099f-41da-a739-019f5a08e504',
      buyerName: 'Masihur Rahman',
      offerPrice: 32.0,
      counterPrice: 32.0,
      status: NegotiationStatus.accepted,
      message: 'Deal confirmed at ৳32/KG.',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
  ];

  @override
  Future<List<Negotiation>> getMyNegotiations({String? token}) async {
    lastToken = token;
    return mockList;
  }

  @override
  Future<Negotiation> createNegotiation({
    required CreateNegotiationRequestModel request,
    String? token,
  }) async {
    lastCreateRequest = request;
    lastToken = token;
    return Negotiation(
      id: 'neg_created_01',
      productId: request.productId ?? '',
      demandId: request.demandId,
      buyerId: request.buyerId ?? 'buyer_1',
      farmerId: request.farmerId ?? 'farmer_1',
      status: NegotiationStatus.pending,
      offerPrice: request.amount,
      initialAmount: request.amount,
      productName: 'Shalgom',
      farmerName: 'Karim kaka',
      message: request.note,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<Negotiation> getNegotiationById({
    required String negotiationId,
    String? token,
  }) async {
    lastDetailId = negotiationId;
    lastToken = token;
    return mockList.firstWhere(
      (n) => n.id == negotiationId,
      orElse: () => mockList.first,
    );
  }

  @override
  Future<Negotiation> submitNegotiationOffer({
    required String negotiationId,
    required double amount,
    double? quantity,
    String? note,
    String? token,
  }) async {
    lastOfferNegotiationId = negotiationId;
    lastOfferAmount = amount;
    lastOfferQuantity = quantity;
    lastOfferNote = note;
    lastToken = token;
    final current = mockList.firstWhere(
      (n) => n.id == negotiationId,
      orElse: () => mockList.first,
    );
    return current.copyWith(
      status: NegotiationStatus.countered,
      counterPrice: amount,
      quantity: quantity ?? current.quantity,
      message: note ?? current.message,
      offers: [
        ...current.offers,
        NegotiationOffer(
          id: 'off_new',
          negotiationId: negotiationId,
          senderId: current.buyerId,
          senderName: 'Buyer',
          senderRole: 'buyer',
          amount: amount,
          quantity: quantity,
          note: note,
          createdAt: DateTime.now(),
        ),
      ],
    );
  }

  @override
  Future<Negotiation> acceptNegotiation({
    required String negotiationId,
    String? token,
  }) async {
    lastAcceptedId = negotiationId;
    lastToken = token;
    if (acceptErrorToThrow != null) {
      throw acceptErrorToThrow!;
    }
    final current = mockList.firstWhere(
      (n) => n.id == negotiationId,
      orElse: () => mockList.first,
    );
    return current.copyWith(status: NegotiationStatus.accepted);
  }

  @override
  Future<Negotiation> rejectNegotiation({
    required String negotiationId,
    String? token,
  }) async {
    lastRejectedId = negotiationId;
    lastToken = token;
    final current = mockList.firstWhere(
      (n) => n.id == negotiationId,
      orElse: () => mockList.first,
    );
    return current.copyWith(status: NegotiationStatus.rejected);
  }

  @override
  Future<List<Negotiation>> getNegotiationsByProductId({
    required String productId,
    String? token,
  }) async {
    lastProductNegotiationsId = productId;
    lastToken = token;
    return mockList.where((n) => n.productId == productId).toList();
  }

  @override
  Future<List<Bid>> getBidsByProductId({
    required String productId,
    String? token,
  }) async => [];
}

class _FakeFarmerRepo extends Fake implements FarmerRepository {}

class _FakeFarmerAuthProvider extends AuthProvider {
  @override
  bool get isAuthenticated => true;

  @override
  UserRole get userRole => UserRole.farmer;

  @override
  String? get token => 'test_token';

  @override
  AppUser? get currentUser => AppUser(
    id: 'f1',
    name: 'Farmer Abdul',
    phone: '8801407070312',
    role: UserRole.farmer,
    walletBalance: 0.0,
  );
}

class _FakeBuyerAuthProvider extends AuthProvider {
  final double balance;

  _FakeBuyerAuthProvider({this.balance = 50000.0});

  @override
  bool get isAuthenticated => true;

  @override
  UserRole get userRole => UserRole.buyer;

  @override
  double get walletBalance => balance;

  @override
  String? get token => 'test_token';

  @override
  AppUser? get currentUser => AppUser(
    id: 'a149b5fa-14f7-4180-a612-8178cbe7754f',
    name: 'Test Buyer',
    role: UserRole.buyer,
    phone: '+8801407070311',
    walletBalance: balance,
  );
}

void main() {
  group('Negotiation Request & RemoteDataSource cURL Tests', () {
    test('CreateNegotiationRequestModel serializes exact curl dual-case payload', () {
      const model = CreateNegotiationRequestModel(
        productId: 'c194b6fa-14f7-4180-a612-8178cbe7754f',
        demandId: 'd294b6fa-14f7-4180-a612-8178cbe7754f',
        farmerId: 'b149b5fa-14f7-4180-a612-8178cbe7754f',
        buyerId: 'a149b5fa-14f7-4180-a612-8178cbe7754f',
        amount: 42,
        quantity: 10,
        note: 'Interested in buying in bulk for 42 taka/kg.',
      );

      final json = model.toJson();
      expect(json['productId'], 'c194b6fa-14f7-4180-a612-8178cbe7754f');
      expect(json['product_id'], 'c194b6fa-14f7-4180-a612-8178cbe7754f');
      expect(json['demandId'], 'd294b6fa-14f7-4180-a612-8178cbe7754f');
      expect(json['demand_id'], 'd294b6fa-14f7-4180-a612-8178cbe7754f');
      expect(json['farmerId'], 'b149b5fa-14f7-4180-a612-8178cbe7754f');
      expect(json['farmer_id'], 'b149b5fa-14f7-4180-a612-8178cbe7754f');
      expect(json['buyerId'], 'a149b5fa-14f7-4180-a612-8178cbe7754f');
      expect(json['buyer_id'], 'a149b5fa-14f7-4180-a612-8178cbe7754f');
      expect(json['amount'], 42);
      expect(json['initialAmount'], 42);
      expect(json['initial_amount'], 42);
      expect(json['quantity'], 10);
      expect(json['note'], 'Interested in buying in bulk for 42 taka/kg.');
    });

    test('BuyerRemoteDataSourceImpl calls exact negotiation cURL endpoints and payloads', () async {
      final mockClient = _MockNegotiationHttpClient();
      final dataSource = BuyerRemoteDataSourceImpl(client: mockClient);

      // 1. POST /api/v1/negotiations
      mockClient.statusCodeToReturn = 201;
      mockClient.responseBodyToReturn = jsonEncode({
        'success': true,
        'data': {
          'id': 'neg_123',
          'productId': 'c194b6fa-14f7-4180-a612-8178cbe7754f',
          'farmerId': 'b149b5fa-14f7-4180-a612-8178cbe7754f',
          'buyerId': 'a149b5fa-14f7-4180-a612-8178cbe7754f',
          'amount': 42,
          'initialAmount': 42,
          'status': 'pending',
          'note': 'Interested in buying in bulk for 42 taka/kg.',
        },
      });

      final created = await dataSource.createNegotiation(
        request: const CreateNegotiationRequestModel(
          productId: 'c194b6fa-14f7-4180-a612-8178cbe7754f',
          demandId: 'd294b6fa-14f7-4180-a612-8178cbe7754f',
          farmerId: 'b149b5fa-14f7-4180-a612-8178cbe7754f',
          buyerId: 'a149b5fa-14f7-4180-a612-8178cbe7754f',
          amount: 42,
          quantity: 10,
          note: 'Interested in buying in bulk for 42 taka/kg.',
        ),
        token: 'tok_1',
      );
      expect(mockClient.lastMethod, 'POST');
      expect(mockClient.lastUri.toString(), endsWith('/api/v1/negotiations'));
      expect(created.id, 'neg_123');
      expect(created.offerPrice, 42.0);
      final createBody = jsonDecode(mockClient.lastBody!) as Map<String, dynamic>;
      expect(createBody['demandId'], 'd294b6fa-14f7-4180-a612-8178cbe7754f');
      expect(createBody['demand_id'], 'd294b6fa-14f7-4180-a612-8178cbe7754f');
      expect(createBody['initialAmount'], 42);
      expect(createBody['initial_amount'], 42);
      expect(createBody['quantity'], 10);

      // 2. GET /api/v1/negotiations/{id}
      mockClient.statusCodeToReturn = 200;
      mockClient.responseBodyToReturn = jsonEncode({
        'success': true,
        'data': {
          'id': 'sdffsf',
          'productId': 'p1',
          'farmerId': 'f1',
          'buyerId': 'b1',
          'status': 'countered',
          'offerPrice': 42,
          'counterPrice': 44.5,
          'offers': [
            {
              'id': 'off_1',
              'negotiationId': 'sdffsf',
              'senderId': 'f1',
              'amount': 44.5,
              'note': 'Best price I can do is 44.50 BDT.',
              'createdAt': '2026-12-10T10:00:00.000Z',
            },
          ],
        },
      });
      final detail = await dataSource.getNegotiationById(
        negotiationId: 'sdffsf',
        token: 'tok_1',
      );
      expect(mockClient.lastMethod, 'GET');
      expect(
        mockClient.lastUri.toString(),
        endsWith('/api/v1/negotiations/sdffsf'),
      );
      expect(detail.offers.length, 1);
      expect(detail.offers.first.amount, 44.5);

      // 3. POST /api/v1/negotiations/{id}/offer
      mockClient.statusCodeToReturn = 200;
      final offered = await dataSource.submitNegotiationOffer(
        negotiationId: 'ffdfdf',
        amount: 44.5,
        quantity: 10,
        note: 'Best price I can do is 44.50 BDT.',
        token: 'tok_1',
      );
      expect(mockClient.lastMethod, 'POST');
      expect(
        mockClient.lastUri.toString(),
        endsWith('/api/v1/negotiations/ffdfdf/offer'),
      );
      final offerBody = jsonDecode(mockClient.lastBody!) as Map<String, dynamic>;
      expect(offerBody['amount'], 44.5);
      expect(offerBody['quantity'], 10);
      expect(offerBody['note'], 'Best price I can do is 44.50 BDT.');
      expect(offered.status, NegotiationStatus.countered);

      // 4. PATCH /api/v1/negotiations/{id}/accept
      mockClient.responseBodyToReturn = jsonEncode({
        'success': true,
        'data': {'id': 'fdff', 'status': 'accepted'},
      });
      final accepted = await dataSource.acceptNegotiation(
        negotiationId: 'fdff',
        token: 'tok_1',
      );
      expect(mockClient.lastMethod, 'PATCH');
      expect(
        mockClient.lastUri.toString(),
        endsWith('/api/v1/negotiations/fdff/accept'),
      );
      expect(accepted.status, NegotiationStatus.accepted);

      // 5. PATCH /api/v1/negotiations/{id}/reject
      mockClient.responseBodyToReturn = jsonEncode({
        'success': true,
        'data': {'id': 'fdsfsfs', 'status': 'rejected'},
      });
      final rejected = await dataSource.rejectNegotiation(
        negotiationId: 'fdsfsfs',
        token: 'tok_1',
      );
      expect(mockClient.lastMethod, 'PATCH');
      expect(
        mockClient.lastUri.toString(),
        endsWith('/api/v1/negotiations/fdsfsfs/reject'),
      );
      expect(rejected.status, NegotiationStatus.rejected);
    });
  });

  group('Buyer Negotiations Feature Tests', () {
    late TestNegotiationsMockRepository mockRepository;
    late GetMyNegotiationsUseCase getMyNegotiationsUseCase;
    late NegotiationProvider negotiationProvider;

    setUp(() {
      mockRepository = TestNegotiationsMockRepository();
      getMyNegotiationsUseCase = GetMyNegotiationsUseCase(mockRepository);
      negotiationProvider = NegotiationProvider(
        buyerRepository: mockRepository,
        getMyNegotiationsUseCase: getMyNegotiationsUseCase,
      );
    });

    test('GetMyNegotiationsUseCase calls repository and passes curl token', () async {
      const curlToken =
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIzOTVlMjQzOS0wOTlmLTQxZGEtYTczOS0wMTlmNWEwOGU1MDQiLCJwaG9uZSI6Ijg4MDE0MDcwNzAzMTEiLCJlbWFpbCI6IiIsInJvbGUiOiJidXllciIsImlhdCI6MTc5NTE2MDc1NCwiZXhwIjoxNzk1MTYxNjU0fQ.jgyCtzVA9VRSEncgD72S_SCSaeIBQ5LLN_O4oUKOVWA';

      final results = await getMyNegotiationsUseCase(token: curlToken);

      expect(mockRepository.lastToken, curlToken);
      expect(results.length, 2);
      expect(results.first.productName, 'Vine Ripened Tomatoes');
      expect(results.first.offerPrice, 72.0);
      expect(results.first.counterPrice, 75.0);
      expect(results.first.status, NegotiationStatus.countered);
    });

    test('NegotiationProvider fetchMyNegotiations updates list and metrics correctly', () async {
      expect(negotiationProvider.isLoading, isFalse);

      final fetched = await negotiationProvider.fetchMyNegotiations();

      expect(negotiationProvider.isLoading, isFalse);
      expect(negotiationProvider.errorMessage, isNull);
      expect(fetched.length, 2);
      expect(negotiationProvider.counteredCount, 1);
      expect(negotiationProvider.acceptedCount, 1);
      expect(negotiationProvider.pendingCount, 0);

      negotiationProvider.setSelectedStatus('Countered');
      expect(negotiationProvider.filteredNegotiations.length, 1);
      expect(negotiationProvider.filteredNegotiations.first.id, 'neg_test_01');

      negotiationProvider.setSelectedStatus('Accepted');
      expect(negotiationProvider.filteredNegotiations.length, 1);
      expect(negotiationProvider.filteredNegotiations.first.id, 'neg_test_02');

      negotiationProvider.setSelectedStatus('All');
      expect(negotiationProvider.filteredNegotiations.length, 2);
    });

    test('NegotiationProvider acceptCounterOffer updates deal to accepted', () async {
      await negotiationProvider.fetchMyNegotiations();

      negotiationProvider.acceptCounterOffer('neg_test_01');

      final updated =
          negotiationProvider.negotiations.firstWhere((n) => n.id == 'neg_test_01');
      expect(updated.status, NegotiationStatus.accepted);
      expect(updated.offerPrice, 75.0);
      expect(negotiationProvider.acceptedCount, 2);
    });

    testWidgets('NegotiationsListScreen displays curl endpoint pill, summary cards, and accepts deal via API', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authProvider = AuthProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<NegotiationProvider>.value(value: negotiationProvider),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: const MaterialApp(
            home: NegotiationsListScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('My Negotiations'), findsOneWidget);
      expect(find.text('/api/v1/negotiations/my'), findsOneWidget);

      expect(find.text('Pending'), findsWidgets);
      expect(find.text('Countered'), findsWidgets);
      expect(find.text('Accepted'), findsWidgets);

      expect(find.text('Vine Ripened Tomatoes'), findsOneWidget);
      expect(find.text('Farmer Abdul'), findsWidgets);
      expect(find.text('Organic Potatoes'), findsOneWidget);
      expect(find.text('Accept Deal'), findsOneWidget);

      await tester.tap(find.text('Accept Deal'));
      await tester.pumpAndSettle();

      expect(mockRepository.lastAcceptedId, 'neg_test_01');
      expect(negotiationProvider.acceptedCount, 2);
    });

    testWidgets('ProductDetailsScreen creates negotiation via POST /api/v1/negotiations', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authProvider = _FakeBuyerAuthProvider();
      final product = Product(
        id: 'c194b6fa-14f7-4180-a612-8178cbe7754f',
        farmerId: 'b149b5fa-14f7-4180-a612-8178cbe7754f',
        farmerName: 'Karim kaka',
        farmerRating: 4.5,
        productName: 'Shalgom',
        imageUrl: '',
        quantity: 300,
        minimumPrice: 45,
        tradeType: TradeType.negotiation,
        startTime: DateTime(2026, 12, 10),
        endTime: DateTime(2026, 12, 23),
        category: 'vegetables',
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<DemandProvider>(
              create: (_) => DemandProvider(buyerRepository: mockRepository),
            ),
            ChangeNotifierProvider<ProductProvider>(
              create: (_) => ProductProvider(
                farmerRepository: _FakeFarmerRepo(),
                buyerRepository: mockRepository,
              ),
            ),
            ChangeNotifierProvider<ReviewProvider>(create: (_) => ReviewProvider()),
            ChangeNotifierProvider<NegotiationProvider>.value(value: negotiationProvider),
          ],
          child: MaterialApp(home: ProductDetailsScreen(product: product)),
        ),
      );

      await tester.pump();
      await tester.tap(find.text('Negotiate'));
      await tester.pumpAndSettle();

      expect(find.text('Direct Negotiation'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), '42');
      await tester.enterText(find.byType(TextField).at(1), '10');
      await tester.enterText(
        find.byType(TextField).last,
        'Interested in buying in bulk for 42 taka/kg.',
      );
      await tester.tap(find.text('Send Offer'));
      await tester.pumpAndSettle();

      expect(
        mockRepository.lastCreateRequest?.productId,
        'c194b6fa-14f7-4180-a612-8178cbe7754f',
      );
      expect(
        mockRepository.lastCreateRequest?.farmerId,
        'b149b5fa-14f7-4180-a612-8178cbe7754f',
      );
      expect(mockRepository.lastCreateRequest?.amount, 42.0);
      expect(mockRepository.lastCreateRequest?.quantity, 10.0);
      expect(
        mockRepository.lastCreateRequest?.note,
        'Interested in buying in bulk for 42 taka/kg.',
      );
    });

    testWidgets('NegotiationDetailsScreen loads details and submits counter offer via API', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authProvider = _FakeBuyerAuthProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<NegotiationProvider>.value(value: negotiationProvider),
          ],
          child: const MaterialApp(
            home: NegotiationDetailsScreen(negotiationId: 'neg_test_01'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(mockRepository.lastDetailId, 'neg_test_01');
      expect(find.text('/api/v1/negotiations/neg_test_01'), findsOneWidget);
      expect(find.text('Offer History'), findsOneWidget);
      expect(find.text('Can do 75 BDT/kg.'), findsOneWidget);

      await tester.tap(find.text('Counter'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), '44.5');
      await tester.enterText(find.byType(TextField).at(1), '10');
      await tester.enterText(
        find.byType(TextField).last,
        'Best price I can do is 44.50 BDT.',
      );
      await tester.tap(find.text('Submit Offer'));
      await tester.pumpAndSettle();

      expect(mockRepository.lastOfferNegotiationId, 'neg_test_01');
      expect(mockRepository.lastOfferAmount, 44.5);
      expect(mockRepository.lastOfferQuantity, 10.0);
      expect(
        mockRepository.lastOfferNote,
        'Best price I can do is 44.50 BDT.',
      );
    });

    testWidgets('ProductDetailsScreen redirects logged user to WalletScreen when wallet balance is less than Est. Total Value', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Est. Total Value = 300 * 45 = 13500; user walletBalance = 500
      final authProvider = _FakeBuyerAuthProvider(balance: 500.0);
      final product = Product(
        id: 'c194b6fa-14f7-4180-a612-8178cbe7754f',
        farmerId: 'b149b5fa-14f7-4180-a612-8178cbe7754f',
        farmerName: 'Karim kaka',
        farmerRating: 4.5,
        productName: 'Shalgom',
        imageUrl: '',
        quantity: 300,
        minimumPrice: 45,
        tradeType: TradeType.both,
        startTime: DateTime(2026, 12, 10),
        endTime: DateTime(2026, 12, 23),
        category: 'vegetables',
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<DemandProvider>(
              create: (_) => DemandProvider(buyerRepository: mockRepository),
            ),
            ChangeNotifierProvider<ProductProvider>(
              create: (_) => ProductProvider(
                farmerRepository: _FakeFarmerRepo(),
                buyerRepository: mockRepository,
              ),
            ),
            ChangeNotifierProvider<ReviewProvider>(create: (_) => ReviewProvider()),
            ChangeNotifierProvider<NegotiationProvider>.value(value: negotiationProvider),
            ChangeNotifierProvider<OrderProvider>(create: (_) => OrderProvider()),
          ],
          child: MaterialApp(home: ProductDetailsScreen(product: product)),
        ),
      );

      await tester.pump();

      // Low wallet notice visible on product details
      expect(
        find.textContaining('Wallet balance (৳500) is below Est. Total Value'),
        findsOneWidget,
      );

      // Tapping Negotiate redirects to WalletScreen
      await tester.tap(find.text('Negotiate'));
      await tester.pumpAndSettle();

      expect(find.byType(WalletScreen), findsOneWidget);
      expect(find.text('Recharge Wallet Required'), findsOneWidget);
      expect(find.text('Direct Negotiation'), findsNothing);

      // Go back, wait for snackbar dismissal, and verify tapping Place Bid also redirects to WalletScreen
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Place Bid'));
      await tester.pumpAndSettle();

      expect(find.byType(WalletScreen), findsOneWidget);
      expect(find.text('Place Your Bid'), findsNothing);
    });

    test('BuyerRemoteDataSourceImpl fetches product negotiations and details with exact cURL', () async {
      final client = _MockNegotiationHttpClient()
        ..statusCodeToReturn = 200
        ..responseBodyToReturn = jsonEncode({
          'success': true,
          'data': [
            {
              'id': 'fgfgdg',
              'productId': 'fsdfs',
              'buyerId': 'b1',
              'farmerId': 'f1',
              'status': 'pending',
              'offerPrice': 42,
            },
          ],
        });
      final ds = BuyerRemoteDataSourceImpl(client: client);

      final list = await ds.getNegotiationsByProductId(productId: 'fsdfs');
      expect(client.lastMethod, 'GET');
      expect(
        client.lastUri.toString(),
        'https://chashibhai-backend-production.up.railway.app/api/v1/negotiations/product/fsdfs',
      );
      expect(client.lastHeaders['accept'], '*/*');
      expect(
        client.lastHeaders['authorization'],
        'Bearer ${BuyerRemoteDataSourceImpl.defaultProductNegotiationsToken}',
      );
      expect(list.length, 1);
      expect(list.first.id, 'fgfgdg');

      client.responseBodyToReturn = jsonEncode({
        'success': true,
        'data': {
          'id': 'fgfgdg',
          'productId': 'fsdfs',
          'buyerId': 'b1',
          'farmerId': 'f1',
          'status': 'countered',
          'offerPrice': 42,
          'counterPrice': 45,
        },
      });
      final detail = await ds.getNegotiationById(negotiationId: 'fgfgdg');
      expect(client.lastMethod, 'GET');
      expect(
        client.lastUri.toString(),
        'https://chashibhai-backend-production.up.railway.app/api/v1/negotiations/fgfgdg',
      );
      expect(client.lastHeaders['accept'], '*/*');
      expect(
        client.lastHeaders['authorization'],
        'Bearer ${BuyerRemoteDataSourceImpl.defaultProductNegotiationsToken}',
      );
      expect(detail.id, 'fgfgdg');
      expect(detail.counterPrice, 45.0);
    });

    testWidgets('ProductDetailsScreen fetches product negotiations and opens NegotiationDetailsScreen', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final product = Product(
        id: 'p3',
        farmerId: 'f1',
        farmerName: 'Farmer Abdul',
        productName: 'Vine Ripened Tomatoes',
        imageUrl: '',
        quantity: 150,
        minimumPrice: 70,
        tradeType: TradeType.negotiation,
        startTime: DateTime(2026, 12, 10),
        endTime: DateTime(2026, 12, 23),
        category: 'vegetables',
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
            ChangeNotifierProvider<DemandProvider>(
              create: (_) => DemandProvider(buyerRepository: mockRepository),
            ),
            ChangeNotifierProvider<ProductProvider>(
              create: (_) => ProductProvider(
                farmerRepository: _FakeFarmerRepo(),
                buyerRepository: mockRepository,
              ),
            ),
            ChangeNotifierProvider<ReviewProvider>(create: (_) => ReviewProvider()),
            ChangeNotifierProvider<NegotiationProvider>.value(value: negotiationProvider),
            ChangeNotifierProvider<OrderProvider>(create: (_) => OrderProvider()),
          ],
          child: MaterialApp(home: ProductDetailsScreen(product: product)),
        ),
      );

      await tester.pumpAndSettle();

      expect(mockRepository.lastProductNegotiationsId, 'p3');
      expect(find.text('Negotiations'), findsOneWidget);
      expect(find.text('Masihur Rahman'), findsOneWidget);
      expect(find.text('COUNTERED'), findsOneWidget);
      expect(find.text('৳75 / KG'), findsOneWidget);
      expect(find.text('Can do 75 BDT/kg.'), findsOneWidget);

      await tester.ensureVisible(find.text('View Details →'));
      await tester.tap(find.text('View Details →'));
      await tester.pumpAndSettle();

      expect(mockRepository.lastDetailId, 'neg_test_01');
      expect(find.byType(NegotiationDetailsScreen), findsOneWidget);
    });

    testWidgets('ProductDetailsScreen submits counter offer directly from negotiation card', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authProvider = _FakeBuyerAuthProvider();
      final product = Product(
        id: 'p3',
        farmerId: 'f1',
        farmerName: 'Farmer Abdul',
        productName: 'Vine Ripened Tomatoes',
        imageUrl: '',
        quantity: 150,
        minimumPrice: 70,
        tradeType: TradeType.negotiation,
        startTime: DateTime(2026, 12, 10),
        endTime: DateTime(2026, 12, 23),
        category: 'vegetables',
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<DemandProvider>(
              create: (_) => DemandProvider(buyerRepository: mockRepository),
            ),
            ChangeNotifierProvider<ProductProvider>(
              create: (_) => ProductProvider(
                farmerRepository: _FakeFarmerRepo(),
                buyerRepository: mockRepository,
              ),
            ),
            ChangeNotifierProvider<ReviewProvider>(create: (_) => ReviewProvider()),
            ChangeNotifierProvider<NegotiationProvider>.value(value: negotiationProvider),
            ChangeNotifierProvider<OrderProvider>(create: (_) => OrderProvider()),
          ],
          child: MaterialApp(home: ProductDetailsScreen(product: product)),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Counter Offer'), findsNothing);
      await tester.ensureVisible(find.text('Reply'));
      await tester.tap(find.text('Reply'));
      await tester.pumpAndSettle();

      expect(find.text('Submit Counter Offer'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), '44.5');
      await tester.enterText(find.byType(TextField).at(1), '10');
      await tester.enterText(
        find.byType(TextField).last,
        'Best price I can do is 44.50 BDT.',
      );
      await tester.tap(find.text('Submit Offer'));
      await tester.pumpAndSettle();

      expect(mockRepository.lastOfferNegotiationId, 'neg_test_01');
      expect(mockRepository.lastOfferAmount, 44.5);
      expect(mockRepository.lastOfferQuantity, 10.0);
      expect(
        mockRepository.lastOfferNote,
        'Best price I can do is 44.50 BDT.',
      );
    });

    testWidgets('ProductDetailsScreen shows Accept and Decline only on last conversation entry', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final multiTurnRepo = TestNegotiationsMockRepository();
      multiTurnRepo.mockList
        ..clear()
        ..add(
        Negotiation(
          id: 'neg_multi_01',
          productId: 'p3',
          buyerId: 'buyer_1',
          farmerId: 'f1',
          buyerName: 'Masihur Rahman',
          farmerName: 'Farmer Abdul',
          offerPrice: 60,
          quantity: 100,
          status: NegotiationStatus.countered,
          offers: [
            NegotiationOffer(
              id: 'off_1',
              negotiationId: 'neg_multi_01',
              senderId: 'buyer_1',
              senderRole: 'buyer',
              senderName: 'Masihur Rahman',
              amount: 60,
              quantity: 100,
              note: 'Initial buyer offer',
              createdAt: DateTime(2026, 12, 20, 10, 0),
            ),
            NegotiationOffer(
              id: 'off_2',
              negotiationId: 'neg_multi_01',
              senderId: 'f1',
              senderRole: 'farmer',
              senderName: 'Farmer Abdul',
              amount: 75,
              quantity: 100,
              note: 'First farmer counter',
              createdAt: DateTime(2026, 12, 20, 11, 0),
            ),
            NegotiationOffer(
              id: 'off_3',
              negotiationId: 'neg_multi_01',
              senderId: 'buyer_1',
              senderRole: 'buyer',
              senderName: 'Masihur Rahman',
              amount: 68,
              quantity: 100,
              note: 'Second buyer counter',
              createdAt: DateTime(2026, 12, 20, 12, 0),
            ),
            NegotiationOffer(
              id: 'off_4',
              negotiationId: 'neg_multi_01',
              senderId: 'f1',
              senderRole: 'farmer',
              senderName: 'Farmer Abdul',
              amount: 72,
              quantity: 100,
              note: 'Last farmer counter',
              createdAt: DateTime(2026, 12, 20, 13, 0),
            ),
          ],
        ),
      );

      final authProvider = _FakeBuyerAuthProvider();
      final negotiationProvider = NegotiationProvider(
        buyerRepository: multiTurnRepo,
      );
      final product = Product(
        id: 'p3',
        farmerId: 'f1',
        farmerName: 'Farmer Abdul',
        productName: 'Vine Ripened Tomatoes',
        imageUrl: '',
        quantity: 150,
        minimumPrice: 70,
        tradeType: TradeType.negotiation,
        startTime: DateTime(2026, 12, 10),
        endTime: DateTime(2026, 12, 23),
        category: 'vegetables',
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<DemandProvider>(
              create: (_) => DemandProvider(buyerRepository: multiTurnRepo),
            ),
            ChangeNotifierProvider<ProductProvider>(
              create: (_) => ProductProvider(
                farmerRepository: _FakeFarmerRepo(),
                buyerRepository: multiTurnRepo,
              ),
            ),
            ChangeNotifierProvider<ReviewProvider>(create: (_) => ReviewProvider()),
            ChangeNotifierProvider<NegotiationProvider>.value(
              value: negotiationProvider,
            ),
            ChangeNotifierProvider<OrderProvider>(create: (_) => OrderProvider()),
          ],
          child: MaterialApp(home: ProductDetailsScreen(product: product)),
        ),
      );

      await tester.pumpAndSettle();

      // Even though there are 2 farmer offers (off_2 and off_4),
      // Accept and Decline must appear only once — on the last conversation entry.
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);
      expect(find.text('Counter Offer'), findsNothing);
    });

    testWidgets('ProductDetailsScreen redirects farmer to DepositScreen on insufficient balance when accepting', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = TestNegotiationsMockRepository()
        ..acceptErrorToThrow = Exception('Insufficient wallet balance')
        ..mockList.clear()
        ..mockList.add(
          Negotiation(
            id: 'neg_farmer_insuff',
            productId: 'p3',
            buyerId: 'buyer_1',
            farmerId: 'f1',
            buyerName: 'Masihur Rahman',
            farmerName: 'Farmer Abdul',
            offerPrice: 60,
            quantity: 10,
            status: NegotiationStatus.pending,
            offers: [
              NegotiationOffer(
                id: 'off_1',
                negotiationId: 'neg_farmer_insuff',
                senderId: 'buyer_1',
                senderRole: 'buyer',
                senderName: 'Masihur Rahman',
                amount: 60,
                quantity: 10,
                note: 'Can buy 10kg at 60',
                createdAt: DateTime(2026, 12, 20, 10, 0),
              ),
            ],
          ),
        );

      final farmerAuth = _FakeFarmerAuthProvider();
      final negotiationProvider = NegotiationProvider(buyerRepository: repo);
      final product = Product(
        id: 'p3',
        farmerId: 'f1',
        farmerName: 'Farmer Abdul',
        productName: 'Vine Ripened Tomatoes',
        imageUrl: '',
        quantity: 150,
        minimumPrice: 70,
        tradeType: TradeType.negotiation,
        startTime: DateTime(2026, 12, 10),
        endTime: DateTime(2026, 12, 23),
        category: 'vegetables',
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: farmerAuth),
            ChangeNotifierProvider<DemandProvider>(
              create: (_) => DemandProvider(buyerRepository: repo),
            ),
            ChangeNotifierProvider<ProductProvider>(
              create: (_) => ProductProvider(
                farmerRepository: _FakeFarmerRepo(),
                buyerRepository: repo,
              ),
            ),
            ChangeNotifierProvider<ReviewProvider>(create: (_) => ReviewProvider()),
            ChangeNotifierProvider<NegotiationProvider>.value(
              value: negotiationProvider,
            ),
            ChangeNotifierProvider<OrderProvider>(create: (_) => OrderProvider()),
          ],
          child: MaterialApp(home: ProductDetailsScreen(product: product)),
        ),
      );

      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Accept'));
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();

      expect(find.text('Accept Negotiation?'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Accept'));
      await tester.pumpAndSettle();

      expect(find.byType(DepositScreen), findsOneWidget);
    });
  });
}
