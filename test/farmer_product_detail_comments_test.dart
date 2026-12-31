import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/features/auth/presentation/state/auth_provider.dart';
import 'package:chashibhai/features/buyer/data/datasources/buyer_remote_data_source.dart';
import 'package:chashibhai/features/buyer/domain/repositories/buyer_repository.dart';
import 'package:chashibhai/features/buyer/presentation/state/demand_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/negotiation_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/product_provider.dart';
import 'package:chashibhai/features/farmer/domain/repositories/farmer_repository.dart';
import 'package:chashibhai/features/farmer/presentation/views/product_detail_screen.dart';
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
  int contentLength = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientRequest implements HttpClientRequest {
  final _MockHttpClient parent;
  _MockHttpClientRequest(this.parent);

  @override
  HttpHeaders get headers => _MockHttpHeaders(parent.lastHeaders);

  @override
  Future<HttpClientResponse> close() async => _MockHttpClientResponse(
        parent.statusCodeToReturn,
        parent.responseBodyToReturn,
      );

  @override
  int contentLength = 0;

  @override
  Encoding encoding = utf8;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClient implements HttpClient {
  String? lastMethod;
  Uri? lastUri;
  final Map<String, String> lastHeaders = {};
  int statusCodeToReturn = 200;
  String responseBodyToReturn = '{}';

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    lastMethod = 'GET';
    lastUri = url;
    lastHeaders.clear();
    return _MockHttpClientRequest(this);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeBuyerRepository implements BuyerRepository {
  int negotiationCalls = 0;
  int bidCalls = 0;
  List<Negotiation> negotiationsToReturn = [];
  List<Bid> bidsToReturn = [];
  Product? productToReturn;

  @override
  Future<List<Negotiation>> getNegotiationsByProductId({
    required String productId,
    String? token,
  }) async {
    negotiationCalls++;
    return negotiationsToReturn;
  }

  @override
  Future<List<Bid>> getBidsByProductId({
    required String productId,
    String? token,
  }) async {
    bidCalls++;
    return bidsToReturn;
  }

  @override
  Future<Product?> getProductById({
    required String id,
    String? token,
  }) async {
    return productToReturn;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeFarmerRepository implements FarmerRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Product _makeProduct(TradeType tradeType) {
  return Product(
    id: '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
    farmerId: '07c84d99-67d9-4ea3-8c4b-946779870cf2',
    farmerName: 'Karim kaka',
    productName: 'Shalgom',
    quantity: 300,
    unit: 'KG',
    minimumPrice: 35,
    category: 'vegetables',
    tradeType: tradeType,
    startTime: DateTime(2026, 12, 10),
    endTime: DateTime(2026, 12, 23),
    imageUrl: '',
    status: 'active',
  );
}

List<Negotiation> _sampleNegotiations() {
  return [
    Negotiation(
      id: 'af1ea358-c3c1-4739-b448-c2bfd881cf48',
      productId: '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
      buyerId: 'b53b2c0c-a21a-4eb3-9081-3dc4eb07c1bc',
      farmerId: '07c84d99-67d9-4ea3-8c4b-946779870cf2',
      status: NegotiationStatus.countered,
      buyerName: 'Arch Anaya Rohman',
      farmerName: 'Karim kaka',
      offerPrice: 35,
      initialAmount: 30,
      counterPrice: 35,
      offers: [
        NegotiationOffer(
          id: 'o1',
          negotiationId: 'af1ea358-c3c1-4739-b448-c2bfd881cf48',
          senderId: 'b53b2c0c-a21a-4eb3-9081-3dc4eb07c1bc',
          amount: 30,
          note: 'Anaya initial offer',
          createdAt: DateTime.now().subtract(const Duration(hours: 2)),
        ),
        NegotiationOffer(
          id: 'o2',
          negotiationId: 'af1ea358-c3c1-4739-b448-c2bfd881cf48',
          senderId: '07c84d99-67d9-4ea3-8c4b-946779870cf2',
          amount: 35,
          note: 'Must be more then this amount',
          createdAt: DateTime.now().subtract(const Duration(hours: 1)),
        ),
      ],
    ),
  ];
}

List<Bid> _sampleBids() {
  return [
    Bid(
      id: 'b1',
      productId: '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
      buyerId: 'buyer-1',
      bidderName: 'Rahim Traders',
      amount: 45,
      createdAt: DateTime.now().subtract(const Duration(minutes: 20)),
      status: 'active',
    ),
  ];
}

class _FakeFarmerAuthProvider extends AuthProvider {
  @override
  UserRole get userRole => UserRole.farmer;

  @override
  AppUser? get currentUser => AppUser(
        id: 'f1',
        name: 'Karim kaka',
        phone: '01700000000',
        role: UserRole.farmer,
      );
}

Widget _wrapScreen({
  required Product product,
  required _FakeBuyerRepository fakeRepo,
  AuthProvider? authProvider,
}) {
  fakeRepo.productToReturn = product;
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => authProvider ?? AuthProvider(),
      ),
      ChangeNotifierProvider(
        create: (_) => ProductProvider(
          buyerRepository: fakeRepo,
          farmerRepository: _FakeFarmerRepository(),
        ),
      ),
      ChangeNotifierProvider(
        create: (_) => NegotiationProvider(buyerRepository: fakeRepo),
      ),
      ChangeNotifierProvider(
        create: (_) => DemandProvider(buyerRepository: fakeRepo),
      ),
    ],
    child: MaterialApp(
      home: ProductDetailScreen(
        productId: product.id,
        initialProduct: product,
      ),
    ),
  );
}

void main() {
  group('Product Negotiations & Bids RemoteDataSource', () {
    test('parses GET /api/v1/negotiations/product/{id} response with offers & latestOffer', () async {
      final client = _MockHttpClient();
      client.responseBodyToReturn = jsonEncode({
        'success': true,
        'data': [
          {
            'id': 'af1ea358-c3c1-4739-b448-c2bfd881cf48',
            'productId': '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
            'demandId': null,
            'buyerId': 'b53b2c0c-a21a-4eb3-9081-3dc4eb07c1bc',
            'farmerId': '07c84d99-67d9-4ea3-8c4b-946779870cf2',
            'status': 'countered',
            'createdAt': '2026-12-11T05:37:19.607015+00:00',
            'latestOffer': {
              'id': '5acc6a96-74a3-48f2-ab92-3d0323b68ed6',
              'amount': 35,
              'senderId': '07c84d99-67d9-4ea3-8c4b-946779870cf2',
              'note': 'Must be more then this amount',
              'createdAt': '2026-12-11T05:43:00.088968+00:00',
            },
            'offers': [
              {
                'id': '29db5221-06ef-4afb-ba6d-691acba00d49',
                'negotiationId': 'af1ea358-c3c1-4739-b448-c2bfd881cf48',
                'senderId': 'b53b2c0c-a21a-4eb3-9081-3dc4eb07c1bc',
                'amount': 30,
                'note': 'Anaya',
                'createdAt': '2026-12-11T05:37:20.274046+00:00',
              },
              {
                'id': '5acc6a96-74a3-48f2-ab92-3d0323b68ed6',
                'negotiationId': 'af1ea358-c3c1-4739-b448-c2bfd881cf48',
                'senderId': '07c84d99-67d9-4ea3-8c4b-946779870cf2',
                'amount': 35,
                'note': 'Must be more then this amount',
                'createdAt': '2026-12-11T05:43:00.088968+00:00',
              },
            ],
            'buyer': {
              'id': 'b53b2c0c-a21a-4eb3-9081-3dc4eb07c1bc',
              'name': 'Arch Anaya Rohman',
              'phone': '+8801740719206',
              'avatarUrl': 'https://example.com/buyer.jpg',
            },
            'farmer': {
              'id': '07c84d99-67d9-4ea3-8c4b-946779870cf2',
              'name': 'Karim kaka',
              'phone': '+8801407070312',
              'avatarUrl': 'https://example.com/farmer.jpg',
            },
          },
        ],
      });

      final ds = BuyerRemoteDataSourceImpl(client: client);
      final list = await ds.getNegotiationsByProductId(
        productId: '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
        token: 'test-token',
      );

      expect(client.lastMethod, 'GET');
      expect(
        client.lastUri.toString(),
        'https://chashibhai-backend-production.up.railway.app/api/v1/negotiations/product/0d35b4ed-4f94-435e-afab-f0e45ac2866e',
      );
      expect(client.lastHeaders['authorization'], 'Bearer test-token');
      expect(list.length, 1);
      final neg = list.first;
      expect(neg.buyerName, 'Arch Anaya Rohman');
      expect(neg.farmerName, 'Karim kaka');
      expect(neg.buyerAvatarUrl, 'https://example.com/buyer.jpg');
      expect(neg.farmerAvatarUrl, 'https://example.com/farmer.jpg');
      expect(neg.offers.length, 2);
      expect(neg.initialAmount, 30);
      expect(neg.offerPrice, 35);
      expect(neg.counterPrice, 35);
      expect(neg.latestOffer?.note, 'Must be more then this amount');
    });

    test('getBidsByProductId sends GET /api/v1/bids/product/{id} without forced auth header', () async {
      final client = _MockHttpClient();
      client.responseBodyToReturn = jsonEncode({'success': true, 'data': []});

      final ds = BuyerRemoteDataSourceImpl(client: client);
      final bids = await ds.getBidsByProductId(
        productId: '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
      );

      expect(client.lastMethod, 'GET');
      expect(
        client.lastUri.toString(),
        'https://chashibhai-backend-production.up.railway.app/api/v1/bids/product/0d35b4ed-4f94-435e-afab-f0e45ac2866e',
      );
      expect(client.lastHeaders['accept'], '*/*');
      expect(client.lastHeaders.containsKey('authorization'), isFalse);
      expect(bids, isEmpty);
    });

    test('NegotiationOffer.fromJson parses senderName, senderAvatar, and nested sender', () {
      final offer = NegotiationOffer.fromJson({
        'id': '29db5221-06ef-4afb-ba6d-691acba00d49',
        'negotiationId': 'af1ea358-c3c1-4739-b448-c2bfd881cf48',
        'senderId': 'b53b2c0c-a21a-4eb3-9081-3dc4eb07c1bc',
        'senderName': 'Arch Anaya Rohman',
        'senderAvatar': 'https://example.com/anaya.jpg',
        'sender': {
          'id': 'b53b2c0c-a21a-4eb3-9081-3dc4eb07c1bc',
          'name': 'Arch Anaya Rohman',
          'avatarUrl': 'https://example.com/anaya.jpg',
        },
        'amount': 30,
        'note': 'Anaya',
        'createdAt': '2026-12-11T05:37:20.274046+00:00',
      });

      expect(offer.senderName, 'Arch Anaya Rohman');
      expect(offer.senderAvatar, 'https://example.com/anaya.jpg');
      expect(offer.amount, 30);
      expect(offer.note, 'Anaya');

      final nestedOnly = NegotiationOffer.fromJson({
        'id': 'o-nested',
        'negotiationId': 'n1',
        'sender': {
          'id': 'u1',
          'name': 'Karim kaka',
          'avatarUrl': 'https://example.com/karim.jpg',
          'role': 'farmer',
        },
        'amount': 35,
        'createdAt': '2026-12-11T05:43:00.088968+00:00',
      });

      expect(nestedOnly.senderId, 'u1');
      expect(nestedOnly.senderName, 'Karim kaka');
      expect(nestedOnly.senderAvatar, 'https://example.com/karim.jpg');
      expect(nestedOnly.senderRole, 'farmer');
    });
  });

  group('ProductDetailScreen tradeType conditional fetching & comments UI', () {
    testWidgets('TradeType.negotiation fetches & shows ONLY negotiations', (tester) async {
      final repo = _FakeBuyerRepository()
        ..negotiationsToReturn = _sampleNegotiations()
        ..bidsToReturn = _sampleBids();

      await tester.pumpWidget(
        _wrapScreen(
          product: _makeProduct(TradeType.negotiation),
          fakeRepo: repo,
          authProvider: _FakeFarmerAuthProvider(),
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.negotiationCalls, 1);
      expect(repo.bidCalls, 0);
      expect(find.text('Negotiation Comments'), findsOneWidget);
      expect(find.text('Arch Anaya Rohman'), findsOneWidget);
      expect(find.text('Buyer'), findsOneWidget);
      expect(find.text('Anaya initial offer'), findsOneWidget);
      expect(find.text('Karim kaka'), findsOneWidget);
      expect(find.text('Farmer'), findsOneWidget);
      expect(find.text('Must be more then this amount'), findsOneWidget);
      expect(find.text('Auction Bids & Comments'), findsNothing);
    });

    testWidgets('TradeType.auction fetches & shows ONLY bids', (tester) async {
      final repo = _FakeBuyerRepository()
        ..negotiationsToReturn = _sampleNegotiations()
        ..bidsToReturn = _sampleBids();

      await tester.pumpWidget(
        _wrapScreen(product: _makeProduct(TradeType.auction), fakeRepo: repo),
      );
      await tester.pumpAndSettle();

      expect(repo.negotiationCalls, 0);
      expect(repo.bidCalls, 1);
      expect(find.text('Auction Bids & Comments'), findsOneWidget);
      expect(find.text('Rahim Traders'), findsOneWidget);
      expect(find.text('Leading Bid'), findsOneWidget);
      expect(find.text('Negotiation Comments'), findsNothing);
    });

    testWidgets('TradeType.both fetches & shows BOTH negotiations and bids', (tester) async {
      final repo = _FakeBuyerRepository()
        ..negotiationsToReturn = _sampleNegotiations()
        ..bidsToReturn = _sampleBids();

      await tester.pumpWidget(
        _wrapScreen(product: _makeProduct(TradeType.both), fakeRepo: repo),
      );
      await tester.pumpAndSettle();

      expect(repo.negotiationCalls, 1);
      expect(repo.bidCalls, 1);
      expect(find.text('Negotiation Comments'), findsOneWidget);
      expect(find.text('Arch Anaya Rohman'), findsOneWidget);
      expect(find.text('Auction Bids & Comments'), findsOneWidget);
      expect(find.text('Rahim Traders'), findsOneWidget);
    });

    testWidgets('shows Accept and Decline only on last conversation entry', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final multiTurnNeg = Negotiation(
        id: 'neg_multi_farmer',
        productId: 'p1',
        buyerId: 'b1',
        farmerId: 'f1',
        buyerName: 'Arch Anaya Rohman',
        farmerName: 'Karim kaka',
        offerPrice: 30,
        status: NegotiationStatus.countered,
        offers: [
          NegotiationOffer(
            id: 'off_1',
            negotiationId: 'neg_multi_farmer',
            senderId: 'b1',
            senderName: 'Arch Anaya Rohman',
            senderRole: 'buyer',
            amount: 30,
            note: 'First buyer offer',
            createdAt: DateTime(2026, 12, 11, 10, 0),
          ),
          NegotiationOffer(
            id: 'off_2',
            negotiationId: 'neg_multi_farmer',
            senderId: 'f1',
            senderName: 'Karim kaka',
            senderRole: 'farmer',
            amount: 38,
            note: 'Farmer counter',
            createdAt: DateTime(2026, 12, 11, 11, 0),
          ),
          NegotiationOffer(
            id: 'off_3',
            negotiationId: 'neg_multi_farmer',
            senderId: 'b1',
            senderName: 'Arch Anaya Rohman',
            senderRole: 'buyer',
            amount: 34,
            note: 'Latest buyer offer',
            createdAt: DateTime(2026, 12, 11, 12, 0),
          ),
        ],
      );

      final repo = _FakeBuyerRepository()
        ..negotiationsToReturn = [multiTurnNeg];

      await tester.pumpWidget(
        _wrapScreen(
          product: _makeProduct(TradeType.negotiation),
          fakeRepo: repo,
          authProvider: _FakeFarmerAuthProvider(),
        ),
      );
      await tester.pumpAndSettle();

      // Replies are collapsed by default; tapping the thread conversation expands them.
      expect(find.text('View 2 replies'), findsOneWidget);
      expect(find.text('Accept'), findsNothing);

      await tester.ensureVisible(find.text('View 2 replies'));
      await tester.tap(find.text('View 2 replies'));
      await tester.pumpAndSettle();

      // Even though there are 2 buyer offers (off_1 and off_3),
      // Accept and Decline must appear only once — on the last conversation entry.
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);
      expect(find.text('Unit Price'), findsNWidgets(3));
      expect(find.text('Quantity'), findsNWidgets(3));
      expect(find.text('Total Amount'), findsNWidgets(3));
      expect(find.text('View Details'), findsOneWidget);
    });

    testWidgets('shows accepted quantity and total amount in top thread tile', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final acceptedNeg = Negotiation(
        id: 'neg_accepted_farmer',
        productId: 'p1',
        buyerId: 'b1',
        farmerId: 'f1',
        buyerName: 'Arch Anaya Rohman',
        farmerName: 'Karim kaka',
        offerPrice: 30,
        quantity: 20,
        status: NegotiationStatus.accepted,
        offers: [
          NegotiationOffer(
            id: 'off_1',
            negotiationId: 'neg_accepted_farmer',
            senderId: 'b1',
            senderName: 'Arch Anaya Rohman',
            senderRole: 'buyer',
            amount: 30,
            quantity: 20,
            note: 'Initial offer',
            createdAt: DateTime(2026, 12, 11, 10, 0),
          ),
          NegotiationOffer(
            id: 'off_2',
            negotiationId: 'neg_accepted_farmer',
            senderId: 'f1',
            senderName: 'Karim kaka',
            senderRole: 'farmer',
            amount: 35,
            quantity: 25,
            note: 'Final agreed offer',
            createdAt: DateTime(2026, 12, 11, 11, 0),
          ),
        ],
      );

      final repo = _FakeBuyerRepository()
        ..negotiationsToReturn = [acceptedNeg];

      await tester.pumpWidget(
        _wrapScreen(
          product: _makeProduct(TradeType.negotiation),
          fakeRepo: repo,
          authProvider: _FakeFarmerAuthProvider(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Accepted Deal'), findsOneWidget);
      expect(find.text('25 KG'), findsOneWidget);
      expect(find.text('৳875'), findsOneWidget);
    });
  });
}
