import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/features/account/presentation/state/review_provider.dart';
import 'package:chashibhai/features/auth/presentation/state/auth_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/product_provider.dart';
import 'package:chashibhai/features/buyer/presentation/views/orders_screen.dart';
import 'package:chashibhai/features/order/presentation/views/order_details_screen.dart';
import 'package:chashibhai/features/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:chashibhai/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:chashibhai/features/wallet/presentation/state/order_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _MockOrdersHttpHeaders implements HttpHeaders {
  final Map<String, String> storage;
  _MockOrdersHttpHeaders(this.storage);

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    storage[name.toLowerCase()] = value.toString();
  }

  @override
  int contentLength = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockOrdersHttpResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final String responseBody;

  _MockOrdersHttpResponse(this.statusCode, this.responseBody);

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

class _MockOrdersHttpRequest implements HttpClientRequest {
  final _MockOrdersHttpClient parent;
  _MockOrdersHttpRequest(this.parent);

  @override
  HttpHeaders get headers => _MockOrdersHttpHeaders(parent.lastHeaders);

  @override
  int contentLength = 0;

  @override
  Future<HttpClientResponse> close() async =>
      _MockOrdersHttpResponse(parent.nextStatusCode, parent.nextResponseBody);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockOrdersHttpClient implements HttpClient {
  Uri? lastUri;
  String? lastMethod;
  Map<String, String> lastHeaders = {};
  int nextStatusCode = 200;
  String nextResponseBody = '{}';

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    lastMethod = method;
    lastUri = url;
    lastHeaders = {};
    return _MockOrdersHttpRequest(this);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeOrdersRepository extends Fake implements WalletRepository {
  String? lastStatus;
  int? lastPage;
  int? lastLimit;

  final List<Order> sampleOrders = [
    Order.fromJson({
      'id': '1d5fd2d6-d439-44f8-abe7-2a94b7ae0ae4',
      'supplyId': '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
      'demandId': null,
      'buyerId': '4e741556-0c8e-4c0d-acaa-039db546b76b',
      'farmerId': '07c84d99-67d9-4ea3-8c4b-946779870cf2',
      'finalPrice': 40,
      'quantity': 1,
      'commission': 0.8,
      'totalAmount': 40,
      'status': 'confirmed',
      'createdAt': '2026-12-11T06:45:50.358+00:00',
      'updatedAt': '2026-12-11T06:45:50.359+00:00',
      'product': {
        'id': '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
        'productName': 'Shalgom',
        'unit': 'KG',
        'imageUrl': '',
      },
      'buyer': {
        'id': '4e741556-0c8e-4c0d-acaa-039db546b76b',
        'name': 'Eng. Shekh Sadi',
        'phone': '+8801740719205',
        'district': null,
        'avatarUrl': '',
      },
      'farmer': {
        'id': '07c84d99-67d9-4ea3-8c4b-946779870cf2',
        'name': 'Karim kaka',
        'phone': '+8801407070312',
        'district': 'Bogura',
        'avatarUrl': '',
      },
    }),
  ];

  @override
  Future<OrdersPageResult> getMyOrders({
    String status = 'all',
    int page = 1,
    int limit = 10,
    String? token,
  }) async {
    lastStatus = status;
    lastPage = page;
    lastLimit = limit;

    final filtered = status == 'all'
        ? sampleOrders
        : sampleOrders
            .where((o) => o.status.name == status || o.rawStatus == status)
            .toList();

    return OrdersPageResult(
      orders: filtered,
      meta: OrdersPaginationMeta(
        page: page,
        limit: limit,
        total: filtered.length,
        totalPages: 1,
      ),
    );
  }

  String? lastOrderDetailId;
  String? lastDispatchedId;
  String? lastDeliveredId;
  String? lastCancelledId;

  @override
  Future<Order> getOrderById({
    required String orderId,
    String? token,
  }) async {
    lastOrderDetailId = orderId;
    return sampleOrders.firstWhere(
      (o) => o.id == orderId,
      orElse: () => sampleOrders.first,
    );
  }

  @override
  Future<Order> dispatchOrder({
    required String orderId,
    String? token,
  }) async {
    lastDispatchedId = orderId;
    final idx = sampleOrders.indexWhere((o) => o.id == orderId);
    final updated = (idx != -1 ? sampleOrders[idx] : sampleOrders.first)
        .copyWith(status: OrderStatus.dispatched, rawStatus: 'dispatched');
    if (idx != -1) sampleOrders[idx] = updated;
    return updated;
  }

  @override
  Future<Order> deliverOrder({
    required String orderId,
    String? token,
  }) async {
    lastDeliveredId = orderId;
    final idx = sampleOrders.indexWhere((o) => o.id == orderId);
    final updated = (idx != -1 ? sampleOrders[idx] : sampleOrders.first)
        .copyWith(status: OrderStatus.delivered, rawStatus: 'delivered');
    if (idx != -1) sampleOrders[idx] = updated;
    return updated;
  }

  @override
  Future<Order> cancelOrder({
    required String orderId,
    String? token,
  }) async {
    lastCancelledId = orderId;
    final idx = sampleOrders.indexWhere((o) => o.id == orderId);
    final updated = (idx != -1 ? sampleOrders[idx] : sampleOrders.first)
        .copyWith(status: OrderStatus.cancelled, rawStatus: 'cancelled');
    if (idx != -1) sampleOrders[idx] = updated;
    return updated;
  }
}

void main() {
  test('WalletRemoteDataSourceImpl.getMyOrders matches cURL and parses payload',
      () async {
    final client = _MockOrdersHttpClient()
      ..nextStatusCode = 200
      ..nextResponseBody = jsonEncode({
        'success': true,
        'data': [
          {
            'id': '1d5fd2d6-d439-44f8-abe7-2a94b7ae0ae4',
            'supplyId': '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
            'demandId': null,
            'buyerId': '4e741556-0c8e-4c0d-acaa-039db546b76b',
            'farmerId': '07c84d99-67d9-4ea3-8c4b-946779870cf2',
            'finalPrice': 40,
            'quantity': 1,
            'commission': 0.8,
            'totalAmount': 40,
            'status': 'confirmed',
            'createdAt': '2026-12-11T06:45:50.358+00:00',
            'updatedAt': '2026-12-11T06:45:50.359+00:00',
            'product': {
              'id': '0d35b4ed-4f94-435e-afab-f0e45ac2866e',
              'productName': 'Shalgom',
              'unit': 'KG',
              'imageUrl': 'https://example.com/shalgom.png',
            },
            'buyer': {
              'id': '4e741556-0c8e-4c0d-acaa-039db546b76b',
              'name': 'Eng. Shekh Sadi',
              'phone': '+8801740719205',
              'district': null,
            },
            'farmer': {
              'id': '07c84d99-67d9-4ea3-8c4b-946779870cf2',
              'name': 'Karim kaka',
              'phone': '+8801407070312',
              'district': 'Bogura',
            },
          },
        ],
        'meta': {'page': 1, 'limit': 10, 'total': 1, 'totalPages': 1},
      });

    final ds = WalletRemoteDataSourceImpl(client: client);
    final res = await ds.getMyOrders(
      status: 'all',
      page: 1,
      limit: 10,
      token: 'test_jwt',
    );

    expect(client.lastMethod, 'GET');
    expect(
      client.lastUri.toString(),
      'https://chashibhai-backend-production.up.railway.app/api/v1/orders/my?status=all&page=1&limit=10',
    );
    expect(client.lastHeaders['accept'], '*/*');
    expect(client.lastHeaders['authorization'], 'Bearer test_jwt');

    expect(res.orders.length, 1);
    final order = res.orders.first;
    expect(order.product?.productName, 'Shalgom');
    expect(order.product?.unit, 'KG');
    expect(order.effectiveTotal, 40.0);
    expect(order.commission, 0.8);
    expect(order.rawStatus, 'confirmed');
    expect(order.farmer?.name, 'Karim kaka');
    expect(order.farmer?.district, 'Bogura');
    expect(order.buyer?.name, 'Eng. Shekh Sadi');
    expect(res.meta.total, 1);
    expect(res.meta.totalPages, 1);
  });

  testWidgets('OrdersScreen renders fetched order info, filters, and details',
      (tester) async {
    final fakeRepo = _FakeOrdersRepository();
    final orderProvider = OrderProvider(walletRepository: fakeRepo);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider.value(value: orderProvider),
          ChangeNotifierProvider(create: (_) => ProductProvider()),
          ChangeNotifierProvider(create: (_) => ReviewProvider()),
        ],
        child: const MaterialApp(home: OrdersScreen()),
      ),
    );

    await tester.pumpAndSettle();

    expect(fakeRepo.lastStatus, 'all');
    expect(fakeRepo.lastPage, 1);
    expect(fakeRepo.lastLimit, 10);

    expect(find.text('My Orders'), findsOneWidget);
    expect(find.text('Shalgom'), findsOneWidget);
    expect(find.text('CONFIRMED'), findsOneWidget);
    expect(find.text('Karim kaka'), findsOneWidget);
    expect(find.text('Bogura'), findsOneWidget);
    expect(find.text('Eng. Shekh Sadi'), findsOneWidget);
    expect(find.text('1 KG'), findsOneWidget);
    expect(find.text('৳40.00'), findsWidgets);

    // Search filters locally
    await tester.enterText(find.byType(TextField), 'Nonexistent');
    await tester.pumpAndSettle();
    expect(find.text('No Matching Orders'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Bogura');
    await tester.pumpAndSettle();
    expect(find.text('Shalgom'), findsOneWidget);

    // Tap filter chip for Confirmed
    await tester.tap(find.widgetWithText(FilterChip, 'Confirmed'));
    await tester.pumpAndSettle();
    expect(fakeRepo.lastStatus, 'confirmed');

    // Reset filters back to All
    await tester.tap(find.text('Reset Filters'));
    await tester.pumpAndSettle();
    expect(fakeRepo.lastStatus, 'all');

    // Tap order card to navigate to OrderDetailsScreen
    await tester.tap(find.text('Shalgom'));
    await tester.pumpAndSettle();
    expect(fakeRepo.lastOrderDetailId, '1d5fd2d6-d439-44f8-abe7-2a94b7ae0ae4');
    expect(find.text('Order Timeline'), findsOneWidget);
    expect(find.text('Participants'), findsOneWidget);
    expect(find.text('Confirmed (Placed)'), findsOneWidget);
  });

  test('WalletRemoteDataSourceImpl order detail & PATCH action cURLs',
      () async {
    final client = _MockOrdersHttpClient();
    final ds = WalletRemoteDataSourceImpl(client: client);

    // 1. GET order details
    client
      ..nextStatusCode = 200
      ..nextResponseBody = jsonEncode({
        'success': true,
        'data': {
          'id': '1d5fd2d6-d439-44f8-abe7-2a94b7ae0ae4',
          'buyerId': 'b1',
          'farmerId': 'f1',
          'finalPrice': 40,
          'quantity': 1,
          'commission': 0.8,
          'totalAmount': 40,
          'status': 'confirmed',
        },
      });
    final detail = await ds.getOrderById(
      orderId: '1d5fd2d6-d439-44f8-abe7-2a94b7ae0ae4',
      token: 'jwt_tok',
    );
    expect(client.lastMethod, 'GET');
    expect(
      client.lastUri.toString(),
      'https://chashibhai-backend-production.up.railway.app/api/v1/orders/1d5fd2d6-d439-44f8-abe7-2a94b7ae0ae4',
    );
    expect(client.lastHeaders['accept'], '*/*');
    expect(client.lastHeaders['authorization'], 'Bearer jwt_tok');
    expect(detail.rawStatus, 'confirmed');

    // 2. PATCH dispatch
    client
      ..nextStatusCode = 200
      ..nextResponseBody = jsonEncode({
        'success': true,
        'data': {'id': 'fggdgdg', 'status': 'dispatched'},
      });
    final dispatched =
        await ds.dispatchOrder(orderId: 'fggdgdg', token: 'jwt_tok');
    expect(client.lastMethod, 'PATCH');
    expect(
      client.lastUri.toString(),
      'https://chashibhai-backend-production.up.railway.app/api/v1/orders/fggdgdg/dispatch',
    );
    expect(client.lastHeaders['accept'], '*/*');
    expect(dispatched.status, OrderStatus.dispatched);

    // 3. PATCH deliver
    client
      ..nextStatusCode = 200
      ..nextResponseBody = jsonEncode({
        'success': true,
        'data': {'id': 'dsdd', 'status': 'delivered'},
      });
    final delivered =
        await ds.deliverOrder(orderId: 'dsdd', token: 'jwt_tok');
    expect(client.lastMethod, 'PATCH');
    expect(
      client.lastUri.toString(),
      'https://chashibhai-backend-production.up.railway.app/api/v1/orders/dsdd/deliver',
    );
    expect(delivered.status, OrderStatus.delivered);

    // 4. PATCH cancel
    client
      ..nextStatusCode = 200
      ..nextResponseBody = jsonEncode({
        'success': true,
        'data': {'id': 'dfdfs', 'status': 'cancelled'},
      });
    final cancelled =
        await ds.cancelOrder(orderId: 'dfdfs', token: 'jwt_tok');
    expect(client.lastMethod, 'PATCH');
    expect(
      client.lastUri.toString(),
      'https://chashibhai-backend-production.up.railway.app/api/v1/orders/dfdfs/cancel',
    );
    expect(cancelled.status, OrderStatus.cancelled);

    // 5. PATCH reject
    client
      ..nextStatusCode = 200
      ..nextResponseBody = jsonEncode({
        'success': true,
        'data': {'id': 'rej_1', 'status': 'rejected'},
      });
    final rejected =
        await ds.rejectOrder(orderId: 'rej_1', token: 'jwt_tok');
    expect(client.lastMethod, 'PATCH');
    expect(
      client.lastUri.toString(),
      'https://chashibhai-backend-production.up.railway.app/api/v1/orders/rej_1/reject',
    );
    expect(rejected.status, OrderStatus.cancelled);
    expect(rejected.rawStatus, 'rejected');

    // 6. 400/404 validation error message is surfaced cleanly (not swallowed)
    client
      ..nextStatusCode = 400
      ..nextResponseBody = jsonEncode({
        'statusCode': 400,
        'message': ['Order must be dispatched before delivery'],
        'error': 'Bad Request',
      });
    expect(
      () => ds.deliverOrder(orderId: 'bad_ord', token: 'jwt_tok'),
      throwsA(
        predicate<Exception>(
          (e) => e.toString().contains('Order must be dispatched before delivery'),
        ),
      ),
    );
  });

  testWidgets('OrderDetailsScreen dispatches, delivers, and cancels orders',
      (tester) async {
    final fakeRepo = _FakeOrdersRepository();
    final orderProvider = OrderProvider(walletRepository: fakeRepo);
    final initialOrder = fakeRepo.sampleOrders.first;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider.value(value: orderProvider),
          ChangeNotifierProvider(create: (_) => ProductProvider()),
          ChangeNotifierProvider(create: (_) => ReviewProvider()),
        ],
        child: MaterialApp(home: OrderDetailsScreen(order: initialOrder)),
      ),
    );
    await tester.pumpAndSettle();

    expect(fakeRepo.lastOrderDetailId, initialOrder.id);
    expect(find.text('Mark as Dispatched'), findsOneWidget);
    expect(find.text('Cancel Order'), findsOneWidget);

    // Dispatch order
    await tester.ensureVisible(find.text('Mark as Dispatched'));
    await tester.tap(find.text('Mark as Dispatched'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark Dispatched'));
    await tester.pumpAndSettle();

    expect(fakeRepo.lastDispatchedId, initialOrder.id);
    expect(find.text('DISPATCHED'), findsOneWidget);
    expect(find.text('Mark as Delivered'), findsOneWidget);

    // Deliver order
    await tester.ensureVisible(find.text('Mark as Delivered'));
    await tester.tap(find.text('Mark as Delivered'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark Delivered'));
    await tester.pumpAndSettle();

    expect(fakeRepo.lastDeliveredId, initialOrder.id);
    expect(find.text('DELIVERED'), findsOneWidget);
  });

  testWidgets('OrderDetailsScreen cancels an active order', (tester) async {
    final fakeRepo = _FakeOrdersRepository();
    final orderProvider = OrderProvider(walletRepository: fakeRepo);
    final initialOrder = fakeRepo.sampleOrders.first;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider.value(value: orderProvider),
          ChangeNotifierProvider(create: (_) => ProductProvider()),
          ChangeNotifierProvider(create: (_) => ReviewProvider()),
        ],
        child: MaterialApp(home: OrderDetailsScreen(order: initialOrder)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Cancel Order'));
    await tester.tap(find.text('Cancel Order'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Cancel Order'));
    await tester.pumpAndSettle();

    expect(fakeRepo.lastCancelledId, initialOrder.id);
    expect(find.text('CANCELLED'), findsOneWidget);
    expect(find.text('Order Cancelled'), findsOneWidget);
  });
}
