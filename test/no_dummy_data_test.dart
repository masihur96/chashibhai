import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/features/admin/data/datasources/admin_remote_data_source.dart';
import 'package:chashibhai/features/admin/data/models/admin_dashboard_model.dart';
import 'package:chashibhai/features/admin/data/models/admin_user_model.dart';
import 'package:chashibhai/features/admin/presentation/providers/admin_user_provider.dart';
import 'package:chashibhai/features/buyer/data/models/create_bid_request_model.dart';
import 'package:chashibhai/features/buyer/data/models/create_demand_offer_request_model.dart';
import 'package:chashibhai/features/buyer/data/models/create_demand_request_model.dart';
import 'package:chashibhai/features/buyer/data/models/update_demand_request_model.dart';
import 'package:chashibhai/features/buyer/domain/repositories/buyer_repository.dart';
import 'package:chashibhai/features/buyer/presentation/state/demand_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/product_provider.dart';
import 'package:chashibhai/features/farmer/data/models/create_product_request_model.dart';
import 'package:chashibhai/features/farmer/data/models/update_product_request_model.dart';
import 'package:chashibhai/features/farmer/domain/repositories/farmer_repository.dart';
import 'package:chashibhai/features/order/data/datasources/review_remote_data_source.dart';
import 'package:chashibhai/features/order/data/models/create_review_request_model.dart';
import 'package:chashibhai/core/services/upload_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _ErrorHttpHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  void forEach(void Function(String name, List<String> values) action) {}
}

class _ErrorHttpResponse implements HttpClientResponse {
  @override
  final int statusCode;
  final String body;
  _ErrorHttpResponse(this.statusCode, this.body);
  @override
  Stream<S> transform<S>(StreamTransformer<List<int>, S> streamTransformer) =>
      Stream<List<int>>.value(utf8.encode(body)).transform(streamTransformer);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _ErrorHttpRequest implements HttpClientRequest {
  final int statusCode;
  final String body;
  @override
  int contentLength = 0;
  @override
  final HttpHeaders headers = _ErrorHttpHeaders();
  _ErrorHttpRequest(this.statusCode, this.body);
  @override
  void add(List<int> data) {}
  @override
  Future<HttpClientResponse> close() async =>
      _ErrorHttpResponse(statusCode, body);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _ErrorHttpClient implements HttpClient {
  final int statusCode;
  final String body;
  @override
  Duration? connectionTimeout;
  _ErrorHttpClient(this.statusCode, this.body);
  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _ErrorHttpRequest(statusCode, body);
  @override
  Future<HttpClientRequest> postUrl(Uri url) async =>
      _ErrorHttpRequest(statusCode, body);
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _ErrorHttpRequest(statusCode, body);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FailingAdminDataSource implements AdminRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  @override
  Future<AdminDashboardModel> getDashboardData({String? token}) async =>
      throw Exception('Dashboard API error');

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
  }) async {
    return AdminUsersResponseModel(
      users: [
        AdminUserModel(
          id: 'u_srv_1',
          name: 'Server User',
          phone: '01700000001',
          role: 'farmer',
          isVerified: false,
          isBanned: false,
          rating: 4.5,
          walletBalance: 0,
        ),
      ],
      total: 1,
      page: 1,
      limit: 20,
      totalPages: 1,
    );
  }

  @override
  Future<bool> verifyUser({
    required String userId,
    required bool isVerified,
    String? reason,
    String? token,
  }) async =>
      throw Exception('Server rejected verification');

  @override
  Future<bool> banUser({
    required String userId,
    required bool isBanned,
    String? reason,
    String? token,
  }) async =>
      throw Exception('Server rejected ban');
}

class _EmptyOrFailingBuyerRepo implements BuyerRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  bool shouldThrow = false;

  @override
  Future<List<Product>> getAvailableProducts({
    int page = 1,
    int limit = 20,
    String? category,
    String? search,
    String? token,
  }) async {
    if (shouldThrow) throw Exception('Server unavailable');
    return [];
  }

  @override
  Future<List<DemandPost>> getDemands({
    int? page,
    int? limit,
    String? tradeType,
    String? status,
    String? search,
    String? token,
  }) async {
    if (shouldThrow) throw Exception('Server unavailable');
    return [];
  }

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
  Future<bool> deleteDemand({
    required String demandId,
    String? token,
  }) async =>
      throw UnimplementedError();
  @override
  Future<List<Bid>> getBidsByProductId({
    required String productId,
    String? token,
  }) async =>
      [];
  @override
  Future<DemandPost> getDemandById({
    required String demandId,
    String? token,
  }) async =>
      throw UnimplementedError();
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
  Future<List<Negotiation>> getMyNegotiations({
    String? status,
    int page = 1,
    int limit = 20,
    String? token,
  }) async =>
      [];
  @override
  Future<Product?> getProductById({required String id, String? token}) async =>
      null;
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

class _StubFarmerRepo implements FarmerRepository {
  @override
  Future<Product> addProduct({
    required CreateProductRequestModel request,
    String? token,
  }) async =>
      throw UnimplementedError();
  @override
  Future<Product> getProductById({
    required String id,
    String? token,
  }) async =>
      throw UnimplementedError();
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
      [];
  @override
  Future<Product> updateProduct({
    required String id,
    required UpdateProductRequestModel request,
    String? token,
  }) async =>
      throw UnimplementedError();
  @override
  Future<bool> deleteProduct({required String id, String? token}) async =>
      false;
  @override
  Future<List<String>> uploadImages({
    required List<UploadFileItem> files,
    String? token,
  }) async =>
      [];
}

void main() {
  group('Server-only data guarantees (no dummy/static fallbacks)', () {
    test('ProductProvider and DemandProvider never inject MockData when empty or failing', () async {
      final buyerRepo = _EmptyOrFailingBuyerRepo();
      final farmerRepo = _StubFarmerRepo();
      final productProvider = ProductProvider(
        buyerRepository: buyerRepo,
        farmerRepository: farmerRepo,
      );
      final demandProvider = DemandProvider(buyerRepository: buyerRepo);

      final emptyProducts = await productProvider.fetchAvailableProducts();
      final emptyDemands = await demandProvider.fetchDemands();

      expect(emptyProducts, isEmpty);
      expect(emptyDemands, isEmpty);

      buyerRepo.shouldThrow = true;
      await productProvider.fetchAvailableProducts();
      await demandProvider.fetchDemands();

      expect(productProvider.products, isEmpty);
      expect(productProvider.availableProductsError, contains('Server unavailable'));
      expect(demandProvider.demands, isEmpty);
      expect(demandProvider.demandsError, contains('Server unavailable'));
    });

    test('AdminRemoteDataSourceImpl throws on server error instead of returning snapshot data', () async {
      final ds = AdminRemoteDataSourceImpl(
        client: _ErrorHttpClient(500, '{"message":"Internal error"}'),
      );

      await expectLater(
        () => ds.getDashboardData(token: 'tok'),
        throwsException,
      );
      await expectLater(
        () => ds.getUsers(token: 'tok'),
        throwsException,
      );
      await expectLater(
        () => ds.verifyUser(userId: 'u1', isVerified: true, token: 'tok'),
        throwsException,
      );
      await expectLater(
        () => ds.banUser(userId: 'u1', isBanned: true, token: 'tok'),
        throwsException,
      );
    });

    test('AdminUserProvider reverts optimistic update and returns false on error', () async {
      final provider = AdminUserProvider(dataSource: _FailingAdminDataSource());
      await provider.fetchUsers(token: 'tok');

      expect(provider.users.length, 1);
      expect(provider.users.first.isVerified, false);

      final verifyOk = await provider.verifyUser(
        userId: 'u_srv_1',
        isVerified: true,
        token: 'tok',
      );
      expect(verifyOk, false);
      expect(provider.users.first.isVerified, false);
      expect(provider.errorMessage, contains('Server rejected verification'));

      final banOk = await provider.banUser(
        userId: 'u_srv_1',
        isBanned: true,
        token: 'tok',
      );
      expect(banOk, false);
      expect(provider.users.first.isBanned, false);
      expect(provider.errorMessage, contains('Server rejected ban'));
    });

    test('ReviewRemoteDataSourceImpl throws on 404 instead of returning localFallbackReview', () async {
      final ds = ReviewRemoteDataSourceImpl(
        client: _ErrorHttpClient(404, '{"message":"Order not found"}'),
      );

      await expectLater(
        () => ds.createReview(
          request: const CreateReviewRequestModel(
            revieweeId: 'u2',
            orderId: 'o1',
            rating: 5.0,
          ),
          token: 'tok',
        ),
        throwsException,
      );
    });
  });
}
