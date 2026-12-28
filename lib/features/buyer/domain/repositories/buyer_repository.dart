import '../../../../core/models/models.dart';
import '../../../../core/services/upload_service.dart';
import '../../data/models/create_demand_request_model.dart';
import '../../data/models/update_demand_request_model.dart';
import '../../data/models/create_bid_request_model.dart';
import '../../data/models/create_demand_offer_request_model.dart';
import '../../data/models/create_negotiation_request_model.dart';

abstract class BuyerRepository {
  Future<DemandPost> createDemand({
    required CreateDemandRequestModel request,
    String? token,
  });

  Future<List<String>> uploadImages({
    required List<UploadFileItem> files,
    String? token,
  });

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
  });

  Future<List<DemandPost>> getDemands({
    int? page,
    int? limit,
    String? tradeType,
    String? status,
    String? search,
    String? token,
  });

  Future<Bid> createBid({
    required CreateBidRequestModel request,
    String? token,
  });

  Future<List<Product>> getAvailableProducts({
    int page = 1,
    int limit = 20,
    String? category,
    String? search,
    String? token,
  });

  Future<Product?> getProductById({
    required String id,
    String? token,
  });

  Future<List<Bid>> getBidsByProductId({
    required String productId,
    String? token,
  });

  Future<List<Bid>> getMyBids({
    String? token,
  });

  Future<List<Negotiation>> getMyNegotiations({
    String? token,
  });

  Future<List<Negotiation>> getNegotiationsByProductId({
    required String productId,
    String? token,
  });

  Future<DemandOffer> submitDemandOffer({
    required String demandId,
    required CreateDemandOfferRequestModel request,
    String? token,
  });

  Future<List<DemandOffer>> getDemandOffers({
    required String demandId,
    String? token,
  });

  Future<DemandPost> getDemandById({
    required String demandId,
    String? token,
  });

  Future<AcceptDemandOfferResult> acceptDemandOffer({
    required String demandId,
    required String offerId,
    String? token,
  });

  Future<DemandPost> updateDemand({
    required String demandId,
    required UpdateDemandRequestModel request,
    String? token,
  });

  Future<bool> deleteDemand({
    required String demandId,
    String? token,
  });

  Future<Negotiation> createNegotiation({
    required CreateNegotiationRequestModel request,
    String? token,
  });

  Future<Negotiation> getNegotiationById({
    required String negotiationId,
    String? token,
  });

  Future<Negotiation> submitNegotiationOffer({
    required String negotiationId,
    required double amount,
    double? quantity,
    String? note,
    String? token,
  });

  Future<Negotiation> acceptNegotiation({
    required String negotiationId,
    String? token,
  });

  Future<Negotiation> rejectNegotiation({
    required String negotiationId,
    String? token,
  });

  Future<bool> cancelAuctionBid({
    required String productId,
    String? token,
  }) async =>
      false;

  Future<Map<String, dynamic>> closeAuction({
    required String productId,
    String? token,
  }) async =>
      const {};

  Future<Bid?> getAuctionWinner({
    required String productId,
    String? token,
  }) async =>
      null;

  Future<List<DirectoryUser>> getDirectoryUsers({
    required bool fetchBuyers,
    String? search,
    String? district,
    bool? isVerified,
    int page = 1,
    int limit = 20,
    String? token,
  }) async =>
      const [];
}
