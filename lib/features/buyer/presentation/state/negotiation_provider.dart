import 'package:flutter/material.dart';
import '../../../../core/models/models.dart';
import '../../../../services/notification_service.dart';
import '../../data/models/create_negotiation_request_model.dart';
import '../../data/repositories/buyer_repository_impl.dart';
import '../../domain/repositories/buyer_repository.dart';
import '../../domain/usecases/get_my_negotiations_usecase.dart';

class NegotiationProvider extends ChangeNotifier {
  List<Negotiation> _negotiations = [];
  final Map<String, List<Negotiation>> _productNegotiationsMap = {};
  Negotiation? _selectedNegotiation;
  bool _isLoading = false;
  bool _isProductNegotiationsLoading = false;
  bool _isDetailLoading = false;
  bool _isActionSubmitting = false;
  String? _errorMessage;
  String? _productNegotiationsError;
  String? _detailError;
  String _selectedStatus = 'All';
  String _searchQuery = '';

  final GetMyNegotiationsUseCase _getMyNegotiationsUseCase;
  final BuyerRepository _buyerRepository;

  NegotiationProvider({
    GetMyNegotiationsUseCase? getMyNegotiationsUseCase,
    BuyerRepository? buyerRepository,
  })  : _buyerRepository = buyerRepository ?? BuyerRepositoryImpl(),
        _getMyNegotiationsUseCase = getMyNegotiationsUseCase ??
            GetMyNegotiationsUseCase(buyerRepository ?? BuyerRepositoryImpl());

  List<Negotiation> get negotiations => _negotiations;
  List<Negotiation> getProductNegotiations(String productId) =>
      _productNegotiationsMap[productId] ?? const [];
  List<Negotiation> getDemandNegotiations(String demandId) {
    final matched = _negotiations
        .where((n) => n.demandId != null && n.demandId == demandId)
        .toList();
    matched.sort((a, b) {
      final aTime =
          a.updatedAt ?? a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime =
          b.updatedAt ?? b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bTime.compareTo(aTime);
    });
    return matched;
  }
  Negotiation? get selectedNegotiation => _selectedNegotiation;
  bool get isLoading => _isLoading;
  bool get isProductNegotiationsLoading => _isProductNegotiationsLoading;
  bool get isDetailLoading => _isDetailLoading;
  bool get isActionSubmitting => _isActionSubmitting;
  String? get errorMessage => _errorMessage;
  String? get productNegotiationsError => _productNegotiationsError;
  String? get detailError => _detailError;
  String get selectedStatus => _selectedStatus;
  String get searchQuery => _searchQuery;
  BuyerRepository get buyerRepository => _buyerRepository;

  void setSelectedStatus(String status) {
    _selectedStatus = status;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  List<Negotiation> get filteredNegotiations {
    return _negotiations.where((n) {
      // Filter by status
      final matchesStatus = _selectedStatus == 'All' ||
          n.status.name.toLowerCase() == _selectedStatus.toLowerCase();

      // Filter by search query
      final q = _searchQuery.toLowerCase().trim();
      final matchesSearch = q.isEmpty ||
          (n.productName?.toLowerCase().contains(q) ?? false) ||
          (n.farmerName?.toLowerCase().contains(q) ?? false) ||
          (n.message?.toLowerCase().contains(q) ?? false);

      return matchesStatus && matchesSearch;
    }).toList();
  }

  int get pendingCount =>
      _negotiations.where((n) => n.status == NegotiationStatus.pending).length;
  int get counteredCount =>
      _negotiations.where((n) => n.status == NegotiationStatus.countered).length;
  int get acceptedCount =>
      _negotiations.where((n) => n.status == NegotiationStatus.accepted).length;

  /// Fetches negotiations for a specific product using GET /api/v1/negotiations/product/{productId}
  Future<List<Negotiation>> fetchProductNegotiations({
    required String productId,
    String? token,
  }) async {
    _isProductNegotiationsLoading = true;
    _productNegotiationsError = null;
    notifyListeners();

    try {
      final fetched = await _buyerRepository.getNegotiationsByProductId(
        productId: productId,
        token: token,
      );
      fetched.sort((a, b) {
        final aTime = a.updatedAt ?? a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.updatedAt ?? b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      _productNegotiationsMap[productId] = fetched;
      _isProductNegotiationsLoading = false;
      notifyListeners();
      return fetched;
    } catch (e) {
      _isProductNegotiationsLoading = false;
      _productNegotiationsError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return getProductNegotiations(productId);
    }
  }

  /// Fetches the buyer's negotiations using GET /api/v1/negotiations/my
  Future<List<Negotiation>> fetchMyNegotiations({String? token}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final fetched = await _getMyNegotiationsUseCase(token: token);
      _negotiations = fetched;
      _isLoading = false;
      notifyListeners();
      return _negotiations;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return _negotiations;
    }
  }

  void acceptCounterOffer(String negotiationId) {
    final idx = _negotiations.indexWhere((n) => n.id == negotiationId);
    if (idx != -1) {
      final neg = _negotiations[idx];
      _negotiations[idx] = neg.copyWith(
        status: NegotiationStatus.accepted,
        offerPrice: neg.counterPrice ?? neg.offerPrice,
        updatedAt: DateTime.now(),
      );
      notifyListeners();
    }
  }

  void rejectNegotiation(String negotiationId) {
    final idx = _negotiations.indexWhere((n) => n.id == negotiationId);
    if (idx != -1) {
      _negotiations[idx] = _negotiations[idx].copyWith(
        status: NegotiationStatus.rejected,
        updatedAt: DateTime.now(),
      );
      notifyListeners();
    }
  }

  /// Creates a negotiation via POST /api/v1/negotiations
  Future<Negotiation> createNegotiation({
    required CreateNegotiationRequestModel request,
    String? productName,
    String? buyerName,
    String? token,
  }) async {
    _isActionSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final created = await _buyerRepository.createNegotiation(
        request: request,
        token: token,
      );
      _upsertNegotiation(created);
      _selectedNegotiation = created;
      _isActionSubmitting = false;
      notifyListeners();

      final isDemandNegotiation =
          (request.demandId != null && request.demandId!.isNotEmpty) ||
              (created.demandId != null && created.demandId!.isNotEmpty);
      final targetUserId = isDemandNegotiation
          ? (created.buyerId.isNotEmpty
              ? created.buyerId
              : (request.buyerId ?? ''))
          : (created.farmerId.isNotEmpty
              ? created.farmerId
              : (request.farmerId ?? ''));
      if (targetUserId.isNotEmpty) {
        final sender = (buyerName != null && buyerName.trim().isNotEmpty)
            ? buyerName.trim()
            : (isDemandNegotiation ? 'A farmer' : 'A buyer');
        final itemLabel = (productName != null && productName.trim().isNotEmpty)
            ? productName.trim()
            : (created.productName?.isNotEmpty == true
                ? created.productName!
                : (isDemandNegotiation ? 'your demand' : 'your product'));
        NotificationService()
            .sendPushNotification(
              title: 'New Price Negotiation 🤝',
              body:
                  '$sender offered ৳${request.amount.toStringAsFixed(0)} for $itemLabel.',
              userId: targetUserId,
              data: {
                'type': 'negotiation',
                'negotiationId': created.id,
                if (request.productId != null && request.productId!.isNotEmpty)
                  'productId': request.productId,
                if (request.demandId != null && request.demandId!.isNotEmpty)
                  'demandId': request.demandId,
              },
              authToken: token,
            )
            .ignore();
      }

      return created;
    } catch (e) {
      _isActionSubmitting = false;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Fetches full negotiation details via GET /api/v1/negotiations/{id}
  Future<Negotiation?> fetchNegotiationById({
    required String negotiationId,
    String? token,
  }) async {
    _isDetailLoading = true;
    _detailError = null;
    notifyListeners();

    try {
      final detail = await _buyerRepository.getNegotiationById(
        negotiationId: negotiationId,
        token: token,
      );
      final merged = _mergeWithExisting(detail);
      _selectedNegotiation = merged;
      _upsertNegotiation(merged);
      _isDetailLoading = false;
      notifyListeners();
      return merged;
    } catch (e) {
      _isDetailLoading = false;
      _detailError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  String _resolveCounterpartyUserId(
    Negotiation neg, {
    String? senderId,
    String? recipientUserId,
    bool defaultToBuyer = false,
  }) {
    final explicit = recipientUserId?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;

    final actor = senderId?.trim() ?? '';
    if (actor.isNotEmpty) {
      if (actor == neg.farmerId && neg.buyerId.isNotEmpty) {
        return neg.buyerId;
      }
      if (actor == neg.buyerId && neg.farmerId.isNotEmpty) {
        return neg.farmerId;
      }
    }

    if (defaultToBuyer) {
      return neg.buyerId.isNotEmpty ? neg.buyerId : neg.farmerId;
    }
    return neg.farmerId.isNotEmpty ? neg.farmerId : neg.buyerId;
  }

  /// Submits a counter offer via POST /api/v1/negotiations/{id}/offer
  Future<Negotiation> submitOffer({
    required String negotiationId,
    required double amount,
    double? quantity,
    String? note,
    String? senderId,
    String? recipientUserId,
    String? token,
  }) async {
    _isActionSubmitting = true;
    _detailError = null;
    notifyListeners();

    try {
      final updated = await _buyerRepository.submitNegotiationOffer(
        negotiationId: negotiationId,
        amount: amount,
        quantity: quantity,
        note: note,
        token: token,
      );
      final existingIdx = _negotiations.indexWhere((n) => n.id == negotiationId);
      final base = existingIdx != -1 ? _negotiations[existingIdx] : _selectedNegotiation;
      Negotiation merged = _mergeWithExisting(updated, base: base);
      if (merged.counterPrice == null && updated.counterPrice == null) {
        merged = merged.copyWith(counterPrice: amount);
      }
      if (quantity != null && updated.quantity == null) {
        merged = merged.copyWith(quantity: quantity);
      }
      if (note != null && note.trim().isNotEmpty && updated.message == null) {
        merged = merged.copyWith(message: note.trim());
      }
      _selectedNegotiation = merged;
      _upsertNegotiation(merged);
      _isActionSubmitting = false;
      notifyListeners();

      final targetUserId = _resolveCounterpartyUserId(
        merged,
        senderId: senderId,
        recipientUserId: recipientUserId,
      );
      if (targetUserId.isNotEmpty) {
        NotificationService()
            .sendPushNotification(
              title: 'New Counter Offer 💬',
              body:
                  'A new offer of ৳${amount.toStringAsFixed(0)} was submitted on ${merged.productName ?? 'negotiation'}.',
              userId: targetUserId,
              data: {
                'type': 'negotiation',
                'negotiationId': merged.id,
                'productId': merged.productId,
              },
              authToken: token,
            )
            .ignore();
      }

      return merged;
    } catch (e) {
      _isActionSubmitting = false;
      _detailError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Accepts a negotiation via PATCH /api/v1/negotiations/{id}/accept
  /// and notifies the counterparty (or alerts buyer wallet on insufficient balance).
  Future<Negotiation> acceptNegotiationDeal({
    required String negotiationId,
    String? senderId,
    String? recipientUserId,
    bool? actedByFarmer,
    String? buyerId,
    String? farmerId,
    String? productName,
    double? requiredAmount,
    String? token,
  }) async {
    _isActionSubmitting = true;
    _detailError = null;
    notifyListeners();

    try {
      final updated = await _buyerRepository.acceptNegotiation(
        negotiationId: negotiationId,
        token: token,
      );
      final existingIdx = _negotiations.indexWhere((n) => n.id == negotiationId);
      final base = existingIdx != -1 ? _negotiations[existingIdx] : _selectedNegotiation;
      var merged = _mergeWithExisting(updated, base: base);
      if (merged.status != NegotiationStatus.accepted) {
        merged = merged.copyWith(status: NegotiationStatus.accepted);
      }
      _selectedNegotiation = merged;
      _upsertNegotiation(merged);
      _isActionSubmitting = false;
      notifyListeners();

      final targetUserId = _resolveCounterpartyUserId(
        merged,
        senderId: senderId,
        recipientUserId: recipientUserId,
        defaultToBuyer: actedByFarmer ?? true,
      );
      if (targetUserId.isNotEmpty) {
        NotificationService()
            .sendPushNotification(
              title: 'Negotiation Accepted ✅',
              body:
                  'Your negotiation for ${merged.productName ?? 'the product'} was accepted!',
              userId: targetUserId,
              data: {
                'type': 'negotiation',
                'negotiationId': merged.id,
                'productId': merged.productId,
              },
              authToken: token,
            )
            .ignore();
      }

      return merged;
    } catch (e) {
      _isActionSubmitting = false;
      _detailError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();

      if (NotificationService.isInsufficientBalanceError(e)) {
        final existingIdx =
            _negotiations.indexWhere((n) => n.id == negotiationId);
        final cached = existingIdx != -1
            ? _negotiations[existingIdx]
            : _selectedNegotiation;
        final resolvedBuyerId = (buyerId != null && buyerId.isNotEmpty)
            ? buyerId
            : (cached?.buyerId ?? '');
        final resolvedFarmerId = (farmerId != null && farmerId.isNotEmpty)
            ? farmerId
            : (cached?.farmerId ?? '');
        final isActorFarmer = actedByFarmer ??
            (senderId != null &&
                senderId.isNotEmpty &&
                senderId == resolvedFarmerId);
        if (isActorFarmer && resolvedBuyerId.isNotEmpty) {
          NotificationService()
              .notifyInsufficientWalletBalance(
                receiverUserId: resolvedBuyerId,
                contextLabel:
                    productName ?? cached?.productName ?? 'negotiation',
                requiredAmount: requiredAmount ?? cached?.totalAmount,
                negotiationId: negotiationId,
                productId: cached?.productId,
                authToken: token,
              )
              .ignore();
        }
      }

      rethrow;
    }
  }

  /// Rejects a negotiation via PATCH /api/v1/negotiations/{id}/reject
  Future<Negotiation> rejectNegotiationDeal({
    required String negotiationId,
    String? senderId,
    String? recipientUserId,
    bool? actedByFarmer,
    String? token,
  }) async {
    _isActionSubmitting = true;
    _detailError = null;
    notifyListeners();

    try {
      final updated = await _buyerRepository.rejectNegotiation(
        negotiationId: negotiationId,
        token: token,
      );
      final existingIdx = _negotiations.indexWhere((n) => n.id == negotiationId);
      final base = existingIdx != -1 ? _negotiations[existingIdx] : _selectedNegotiation;
      var merged = _mergeWithExisting(updated, base: base);
      if (merged.status != NegotiationStatus.rejected) {
        merged = merged.copyWith(status: NegotiationStatus.rejected);
      }
      _selectedNegotiation = merged;
      _upsertNegotiation(merged);
      _isActionSubmitting = false;
      notifyListeners();

      final targetUserId = _resolveCounterpartyUserId(
        merged,
        senderId: senderId,
        recipientUserId: recipientUserId,
        defaultToBuyer: actedByFarmer ?? true,
      );
      if (targetUserId.isNotEmpty) {
        NotificationService()
            .sendPushNotification(
              title: 'Negotiation Declined',
              body:
                  'The negotiation for ${merged.productName ?? 'the product'} was declined.',
              userId: targetUserId,
              data: {
                'type': 'negotiation',
                'negotiationId': merged.id,
                'productId': merged.productId,
              },
              authToken: token,
            )
            .ignore();
      }

      return merged;
    } catch (e) {
      _isActionSubmitting = false;
      _detailError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  void _upsertNegotiation(Negotiation negotiation) {
    final idx = _negotiations.indexWhere((n) => n.id == negotiation.id);
    if (idx != -1) {
      _negotiations[idx] = negotiation;
    } else {
      _negotiations = [negotiation, ..._negotiations];
    }

    if (negotiation.productId.isNotEmpty) {
      final existingList = _productNegotiationsMap[negotiation.productId];
      if (existingList != null) {
        final updatedList = List<Negotiation>.from(existingList);
        final pIdx = updatedList.indexWhere((n) => n.id == negotiation.id);
        if (pIdx != -1) {
          updatedList[pIdx] = negotiation;
        } else {
          updatedList.insert(0, negotiation);
        }
        _productNegotiationsMap[negotiation.productId] = updatedList;
      }
    }
  }

  Negotiation _mergeWithExisting(Negotiation incoming, {Negotiation? base}) {
    final idx = _negotiations.indexWhere((n) => n.id == incoming.id);
    Negotiation? existing = base ?? (idx != -1 ? _negotiations[idx] : null);
    if (existing == null && incoming.productId.isNotEmpty) {
      final productList = _productNegotiationsMap[incoming.productId];
      if (productList != null) {
        final pIdx = productList.indexWhere((n) => n.id == incoming.id);
        if (pIdx != -1) {
          existing = productList[pIdx];
        }
      }
    }
    if (existing == null) return incoming;
    return existing.copyWith(
      id: incoming.id,
      productId: incoming.productId.isNotEmpty ? incoming.productId : existing.productId,
      demandId: incoming.demandId ?? existing.demandId,
      buyerId: incoming.buyerId.isNotEmpty ? incoming.buyerId : existing.buyerId,
      farmerId: incoming.farmerId.isNotEmpty ? incoming.farmerId : existing.farmerId,
      status: incoming.status,
      offerPrice: incoming.offerPrice ?? existing.offerPrice,
      initialAmount: incoming.initialAmount ?? existing.initialAmount,
      counterPrice: incoming.counterPrice ?? existing.counterPrice,
      quantity: incoming.quantity ?? existing.quantity,
      productName: incoming.productName ?? existing.productName,
      productImageUrl: incoming.productImageUrl ?? existing.productImageUrl,
      farmerName: incoming.farmerName ?? existing.farmerName,
      farmerAvatarUrl: incoming.farmerAvatarUrl ?? existing.farmerAvatarUrl,
      farmerPhone: incoming.farmerPhone ?? existing.farmerPhone,
      buyerName: incoming.buyerName ?? existing.buyerName,
      buyerAvatarUrl: incoming.buyerAvatarUrl ?? existing.buyerAvatarUrl,
      buyerPhone: incoming.buyerPhone ?? existing.buyerPhone,
      message: incoming.message ?? existing.message,
      latestOffer: incoming.latestOffer ?? existing.latestOffer,
      offers: incoming.offers.isNotEmpty ? incoming.offers : existing.offers,
      createdAt: incoming.createdAt ?? existing.createdAt,
      updatedAt: incoming.updatedAt ?? DateTime.now(),
    );
  }
}
