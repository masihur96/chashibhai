import 'package:flutter/material.dart';
import '../../../../core/models/models.dart';
import '../../../../services/notification_service.dart';
import '../../../../core/services/upload_service.dart';
import '../../data/models/create_demand_request_model.dart';
import '../../data/models/update_demand_request_model.dart';
import '../../data/models/create_bid_request_model.dart';
import '../../data/repositories/buyer_repository_impl.dart';
import '../../domain/repositories/buyer_repository.dart';
import '../../domain/usecases/create_demand_usecase.dart';
import '../../domain/usecases/get_my_demands_usecase.dart';
import '../../domain/usecases/get_demands_usecase.dart';
import '../../domain/usecases/create_bid_usecase.dart';
import '../../domain/usecases/get_product_bids_usecase.dart';
import '../../domain/usecases/get_my_bids_usecase.dart';
import '../../domain/usecases/submit_demand_offer_usecase.dart';
import '../../domain/usecases/get_demand_offers_usecase.dart';
import '../../domain/usecases/get_demand_by_id_usecase.dart';
import '../../domain/usecases/accept_demand_offer_usecase.dart';
import '../../domain/usecases/update_demand_usecase.dart';
import '../../domain/usecases/delete_demand_usecase.dart';
import '../../data/models/create_demand_offer_request_model.dart';

class DemandProvider extends ChangeNotifier {
  List<DemandPost> _demands = [];
  List<DemandPost> _myDemands = [];
  List<Bid> _bids = [];
  List<Bid> _myBids = [];
  final Map<String, List<DemandOffer>> _demandOffersMap = {};
  final Map<String, DemandPost> _demandDetailsMap = {};
  bool _isLoading = false;
  bool _isDemandsLoading = false;
  bool _isMyDemandsLoading = false;
  bool _isPlacingBid = false;
  bool _isProductBidsLoading = false;
  bool _isMyBidsLoading = false;
  bool _isSubmittingOffer = false;
  bool _isOffersLoading = false;
  bool _isDemandDetailsLoading = false;
  bool _isAcceptingOffer = false;
  bool _isUpdatingDemand = false;
  bool _isDeletingDemand = false;
  String? _errorMessage;
  String? _demandsError;
  String? _myDemandsError;
  String? _bidError;
  String? _productBidsError;
  String? _myBidsError;
  String? _submitOfferError;
  String? _offersError;
  String? _demandDetailsError;
  String? _acceptOfferError;
  String? _updateDemandError;
  String? _deleteDemandError;
  String? _lastLoadedProductId;
  DemandOffer? _lastSubmittedOffer;
  AcceptDemandOfferResult? _lastAcceptedOfferResult;
  final List<DemandOffer> _myOffers = [];

  final CreateDemandUseCase _createDemandUseCase;
  final GetMyDemandsUseCase _getMyDemandsUseCase;
  final GetDemandsUseCase _getDemandsUseCase;
  final CreateBidUseCase _createBidUseCase;
  final GetProductBidsUseCase _getProductBidsUseCase;
  final GetMyBidsUseCase _getMyBidsUseCase;
  final SubmitDemandOfferUseCase _submitDemandOfferUseCase;
  final GetDemandOffersUseCase _getDemandOffersUseCase;
  final GetDemandByIdUseCase _getDemandByIdUseCase;
  final AcceptDemandOfferUseCase _acceptDemandOfferUseCase;
  final UpdateDemandUseCase _updateDemandUseCase;
  final DeleteDemandUseCase _deleteDemandUseCase;
  final BuyerRepository _buyerRepository;

  DemandProvider({
    CreateDemandUseCase? createDemandUseCase,
    GetMyDemandsUseCase? getMyDemandsUseCase,
    GetDemandsUseCase? getDemandsUseCase,
    CreateBidUseCase? createBidUseCase,
    GetProductBidsUseCase? getProductBidsUseCase,
    GetMyBidsUseCase? getMyBidsUseCase,
    SubmitDemandOfferUseCase? submitDemandOfferUseCase,
    GetDemandOffersUseCase? getDemandOffersUseCase,
    GetDemandByIdUseCase? getDemandByIdUseCase,
    AcceptDemandOfferUseCase? acceptDemandOfferUseCase,
    UpdateDemandUseCase? updateDemandUseCase,
    DeleteDemandUseCase? deleteDemandUseCase,
    BuyerRepository? buyerRepository,
  })  : _buyerRepository = buyerRepository ?? BuyerRepositoryImpl(),
        _createDemandUseCase = createDemandUseCase ??
            CreateDemandUseCase(buyerRepository ?? BuyerRepositoryImpl()),
        _getMyDemandsUseCase = getMyDemandsUseCase ??
            GetMyDemandsUseCase(buyerRepository ?? BuyerRepositoryImpl()),
        _getDemandsUseCase = getDemandsUseCase ??
            GetDemandsUseCase(buyerRepository ?? BuyerRepositoryImpl()),
        _createBidUseCase = createBidUseCase ??
            CreateBidUseCase(buyerRepository ?? BuyerRepositoryImpl()),
        _getProductBidsUseCase = getProductBidsUseCase ??
            GetProductBidsUseCase(buyerRepository ?? BuyerRepositoryImpl()),
        _getMyBidsUseCase = getMyBidsUseCase ??
            GetMyBidsUseCase(buyerRepository ?? BuyerRepositoryImpl()),
        _submitDemandOfferUseCase = submitDemandOfferUseCase ??
            SubmitDemandOfferUseCase(buyerRepository ?? BuyerRepositoryImpl()),
        _getDemandOffersUseCase = getDemandOffersUseCase ??
            GetDemandOffersUseCase(buyerRepository ?? BuyerRepositoryImpl()),
        _getDemandByIdUseCase = getDemandByIdUseCase ??
            GetDemandByIdUseCase(buyerRepository ?? BuyerRepositoryImpl()),
        _acceptDemandOfferUseCase = acceptDemandOfferUseCase ??
            AcceptDemandOfferUseCase(buyerRepository ?? BuyerRepositoryImpl()),
        _updateDemandUseCase = updateDemandUseCase ??
            UpdateDemandUseCase(buyerRepository ?? BuyerRepositoryImpl()),
        _deleteDemandUseCase = deleteDemandUseCase ??
            DeleteDemandUseCase(buyerRepository ?? BuyerRepositoryImpl());

  List<DemandPost> get demands => _demands;
  List<DemandPost> get myDemands => _myDemands;
  List<Bid> get bids => _bids;
  List<Bid> get myBids {
    final sorted = List<Bid>.from(_myBids);
    sorted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted;
  }
  bool get isLoading => _isLoading;
  bool get isDemandsLoading => _isDemandsLoading;
  bool get isMyDemandsLoading => _isMyDemandsLoading;
  bool get isPlacingBid => _isPlacingBid;
  bool get isProductBidsLoading => _isProductBidsLoading;
  bool get isMyBidsLoading => _isMyBidsLoading;
  String? get errorMessage => _errorMessage;
  String? get demandsError => _demandsError;
  String? get myDemandsError => _myDemandsError;
  String? get bidError => _bidError;
  String? get productBidsError => _productBidsError;
  String? get myBidsError => _myBidsError;
  bool get isSubmittingOffer => _isSubmittingOffer;
  String? get submitOfferError => _submitOfferError;
  bool get isOffersLoading => _isOffersLoading;
  String? get offersError => _offersError;
  bool get isDemandDetailsLoading => _isDemandDetailsLoading;
  String? get demandDetailsError => _demandDetailsError;
  bool get isAcceptingOffer => _isAcceptingOffer;
  String? get acceptOfferError => _acceptOfferError;
  bool get isUpdatingDemand => _isUpdatingDemand;
  String? get updateDemandError => _updateDemandError;
  bool get isDeletingDemand => _isDeletingDemand;
  String? get deleteDemandError => _deleteDemandError;
  AcceptDemandOfferResult? get lastAcceptedOfferResult => _lastAcceptedOfferResult;
  DemandOffer? get lastSubmittedOffer => _lastSubmittedOffer;
  List<DemandOffer> get myOffers => List.unmodifiable(_myOffers);
  String? get lastLoadedProductId => _lastLoadedProductId;
  BuyerRepository get buyerRepository => _buyerRepository;

  List<DemandOffer> getOffersForDemand(String demandId) =>
      _demandOffersMap[demandId] ?? [];

  DemandPost? getDemandDetail(String demandId) => _demandDetailsMap[demandId];

  void setDemands(List<DemandPost> demands) {
    _demands = demands;
    notifyListeners();
  }

  void setMyDemands(List<DemandPost> myDemands) {
    _myDemands = myDemands;
    notifyListeners();
  }

  void addDemand(DemandPost demand) {
    _demands.removeWhere((d) => d.id == demand.id);
    _demands.insert(0, demand);
    _myDemands.removeWhere((d) => d.id == demand.id);
    _myDemands.insert(0, demand);
    notifyListeners();
  }

  void setBids(List<Bid> bids) {
    _bids = bids;
    notifyListeners();
  }

  void addBid(Bid bid) {
    _bids.removeWhere((b) => b.id == bid.id);
    _bids.insert(0, bid);
    _bids.sort((a, b) => b.amount.compareTo(a.amount));
    notifyListeners();
  }

  List<Bid> getProductBids(String productId) {
    final list = _bids.where((b) => b.productId == productId).toList();
    list.sort((a, b) => b.amount.compareTo(a.amount));
    return list;
  }

  /// Fetches auction bids for a product using GET /api/v1/bids/product/{productId}
  Future<List<Bid>> fetchProductBids({
    required String productId,
    String? token,
  }) async {
    _isProductBidsLoading = true;
    _productBidsError = null;
    _lastLoadedProductId = productId;
    notifyListeners();

    try {
      final fetchedBids = await _getProductBidsUseCase(
        productId: productId,
        token: token,
      );
      // Sort bids highest amount first
      fetchedBids.sort((a, b) => b.amount.compareTo(a.amount));

      // Merge into _bids: remove existing for this product, insert fetched
      _bids.removeWhere((b) => b.productId == productId);
      _bids.insertAll(0, fetchedBids);
      _isProductBidsLoading = false;
      notifyListeners();
      return fetchedBids;
    } catch (e) {
      _isProductBidsLoading = false;
      _productBidsError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Fetches the buyer's bids using GET /api/v1/bids/my
  Future<List<Bid>> fetchMyBids({String? token}) async {
    _isMyBidsLoading = true;
    _myBidsError = null;
    notifyListeners();

    try {
      final fetched = await _getMyBidsUseCase(token: token);
      fetched.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _myBids = fetched;
      _isMyBidsLoading = false;
      notifyListeners();
      return _myBids;
    } catch (e) {
      _isMyBidsLoading = false;
      _myBidsError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return _myBids;
    }
  }

  /// Cancels the buyer's active bid on a product auction via POST /api/v1/auctions/{id}/bids/cancel
  Future<bool> cancelAuctionBid({
    required String productId,
    String? token,
  }) async {
    _isPlacingBid = true;
    _bidError = null;
    notifyListeners();
    try {
      final ok = await _buyerRepository.cancelAuctionBid(
        productId: productId,
        token: token,
      );
      if (ok) {
        _myBids.removeWhere((b) => b.productId == productId);
        _bids.removeWhere((b) => b.productId == productId);
      }
      _isPlacingBid = false;
      notifyListeners();
      return ok;
    } catch (e) {
      _isPlacingBid = false;
      _bidError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Closes an auction via POST /api/v1/auctions/{id}/close (farmer owner)
  Future<Map<String, dynamic>> closeAuction({
    required String productId,
    String? token,
  }) async {
    _isPlacingBid = true;
    _bidError = null;
    notifyListeners();
    try {
      final result = await _buyerRepository.closeAuction(
        productId: productId,
        token: token,
      );
      _isPlacingBid = false;
      notifyListeners();
      return result;
    } catch (e) {
      _isPlacingBid = false;
      _bidError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Fetches the winning bid for a completed product auction
  Future<Bid?> fetchAuctionWinner({
    required String productId,
    String? token,
  }) async {
    try {
      return await _buyerRepository.getAuctionWinner(
        productId: productId,
        token: token,
      );
    } catch (_) {
      return null;
    }
  }

  /// Places a bid using POST /api/v1/bids
  Future<Bid> placeBid({
    required String productId,
    required double amount,
    double? reservedAmount,
    String? farmerId,
    String? productName,
    String? buyerName,
    String? previousHighestBidderId,
    double? previousHighestAmount,
    String? token,
  }) async {
    _isPlacingBid = true;
    _bidError = null;
    notifyListeners();

    final existingProductBids =
        _bids.where((b) => b.productId == productId).toList()
          ..sort((a, b) => b.amount.compareTo(a.amount));
    final prevHighest =
        existingProductBids.isNotEmpty ? existingProductBids.first : null;
    final outbidUserId = (previousHighestBidderId != null &&
            previousHighestBidderId.isNotEmpty)
        ? previousHighestBidderId
        : (prevHighest?.buyerId ?? '');
    final prevHighestAmount = previousHighestAmount ?? prevHighest?.amount;

    try {
      final newBid = await _createBidUseCase(
        request: CreateBidRequestModel(
          productId: productId,
          amount: amount,
          reservedAmount: reservedAmount,
        ),
        token: token,
      );
      addBid(newBid);
      _myBids.removeWhere((b) => b.id == newBid.id);
      _myBids.insert(0, newBid);
      _isPlacingBid = false;
      notifyListeners();

      final itemLabel =
          (productName != null && productName.trim().isNotEmpty)
              ? productName.trim()
              : 'this auction';

      if (farmerId != null &&
          farmerId.isNotEmpty &&
          farmerId != newBid.buyerId) {
        final bidder = (buyerName != null && buyerName.trim().isNotEmpty)
            ? buyerName.trim()
            : 'A buyer';
        NotificationService()
            .sendPushNotification(
              title: 'New Auction Bid 🔨',
              body:
                  '$bidder placed a bid of ৳${amount.toStringAsFixed(0)} on $itemLabel.',
              userId: farmerId,
              data: {
                'type': 'bid',
                'productId': productId,
                'bidId': newBid.id,
              },
              authToken: token,
            )
            .ignore();
      }

      if (outbidUserId.isNotEmpty &&
          outbidUserId != newBid.buyerId &&
          outbidUserId != farmerId &&
          (prevHighestAmount == null || amount > prevHighestAmount)) {
        NotificationService()
            .sendPushNotification(
              title: 'Outbid Alert 🔔',
              body:
                  'A higher bid of ৳${amount.toStringAsFixed(0)} was placed on $itemLabel. Bid higher to reclaim the lead!',
              userId: outbidUserId,
              data: {
                'type': 'outbid',
                'productId': productId,
                'bidId': newBid.id,
              },
              authToken: token,
            )
            .ignore();
      }

      return newBid;
    } catch (e) {
      _isPlacingBid = false;
      _bidError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Uploads demand product images using POST /api/v1/upload
  Future<List<String>> uploadImages({
    required List<UploadFileItem> files,
    String? token,
  }) async {
    return await _buyerRepository.uploadImages(
      files: files,
      token: token,
    );
  }

  /// Default token from user's latest cURL specification
  static const String defaultMyDemandsCurlToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIzOTVlMjQzOS0wOTlmLTQxZGEtYTczOS0wMTlmNWEwOGU1MDQiLCJwaG9uZSI6Ijg4MDE0MDcwNzAzMTEiLCJlbWFpbCI6IiIsInJvbGUiOiJidXllciIsImlhdCI6MTc5NTI0MzEwNSwiZXhwIjoxNzk1MjQ0MDA1fQ.BtzvQslgjVYxDxLMLX1w_QmrRcZCI6acecmsbrvzByk';

  /// Fetches the buyer's own demands using GET /api/v1/demands/my
  Future<List<DemandPost>> fetchMyDemands({
    int page = 1,
    int limit = 30,
    String? search,
    String? productName,
    double? minPrice,
    double? maxPrice,
    String? tradeType,
    String? status,
    String? token,
  }) async {
    _isMyDemandsLoading = true;
    _myDemandsError = null;
    notifyListeners();

    try {
      final fetched = await _getMyDemandsUseCase(
        page: page,
        limit: limit,
        search: search,
        productName: productName,
        minPrice: minPrice,
        maxPrice: maxPrice,
        tradeType: tradeType,
        status: status,
        token: token,
      );
      _myDemands = fetched;
      return fetched;
    } catch (e) {
      _myDemandsError = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      _isMyDemandsLoading = false;
      notifyListeners();
    }
  }

  /// Fetches public buyer demands using GET /api/v1/demands
  Future<List<DemandPost>> fetchDemands({
    int? page,
    int? limit,
    String? tradeType,
    String? status,
    String? search,
    String? token,
  }) async {
    _isDemandsLoading = true;
    _demandsError = null;
    notifyListeners();

    try {
      final fetched = await _getDemandsUseCase(
        page: page,
        limit: limit,
        tradeType: tradeType,
        status: status,
        search: search,
        token: token,
      );
      _demands = fetched;
      return _demands;
    } catch (e) {
      _demandsError = e.toString().replaceFirst('Exception: ', '');
      return _demands;
    } finally {
      _isDemandsLoading = false;
      notifyListeners();
    }
  }

  /// Creates a new demand using POST /api/v1/demands
  Future<DemandPost> createDemand({
    required CreateDemandRequestModel request,
    String? token,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final newDemand = await _createDemandUseCase(
        request: request,
        token: token,
      );
      addDemand(newDemand);
      _isLoading = false;
      notifyListeners();
      return newDemand;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Submits an offer on an active demand post using POST /api/v1/demands/{demandId}/offer
  Future<DemandOffer> submitDemandOffer({
    required String demandId,
    required double offerPrice,
    String? note,
    String? token,
  }) async {
    _isSubmittingOffer = true;
    _submitOfferError = null;
    notifyListeners();

    try {
      final newOffer = await _submitDemandOfferUseCase(
        demandId: demandId,
        request: CreateDemandOfferRequestModel(
          offerPrice: offerPrice,
          note: note,
        ),
        token: token,
      );
      _lastSubmittedOffer = newOffer;
      _myOffers.removeWhere((o) => o.id == newOffer.id);
      _myOffers.insert(0, newOffer);
      _isSubmittingOffer = false;
      notifyListeners();

      final targetDemand = _demandDetailsMap[demandId] ??
          _demands.cast<DemandPost?>().firstWhere(
                (d) => d?.id == demandId,
                orElse: () => null,
              );
      if (targetDemand != null && targetDemand.buyerId.isNotEmpty) {
        NotificationService()
            .sendPushNotification(
              title: 'New Offer on Your Demand 📦',
              body:
                  'A farmer submitted an offer of ৳${offerPrice.toStringAsFixed(0)} for ${targetDemand.productName}.',
              userId: targetDemand.buyerId,
              data: {
                'type': 'demand',
                'demandId': demandId,
                'offerId': newOffer.id,
              },
              authToken: token,
            )
            .ignore();
      }

      return newOffer;
    } catch (e) {
      _isSubmittingOffer = false;
      _submitOfferError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Fetches offers submitted for a demand using GET /api/v1/demands/{demandId}/offers
  Future<List<DemandOffer>> fetchDemandOffers({
    required String demandId,
    String? token,
  }) async {
    _isOffersLoading = true;
    _offersError = null;
    notifyListeners();

    try {
      final offers = await _getDemandOffersUseCase(
        demandId: demandId,
        token: token,
      );
      // Sort offers lowest price first by default
      offers.sort((a, b) => a.offerPrice.compareTo(b.offerPrice));
      _demandOffersMap[demandId] = offers;
      _isOffersLoading = false;
      notifyListeners();
      return offers;
    } catch (e) {
      _isOffersLoading = false;
      _offersError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Fetches single demand details using GET /api/v1/demands/{demandId}
  Future<DemandPost> fetchDemandById({
    required String demandId,
    String? token,
  }) async {
    _isDemandDetailsLoading = true;
    _demandDetailsError = null;
    notifyListeners();

    try {
      final demand = await _getDemandByIdUseCase(
        demandId: demandId,
        token: token,
      );
      _demandDetailsMap[demandId] = demand;
      // Also update in _demands or _myDemands if already exists
      final idx = _myDemands.indexWhere((d) => d.id == demand.id);
      if (idx != -1) {
        _myDemands[idx] = demand;
      }
      final dIdx = _demands.indexWhere((d) => d.id == demand.id);
      if (dIdx != -1) {
        _demands[dIdx] = demand;
      }
      _isDemandDetailsLoading = false;
      notifyListeners();
      return demand;
    } catch (e) {
      _isDemandDetailsLoading = false;
      _demandDetailsError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Accepts an offer on a demand post using POST /api/v1/demands/{demandId}/offers/{offerId}/accept
  Future<AcceptDemandOfferResult> acceptDemandOffer({
    required String demandId,
    required String offerId,
    String? token,
  }) async {
    _isAcceptingOffer = true;
    _acceptOfferError = null;
    notifyListeners();

    try {
      final result = await _acceptDemandOfferUseCase(
        demandId: demandId,
        offerId: offerId,
        token: token,
      );
      _lastAcceptedOfferResult = result;

      // Update cached demand status to fulfilled
      if (_demandDetailsMap.containsKey(demandId)) {
        _demandDetailsMap[demandId] = _demandDetailsMap[demandId]!.copyWith(
          status: DemandStatus.fulfilled,
        );
      }

      final acceptedOffer = (_demandOffersMap[demandId] ?? const <DemandOffer>[])
          .cast<DemandOffer?>()
          .firstWhere((o) => o?.id == offerId, orElse: () => null);
      final targetFarmerId =
          acceptedOffer?.farmerId ?? result.order?['farmerId']?.toString();
      final orderProductName =
          result.order?['productName']?.toString() ?? 'the demand';
      final orderId = result.order?['id']?.toString();
      if (targetFarmerId != null && targetFarmerId.isNotEmpty) {
        NotificationService()
            .sendPushNotification(
              title: 'Demand Offer Accepted ✅',
              body: 'Your offer for $orderProductName was accepted!',
              userId: targetFarmerId,
              data: {
                'type': 'order',
                'demandId': demandId,
                'offerId': offerId,
                if (orderId != null && orderId.isNotEmpty) 'orderId': orderId,
              },
              authToken: token,
            )
            .ignore();
      }
      final myDemIdx = _myDemands.indexWhere((d) => d.id == demandId);
      if (myDemIdx != -1) {
        _myDemands[myDemIdx] = _myDemands[myDemIdx].copyWith(
          status: DemandStatus.fulfilled,
        );
      }
      final demIdx = _demands.indexWhere((d) => d.id == demandId);
      if (demIdx != -1) {
        _demands[demIdx] = _demands[demIdx].copyWith(
          status: DemandStatus.fulfilled,
        );
      }

      _isAcceptingOffer = false;
      notifyListeners();
      return result;
    } catch (e) {
      _isAcceptingOffer = false;
      _acceptOfferError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Updates a demand using PATCH /api/v1/demands/{demandId}
  Future<DemandPost> updateDemand({
    required String demandId,
    required UpdateDemandRequestModel request,
    String? token,
  }) async {
    _isUpdatingDemand = true;
    _updateDemandError = null;
    notifyListeners();

    try {
      final updated = await _updateDemandUseCase(
        demandId: demandId,
        request: request,
        token: token,
      );

      final myIdx = _myDemands.indexWhere((d) => d.id == demandId);
      if (myIdx != -1) {
        _myDemands[myIdx] = updated.copyWith(
          offersCount: updated.offersCount ?? _myDemands[myIdx].offersCount,
        );
      }

      final allIdx = _demands.indexWhere((d) => d.id == demandId);
      if (allIdx != -1) {
        _demands[allIdx] = updated.copyWith(
          offersCount: updated.offersCount ?? _demands[allIdx].offersCount,
        );
      }

      if (_demandDetailsMap.containsKey(demandId)) {
        _demandDetailsMap[demandId] = updated;
      }

      _isUpdatingDemand = false;
      notifyListeners();
      return updated;
    } catch (e) {
      _isUpdatingDemand = false;
      _updateDemandError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Deletes a demand using DELETE /api/v1/demands/{demandId}
  Future<bool> deleteDemand({
    required String demandId,
    String? token,
  }) async {
    _isDeletingDemand = true;
    _deleteDemandError = null;
    notifyListeners();

    try {
      final success = await _deleteDemandUseCase(
        demandId: demandId,
        token: token,
      );

      if (success) {
        _myDemands.removeWhere((d) => d.id == demandId);
        _demands.removeWhere((d) => d.id == demandId);
        _demandDetailsMap.remove(demandId);
        _demandOffersMap.remove(demandId);
      }

      _isDeletingDemand = false;
      notifyListeners();
      return success;
    } catch (e) {
      _isDeletingDemand = false;
      _deleteDemandError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }
}

