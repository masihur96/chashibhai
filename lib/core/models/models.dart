enum UserRole { farmer, buyer, admin }

enum TradeType { auction, negotiation, both }

enum NegotiationStatus { pending, accepted, rejected, countered }

enum DemandStatus { active, expired, fulfilled }

enum OrderStatus { confirmed, dispatched, delivered, cancelled }

enum TransactionType {
  deposit,
  bidReservation,
  reservationRelease,
  escrow,
  release,
  refund,
  commission,
  withdrawal,
}

enum EscrowPaymentStatus {
  notReserved,
  reserved,
  locked,
  released,
  refunded,
  disputed;

  String get apiValue {
    switch (this) {
      case EscrowPaymentStatus.notReserved:
        return 'NOT_RESERVED';
      case EscrowPaymentStatus.reserved:
        return 'RESERVED';
      case EscrowPaymentStatus.locked:
        return 'LOCKED';
      case EscrowPaymentStatus.released:
        return 'RELEASED';
      case EscrowPaymentStatus.refunded:
        return 'REFUNDED';
      case EscrowPaymentStatus.disputed:
        return 'DISPUTED';
    }
  }

  String get description {
    switch (this) {
      case EscrowPaymentStatus.notReserved:
        return 'No funds have been reserved or locked for this order yet.';
      case EscrowPaymentStatus.reserved:
        return 'Your funds are temporarily reserved for this auction bid.';
      case EscrowPaymentStatus.locked:
        return 'Your payment is secured in Escrow for this order.';
      case EscrowPaymentStatus.released:
        return 'Payment has been released to the Farmer.';
      case EscrowPaymentStatus.refunded:
        return 'Your payment has been refunded.';
      case EscrowPaymentStatus.disputed:
        return 'Payment is temporarily held while the dispute is being reviewed.';
    }
  }

  static EscrowPaymentStatus fromString(String? raw) {
    final s = (raw ?? '').trim().toUpperCase().replaceAll('-', '_');
    switch (s) {
      case 'RESERVED':
      case 'BID_RESERVED':
        return EscrowPaymentStatus.reserved;
      case 'LOCKED':
      case 'ESCROW_LOCKED':
      case 'IN_ESCROW':
      case 'ACTIVE':
        return EscrowPaymentStatus.locked;
      case 'RELEASED':
      case 'SETTLED':
      case 'COMPLETED':
        return EscrowPaymentStatus.released;
      case 'REFUNDED':
      case 'CANCELLED':
        return EscrowPaymentStatus.refunded;
      case 'DISPUTED':
      case 'DISPUTE':
      case 'HELD':
        return EscrowPaymentStatus.disputed;
      case 'NOT_RESERVED':
      case 'NONE':
      default:
        return EscrowPaymentStatus.notReserved;
    }
  }
}

class AppUser {
  final String id;
  final String name;
  final UserRole role;
  final String phone;
  final double rating;
  final double walletBalance;
  final bool isVerified;
  final String? email;
  final String? avatarUrl;
  final String? district;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String? nidNumber;
  final String? nidFrontUrl;
  final String? nidBackUrl;
  final String? kycStatus;

  AppUser({
    required this.id,
    required this.name,
    required this.role,
    required this.phone,
    this.rating = 0.0,
    this.walletBalance = 0.0,
    this.isVerified = false,
    this.email,
    this.avatarUrl,
    this.district,
    this.address,
    this.latitude,
    this.longitude,
    this.nidNumber,
    this.nidFrontUrl,
    this.nidBackUrl,
    this.kycStatus,
  });

  AppUser copyWith({
    String? id,
    String? name,
    UserRole? role,
    String? phone,
    double? rating,
    double? walletBalance,
    bool? isVerified,
    String? email,
    String? avatarUrl,
    String? district,
    String? address,
    double? latitude,
    double? longitude,
    String? nidNumber,
    String? nidFrontUrl,
    String? nidBackUrl,
    String? kycStatus,
  }) {
    return AppUser(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      rating: rating ?? this.rating,
      walletBalance: walletBalance ?? this.walletBalance,
      isVerified: isVerified ?? this.isVerified,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      district: district ?? this.district,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      nidNumber: nidNumber ?? this.nidNumber,
      nidFrontUrl: nidFrontUrl ?? this.nidFrontUrl,
      nidBackUrl: nidBackUrl ?? this.nidBackUrl,
      kycStatus: kycStatus ?? this.kycStatus,
    );
  }
}

class Product {
  final String id;
  final String farmerId;
  final String productName;
  final String imageUrl;
  final List<String> imageUrls;
  final double quantity; // In KG or Tons
  final String unit;
  final double minimumPrice;
  final TradeType tradeType;
  final DateTime startTime;
  final DateTime endTime;
  final String category;
  final String? grade;
  final String? gradeDescription;
  final String status;
  final String? farmerName;
  final String? farmerPhone;
  final double? farmerRating;
  final String? farmerAvatarUrl;
  final String? farmerDistrict;

  Product({
    required this.id,
    required this.farmerId,
    required this.productName,
    required this.imageUrl,
    this.imageUrls = const [],
    required this.quantity,
    this.unit = 'KG',
    required this.minimumPrice,
    required this.tradeType,
    required this.startTime,
    required this.endTime,
    required this.category,
    this.grade,
    this.gradeDescription,
    this.status = 'active',
    this.farmerName,
    this.farmerPhone,
    this.farmerRating,
    this.farmerAvatarUrl,
    this.farmerDistrict,
  });

  Product copyWith({
    String? id,
    String? farmerId,
    String? productName,
    String? imageUrl,
    List<String>? imageUrls,
    double? quantity,
    String? unit,
    double? minimumPrice,
    TradeType? tradeType,
    DateTime? startTime,
    DateTime? endTime,
    String? category,
    String? grade,
    String? gradeDescription,
    String? status,
    String? farmerName,
    String? farmerPhone,
    double? farmerRating,
    String? farmerAvatarUrl,
    String? farmerDistrict,
  }) {
    return Product(
      id: id ?? this.id,
      farmerId: farmerId ?? this.farmerId,
      productName: productName ?? this.productName,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      minimumPrice: minimumPrice ?? this.minimumPrice,
      tradeType: tradeType ?? this.tradeType,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      category: category ?? this.category,
      grade: grade ?? this.grade,
      gradeDescription: gradeDescription ?? this.gradeDescription,
      status: status ?? this.status,
      farmerName: farmerName ?? this.farmerName,
      farmerPhone: farmerPhone ?? this.farmerPhone,
      farmerRating: farmerRating ?? this.farmerRating,
      farmerAvatarUrl: farmerAvatarUrl ?? this.farmerAvatarUrl,
      farmerDistrict: farmerDistrict ?? this.farmerDistrict,
    );
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    TradeType parseTradeType(dynamic val) {
      final str = val?.toString().toLowerCase();
      if (str == 'auction') return TradeType.auction;
      if (str == 'negotiation') return TradeType.negotiation;
      return TradeType.both;
    }

    DateTime parseDate(dynamic val, DateTime fallback) {
      if (val == null) return fallback;
      return DateTime.tryParse(val.toString()) ?? fallback;
    }

    double parseDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? 0.0;
    }

    List<String> parseUrls(dynamic val) {
      if (val is List) {
        return val
            .map((e) => e.toString())
            .where((s) => s.isNotEmpty && s != 'string')
            .toList();
      }
      return [];
    }

    double? parseNullableDouble(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString());
    }

    String? parseOptionalString(dynamic val) {
      if (val == null) return null;
      final str = val.toString().trim();
      if (str.isEmpty || str.toLowerCase() == 'null') return null;
      return str;
    }

    final farmerMap = json['farmer'] is Map
        ? Map<String, dynamic>.from(json['farmer'] as Map)
        : null;

    final parsedUrls = parseUrls(json['imageUrls'] ?? json['image_urls'] ?? json['images']);
    final primaryImg = (json['imageUrl'] ??
            json['image_url'] ??
            (json['image'] != null && json['image'] != 'string' ? json['image'] : null) ??
            (json['file'] != null && json['file'] != 'string' ? json['file'] : null) ??
            (parsedUrls.isNotEmpty ? parsedUrls.first : ''))
        .toString();

    return Product(
      id: (json['id'] ?? json['_id'] ?? 'p_${DateTime.now().millisecondsSinceEpoch}').toString(),
      farmerId: (json['farmerId'] ??
              json['farmer_id'] ??
              json['userId'] ??
              json['user_id'] ??
              farmerMap?['id'] ??
              '')
          .toString(),
      productName: (json['productName'] ?? json['product_name'] ?? json['name'] ?? '').toString(),
      imageUrl: primaryImg,
      imageUrls: parsedUrls.isNotEmpty ? parsedUrls : (primaryImg.isNotEmpty ? [primaryImg] : const []),
      quantity: parseDouble(json['quantity']),
      unit: (json['unit'] ?? 'KG').toString(),
      minimumPrice: parseDouble(json['minimumPrice'] ?? json['minimum_price']),
      tradeType: parseTradeType(json['tradeType'] ?? json['trade_type']),
      startTime: parseDate(json['startTime'] ?? json['start_time'], DateTime.now()),
      endTime: parseDate(json['endTime'] ?? json['end_time'], DateTime.now().add(const Duration(days: 7))),
      category: (json['category'] ?? '').toString(),
      grade: parseOptionalString(json['grade']),
      gradeDescription: parseOptionalString(
        json['gradeDescription'] ?? json['grade_description'],
      ),
      status: (json['status'] ?? 'active').toString(),
      farmerName: parseOptionalString(
        farmerMap?['name'] ?? json['farmerName'] ?? json['farmer_name'],
      ),
      farmerPhone: parseOptionalString(
        farmerMap?['phone'] ?? json['farmerPhone'] ?? json['farmer_phone'],
      ),
      farmerRating: parseNullableDouble(
        farmerMap?['rating'] ?? json['farmerRating'] ?? json['farmer_rating'],
      ),
      farmerAvatarUrl: parseOptionalString(
        farmerMap?['avatarUrl'] ??
            farmerMap?['avatar_url'] ??
            json['farmerAvatarUrl'] ??
            json['farmer_avatar_url'],
      ),
      farmerDistrict: parseOptionalString(
        farmerMap?['district'] ?? json['farmerDistrict'] ?? json['farmer_district'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    String tradeTypeString;
    switch (tradeType) {
      case TradeType.auction:
        tradeTypeString = 'auction';
        break;
      case TradeType.negotiation:
        tradeTypeString = 'negotiation';
        break;
      case TradeType.both:
        tradeTypeString = 'both';
        break;
    }

    final effectiveUrls = imageUrls.isNotEmpty ? imageUrls : (imageUrl.isNotEmpty ? [imageUrl] : <String>[]);
    final hasFarmerMeta = farmerName != null ||
        farmerPhone != null ||
        farmerRating != null ||
        farmerAvatarUrl != null ||
        farmerDistrict != null;

    return {
      'id': id,
      'farmerId': farmerId,
      'farmer_id': farmerId,
      'productName': productName,
      'product_name': productName,
      'quantity': quantity,
      'unit': unit,
      'minimumPrice': minimumPrice,
      'minimum_price': minimumPrice,
      'tradeType': tradeTypeString,
      'trade_type': tradeTypeString,
      'category': category,
      if (grade != null && grade!.isNotEmpty) 'grade': grade,
      if (gradeDescription != null && gradeDescription!.isNotEmpty) ...{
        'gradeDescription': gradeDescription,
        'grade_description': gradeDescription,
      },
      'startTime': startTime.toUtc().toIso8601String(),
      'start_time': startTime.toUtc().toIso8601String(),
      'endTime': endTime.toUtc().toIso8601String(),
      'end_time': endTime.toUtc().toIso8601String(),
      'imageUrl': imageUrl,
      'image_url': imageUrl,
      'imageUrls': effectiveUrls,
      'image_urls': effectiveUrls,
      'images': effectiveUrls,
      'status': status,
      if (hasFarmerMeta)
        'farmer': {
          'id': farmerId,
          if (farmerName != null) 'name': farmerName,
          if (farmerPhone != null) 'phone': farmerPhone,
          if (farmerRating != null) 'rating': farmerRating,
          if (farmerAvatarUrl != null) 'avatarUrl': farmerAvatarUrl,
          if (farmerDistrict != null) 'district': farmerDistrict,
        },
    };
  }
}

class Bid {
  final String id;
  final String productId;
  final String buyerId;
  final double amount;
  final DateTime createdAt;
  final String? bidderName;
  final String? bidderAvatarUrl;
  final String? status;
  final String? productName;
  final String? productImageUrl;
  final String? productUnit;
  final double? productMinimumPrice;
  final DateTime? productEndTime;
  final double? currentHighestBid;
  final bool? isWinning;
  final double? reservedAmount;
  final String? reservationStatus;
  final String? escrowId;
  final String? escrowStatus;
  final String? orderId;
  final bool? auctionEnded;

  Bid({
    required this.id,
    required this.productId,
    required this.buyerId,
    required this.amount,
    required this.createdAt,
    this.bidderName,
    this.bidderAvatarUrl,
    this.status = 'active',
    this.productName,
    this.productImageUrl,
    this.productUnit,
    this.productMinimumPrice,
    this.productEndTime,
    this.currentHighestBid,
    this.isWinning,
    this.reservedAmount,
    this.reservationStatus,
    this.escrowId,
    this.escrowStatus,
    this.orderId,
    this.auctionEnded,
  });

  Bid copyWith({
    String? id,
    String? productId,
    String? buyerId,
    double? amount,
    DateTime? createdAt,
    String? bidderName,
    String? bidderAvatarUrl,
    String? status,
    String? productName,
    String? productImageUrl,
    String? productUnit,
    double? productMinimumPrice,
    DateTime? productEndTime,
    double? currentHighestBid,
    bool? isWinning,
    double? reservedAmount,
    String? reservationStatus,
    String? escrowId,
    String? escrowStatus,
    String? orderId,
    bool? auctionEnded,
  }) {
    return Bid(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      buyerId: buyerId ?? this.buyerId,
      amount: amount ?? this.amount,
      createdAt: createdAt ?? this.createdAt,
      bidderName: bidderName ?? this.bidderName,
      bidderAvatarUrl: bidderAvatarUrl ?? this.bidderAvatarUrl,
      status: status ?? this.status,
      productName: productName ?? this.productName,
      productImageUrl: productImageUrl ?? this.productImageUrl,
      productUnit: productUnit ?? this.productUnit,
      productMinimumPrice: productMinimumPrice ?? this.productMinimumPrice,
      productEndTime: productEndTime ?? this.productEndTime,
      currentHighestBid: currentHighestBid ?? this.currentHighestBid,
      isWinning: isWinning ?? this.isWinning,
      reservedAmount: reservedAmount ?? this.reservedAmount,
      reservationStatus: reservationStatus ?? this.reservationStatus,
      escrowId: escrowId ?? this.escrowId,
      escrowStatus: escrowStatus ?? this.escrowStatus,
      orderId: orderId ?? this.orderId,
      auctionEnded: auctionEnded ?? this.auctionEnded,
    );
  }

  factory Bid.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      return DateTime.tryParse(val.toString()) ?? DateTime.now();
    }

    double parseDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? 0.0;
    }

    String? bidderName = json['bidderName']?.toString() ??
        json['bidder_name']?.toString() ??
        json['userName']?.toString() ??
        json['name']?.toString();
    String? bidderAvatarUrl = json['bidderAvatarUrl']?.toString() ??
        json['bidder_avatar_url']?.toString();
    final bidderMap = json['bidder'] ?? json['user'] ?? json['buyer'];
    if (bidderMap is Map<String, dynamic>) {
      bidderName ??= bidderMap['name']?.toString() ??
          bidderMap['fullName']?.toString() ??
          bidderMap['phone']?.toString();
      bidderAvatarUrl ??= (bidderMap['avatarUrl'] ??
              bidderMap['avatar_url'] ??
              bidderMap['avatar'])
          ?.toString();
    }

    // Extract nested product details if present
    String? productName;
    String? productImageUrl;
    String? productUnit;
    double? productMinimumPrice;
    DateTime? productEndTime;

    final productMap = json['product'];
    if (productMap is Map<String, dynamic>) {
      productName = productMap['productName']?.toString() ??
          productMap['product_name']?.toString() ??
          productMap['name']?.toString();
      productImageUrl = productMap['imageUrl']?.toString() ??
          productMap['image_url']?.toString() ??
          productMap['image']?.toString();
      productUnit = productMap['unit']?.toString();
      if (productMap['minimumPrice'] != null || productMap['minimum_price'] != null) {
        productMinimumPrice = parseDouble(productMap['minimumPrice'] ?? productMap['minimum_price']);
      }
      if (productMap['endTime'] != null || productMap['end_time'] != null) {
        productEndTime = DateTime.tryParse((productMap['endTime'] ?? productMap['end_time']).toString());
      }
    }
    productName ??= json['productName']?.toString() ?? json['product_name']?.toString();
    productImageUrl ??= json['productImageUrl']?.toString() ?? json['product_image_url']?.toString();
    productUnit ??= json['unit']?.toString();
    if (productMinimumPrice == null && (json['minimumPrice'] != null || json['minimum_price'] != null)) {
      productMinimumPrice = parseDouble(json['minimumPrice'] ?? json['minimum_price']);
    }
    if (productEndTime == null && (json['endTime'] != null || json['end_time'] != null)) {
      productEndTime = DateTime.tryParse((json['endTime'] ?? json['end_time']).toString());
    }

    double? currentHighestBid;
    if (json['currentHighestBid'] != null || json['highestBid'] != null || json['current_highest_bid'] != null) {
      currentHighestBid = parseDouble(json['currentHighestBid'] ?? json['highestBid'] ?? json['current_highest_bid']);
    }

    bool? isWinning;
    if (json['isWinning'] != null || json['is_winning'] != null) {
      isWinning = json['isWinning'] == true || json['is_winning'] == true;
    }

    double? reservedAmount;
    final rawReserved = json['reservedAmount'] ??
        json['reserved_amount'] ??
        json['walletReservedAmount'] ??
        json['wallet_reserved_amount'];
    if (rawReserved != null) {
      reservedAmount = parseDouble(rawReserved);
    }

    final reservationStatus = (json['reservationStatus'] ??
            json['reservation_status'] ??
            json['walletReservationStatus'] ??
            json['wallet_reservation_status'])
        ?.toString();
    final escrowId = (json['escrowId'] ?? json['escrow_id'])?.toString();
    final escrowStatus = (json['escrowStatus'] ?? json['escrow_status'])?.toString();
    final orderId = (json['orderId'] ?? json['order_id'])?.toString();
    final bool? auctionEnded = (json['auctionEnded'] ?? json['auction_ended']) is bool
        ? (json['auctionEnded'] ?? json['auction_ended']) as bool
        : (productEndTime != null ? productEndTime.isBefore(DateTime.now()) : null);

    return Bid(
      id: (json['id'] ?? json['_id'] ?? 'b_${DateTime.now().millisecondsSinceEpoch}').toString(),
      productId: (json['productId'] ?? json['product_id'] ?? (productMap is Map ? productMap['id'] : '') ?? '').toString(),
      buyerId: (json['buyerId'] ?? json['buyer_id'] ?? json['userId'] ?? json['user_id'] ?? '').toString(),
      amount: parseDouble(json['amount'] ?? json['price'] ?? json['bidAmount'] ?? json['bid_amount']),
      createdAt: parseDate(json['createdAt'] ?? json['created_at']),
      bidderName: bidderName,
      bidderAvatarUrl: bidderAvatarUrl,
      status: (json['status'] ?? 'active').toString(),
      productName: productName,
      productImageUrl: productImageUrl,
      productUnit: productUnit,
      productMinimumPrice: productMinimumPrice,
      productEndTime: productEndTime,
      currentHighestBid: currentHighestBid,
      isWinning: isWinning,
      reservedAmount: reservedAmount,
      reservationStatus: reservationStatus,
      escrowId: escrowId,
      escrowStatus: escrowStatus,
      orderId: orderId,
      auctionEnded: auctionEnded,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'productId': productId,
      'product_id': productId,
      'buyerId': buyerId,
      'buyer_id': buyerId,
      'amount': amount,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'created_at': createdAt.toUtc().toIso8601String(),
      if (bidderName != null) 'bidderName': bidderName,
      if (bidderAvatarUrl != null) 'bidderAvatarUrl': bidderAvatarUrl,
      if (status != null) 'status': status,
      if (productName != null) 'productName': productName,
      if (productImageUrl != null) 'productImageUrl': productImageUrl,
      if (productUnit != null) 'productUnit': productUnit,
      if (productMinimumPrice != null) 'productMinimumPrice': productMinimumPrice,
      if (productEndTime != null) 'productEndTime': productEndTime!.toUtc().toIso8601String(),
      if (currentHighestBid != null) 'currentHighestBid': currentHighestBid,
      if (isWinning != null) 'isWinning': isWinning,
    };
  }
}

class Negotiation {
  final String id;
  final String productId;
  final String? demandId;
  final String buyerId;
  final String farmerId;
  final NegotiationStatus status;
  final double? offerPrice;
  final double? initialAmount;
  final double? counterPrice;
  final double? quantity;
  final String? productName;
  final String? productImageUrl;
  final String? farmerName;
  final String? farmerAvatarUrl;
  final String? farmerPhone;
  final String? buyerName;
  final String? buyerAvatarUrl;
  final String? buyerPhone;
  final String? message;
  final NegotiationOffer? latestOffer;
  final List<NegotiationOffer> offers;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Negotiation({
    required this.id,
    required this.productId,
    this.demandId,
    required this.buyerId,
    required this.farmerId,
    required this.status,
    this.offerPrice,
    this.initialAmount,
    this.counterPrice,
    this.quantity,
    this.productName,
    this.productImageUrl,
    this.farmerName,
    this.farmerAvatarUrl,
    this.farmerPhone,
    this.buyerName,
    this.buyerAvatarUrl,
    this.buyerPhone,
    this.message,
    this.latestOffer,
    this.offers = const [],
    this.createdAt,
    this.updatedAt,
  });

  /// Estimated total order value derived from the latest offer price and quantity.
  double get totalAmount {
    final unitPrice =
        latestOffer?.amount ?? counterPrice ?? offerPrice ?? initialAmount ?? 0.0;
    final qty = quantity ??
        latestOffer?.quantity ??
        (offers.isNotEmpty ? offers.last.quantity : null) ??
        1.0;
    return unitPrice * (qty > 0 ? qty : 1.0);
  }

  Negotiation copyWith({
    String? id,
    String? productId,
    String? demandId,
    String? buyerId,
    String? farmerId,
    NegotiationStatus? status,
    double? offerPrice,
    double? initialAmount,
    double? counterPrice,
    double? quantity,
    String? productName,
    String? productImageUrl,
    String? farmerName,
    String? farmerAvatarUrl,
    String? farmerPhone,
    String? buyerName,
    String? buyerAvatarUrl,
    String? buyerPhone,
    String? message,
    NegotiationOffer? latestOffer,
    List<NegotiationOffer>? offers,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Negotiation(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      demandId: demandId ?? this.demandId,
      buyerId: buyerId ?? this.buyerId,
      farmerId: farmerId ?? this.farmerId,
      status: status ?? this.status,
      offerPrice: offerPrice ?? this.offerPrice,
      initialAmount: initialAmount ?? this.initialAmount,
      counterPrice: counterPrice ?? this.counterPrice,
      quantity: quantity ?? this.quantity,
      productName: productName ?? this.productName,
      productImageUrl: productImageUrl ?? this.productImageUrl,
      farmerName: farmerName ?? this.farmerName,
      farmerAvatarUrl: farmerAvatarUrl ?? this.farmerAvatarUrl,
      farmerPhone: farmerPhone ?? this.farmerPhone,
      buyerName: buyerName ?? this.buyerName,
      buyerAvatarUrl: buyerAvatarUrl ?? this.buyerAvatarUrl,
      buyerPhone: buyerPhone ?? this.buyerPhone,
      message: message ?? this.message,
      latestOffer: latestOffer ?? this.latestOffer,
      offers: offers ?? this.offers,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Negotiation.fromJson(Map<String, dynamic> json) {
    NegotiationStatus parseStatus(dynamic val) {
      switch (val?.toString().toLowerCase()) {
        case 'accepted':
          return NegotiationStatus.accepted;
        case 'rejected':
          return NegotiationStatus.rejected;
        case 'countered':
          return NegotiationStatus.countered;
        default:
          return NegotiationStatus.pending;
      }
    }

    double? parseDouble(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString());
    }

    DateTime? parseDate(dynamic val) {
      if (val == null) return null;
      return DateTime.tryParse(val.toString());
    }

    // Extract nested product or demand info
    String? productName;
    String? productImageUrl;
    final productMap = json['product'];
    final demandMap = json['demand'];
    if (productMap is Map<String, dynamic>) {
      productName = productMap['productName']?.toString() ??
          productMap['product_name']?.toString() ??
          productMap['name']?.toString();
      productImageUrl = productMap['imageUrl']?.toString() ??
          productMap['image_url']?.toString() ??
          productMap['image']?.toString();
    }
    if (demandMap is Map<String, dynamic>) {
      productName ??= demandMap['productName']?.toString() ??
          demandMap['product_name']?.toString() ??
          demandMap['name']?.toString();
      productImageUrl ??= demandMap['imageUrl']?.toString() ??
          demandMap['image_url']?.toString() ??
          demandMap['image']?.toString();
    }
    productName ??=
        json['productName']?.toString() ?? json['product_name']?.toString();
    productImageUrl ??= json['productImageUrl']?.toString() ??
        json['product_image_url']?.toString();

    // Extract nested farmer info
    String? farmerName;
    String? farmerAvatarUrl;
    String? farmerPhone;
    final farmerMap = json['farmer'] ?? json['seller'];
    if (farmerMap is Map<String, dynamic>) {
      farmerName = farmerMap['name']?.toString() ??
          farmerMap['fullName']?.toString() ??
          farmerMap['phone']?.toString();
      farmerAvatarUrl = (farmerMap['avatarUrl'] ??
              farmerMap['avatar_url'] ??
              farmerMap['avatar'])
          ?.toString();
      farmerPhone = farmerMap['phone']?.toString();
    }
    farmerName ??=
        json['farmerName']?.toString() ?? json['farmer_name']?.toString();

    // Extract nested buyer info
    String? buyerName;
    String? buyerAvatarUrl;
    String? buyerPhone;
    final buyerMap = json['buyer'];
    if (buyerMap is Map<String, dynamic>) {
      buyerName = buyerMap['name']?.toString() ??
          buyerMap['fullName']?.toString() ??
          buyerMap['phone']?.toString();
      buyerAvatarUrl = (buyerMap['avatarUrl'] ??
              buyerMap['avatar_url'] ??
              buyerMap['avatar'])
          ?.toString();
      buyerPhone = buyerMap['phone']?.toString();
    }
    buyerName ??=
        json['buyerName']?.toString() ?? json['buyer_name']?.toString();

    final rawOffers = json['offers'] ??
        json['offerHistory'] ??
        json['offer_history'] ??
        json['history'];
    final List<NegotiationOffer> parsedOffers = rawOffers is List
        ? rawOffers
            .whereType<Map>()
            .map((e) => NegotiationOffer.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const [];
    if (parsedOffers.length > 1) {
      parsedOffers.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }

    final rawLatestOffer = json['latestOffer'] ?? json['latest_offer'];
    final NegotiationOffer? latestOffer = rawLatestOffer is Map
        ? NegotiationOffer.fromJson(Map<String, dynamic>.from(rawLatestOffer))
        : (parsedOffers.isNotEmpty ? parsedOffers.last : null);

    final parsedInitial =
        parseDouble(json['initialAmount'] ?? json['initial_amount']) ??
            (parsedOffers.isNotEmpty ? parsedOffers.first.amount : null);
    final parsedOffer = parseDouble(
          json['offerPrice'] ??
              json['offer_price'] ??
              json['currentAmount'] ??
              json['current_amount'] ??
              json['price'] ??
              json['amount'],
        ) ??
        latestOffer?.amount ??
        parsedInitial;
    final parsedCounter = parseDouble(
          json['counterPrice'] ??
              json['counter_price'] ??
              json['counterOffer'] ??
              json['counter_amount'],
        ) ??
        (parsedOffers.length > 1 ? parsedOffers.last.amount : null);

    return Negotiation(
      id: (json['id'] ??
              json['_id'] ??
              'n_${DateTime.now().millisecondsSinceEpoch}')
          .toString(),
      productId: (json['productId'] ??
              json['product_id'] ??
              (productMap is Map ? productMap['id'] : '') ??
              '')
          .toString(),
      demandId: (json['demandId'] ??
              json['demand_id'] ??
              (demandMap is Map ? demandMap['id'] : null))
          ?.toString(),
      buyerId: (json['buyerId'] ??
              json['buyer_id'] ??
              json['userId'] ??
              (buyerMap is Map ? buyerMap['id'] : '') ??
              '')
          .toString(),
      farmerId: (json['farmerId'] ??
              json['farmer_id'] ??
              (farmerMap is Map ? farmerMap['id'] : '') ??
              '')
          .toString(),
      status: parseStatus(json['status']),
      offerPrice: parsedOffer,
      initialAmount: parsedInitial,
      counterPrice: parsedCounter,
      quantity: parseDouble(json['quantity']) ?? latestOffer?.quantity,
      productName: productName,
      productImageUrl: productImageUrl,
      farmerName: farmerName,
      farmerAvatarUrl: farmerAvatarUrl,
      farmerPhone: farmerPhone,
      buyerName: buyerName,
      buyerAvatarUrl: buyerAvatarUrl,
      buyerPhone: buyerPhone,
      message: json['message']?.toString() ??
          json['note']?.toString() ??
          latestOffer?.note,
      latestOffer: latestOffer,
      offers: parsedOffers,
      createdAt: parseDate(json['createdAt'] ?? json['created_at']),
      updatedAt: parseDate(json['updatedAt'] ?? json['updated_at']) ??
          latestOffer?.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'productId': productId,
        'product_id': productId,
        if (demandId != null) 'demandId': demandId,
        'buyerId': buyerId,
        'buyer_id': buyerId,
        'farmerId': farmerId,
        'farmer_id': farmerId,
        'status': status.name,
        if (offerPrice != null) 'offerPrice': offerPrice,
        if (initialAmount != null) 'initialAmount': initialAmount,
        if (counterPrice != null) 'counterPrice': counterPrice,
        if (quantity != null) 'quantity': quantity,
        if (message != null) 'message': message,
        if (createdAt != null) 'createdAt': createdAt!.toUtc().toIso8601String(),
      };
}

class NegotiationOffer {
  final String id;
  final String negotiationId;
  final String senderId;
  final String? senderName;
  final String? senderAvatar;
  final String? senderRole;
  final double amount;
  final double? quantity;
  final String? note;
  final DateTime createdAt;

  NegotiationOffer({
    required this.id,
    required this.negotiationId,
    required this.senderId,
    this.senderName,
    this.senderAvatar,
    this.senderRole,
    required this.amount,
    this.quantity,
    this.note,
    required this.createdAt,
  });

  factory NegotiationOffer.fromJson(Map<String, dynamic> json) {
    final senderMap = json['sender'] is Map
        ? Map<String, dynamic>.from(json['sender'] as Map)
        : null;
    double parseDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? 0.0;
    }

    final parsedName = (json['senderName'] ??
            json['sender_name'] ??
            senderMap?['name'] ??
            senderMap?['fullName'])
        ?.toString();
    final parsedAvatar = (json['senderAvatar'] ??
            json['sender_avatar'] ??
            json['senderAvatarUrl'] ??
            json['sender_avatar_url'] ??
            senderMap?['avatarUrl'] ??
            senderMap?['avatar_url'] ??
            senderMap?['avatar'])
        ?.toString();

    return NegotiationOffer(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      negotiationId:
          (json['negotiationId'] ?? json['negotiation_id'] ?? '').toString(),
      senderId: (json['senderId'] ??
              json['sender_id'] ??
              json['userId'] ??
              senderMap?['id'] ??
              '')
          .toString(),
      senderName: parsedName,
      senderAvatar: parsedAvatar,
      senderRole: (senderMap?['role'] ??
              json['senderRole'] ??
              json['sender_role'])
          ?.toString(),
      amount: parseDouble(
        json['amount'] ?? json['offerAmount'] ?? json['price'],
      ),
      quantity: json['quantity'] != null ? parseDouble(json['quantity']) : null,
      note: json['note']?.toString() ?? json['message']?.toString(),
      createdAt: DateTime.tryParse(
            (json['createdAt'] ?? json['created_at'] ?? '').toString(),
          ) ??
          DateTime.now(),
    );
  }
}

class DemandPost {
  final String id;
  final String buyerId;
  final String productName;
  final double quantity;
  final double callingPrice;
  final String deliveryLocation;
  final DateTime expiryTime;
  final DemandStatus status;
  final TradeType tradeType;
  final String imageUrl;
  final String? grade;
  final String? gradeDescription;
  final String? buyerName;
  final String? buyerPhone;
  final String? buyerAvatarUrl;
  final String? buyerDistrict;
  final double? buyerRating;
  final int? offersCount;
  final DateTime? createdAt;

  DemandPost({
    required this.id,
    required this.buyerId,
    required this.productName,
    required this.quantity,
    required this.callingPrice,
    required this.deliveryLocation,
    required this.expiryTime,
    required this.status,
    required this.tradeType,
    required this.imageUrl,
    this.grade,
    this.gradeDescription,
    this.buyerName,
    this.buyerPhone,
    this.buyerAvatarUrl,
    this.buyerDistrict,
    this.buyerRating,
    this.offersCount,
    this.createdAt,
  });

  DemandPost copyWith({
    String? id,
    String? buyerId,
    String? productName,
    double? quantity,
    double? callingPrice,
    String? deliveryLocation,
    DateTime? expiryTime,
    DemandStatus? status,
    TradeType? tradeType,
    String? imageUrl,
    String? grade,
    String? gradeDescription,
    String? buyerName,
    String? buyerPhone,
    String? buyerAvatarUrl,
    String? buyerDistrict,
    double? buyerRating,
    int? offersCount,
    DateTime? createdAt,
  }) {
    return DemandPost(
      id: id ?? this.id,
      buyerId: buyerId ?? this.buyerId,
      productName: productName ?? this.productName,
      quantity: quantity ?? this.quantity,
      callingPrice: callingPrice ?? this.callingPrice,
      deliveryLocation: deliveryLocation ?? this.deliveryLocation,
      expiryTime: expiryTime ?? this.expiryTime,
      status: status ?? this.status,
      tradeType: tradeType ?? this.tradeType,
      imageUrl: imageUrl ?? this.imageUrl,
      grade: grade ?? this.grade,
      gradeDescription: gradeDescription ?? this.gradeDescription,
      buyerName: buyerName ?? this.buyerName,
      buyerPhone: buyerPhone ?? this.buyerPhone,
      buyerAvatarUrl: buyerAvatarUrl ?? this.buyerAvatarUrl,
      buyerDistrict: buyerDistrict ?? this.buyerDistrict,
      buyerRating: buyerRating ?? this.buyerRating,
      offersCount: offersCount ?? this.offersCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory DemandPost.fromJson(Map<String, dynamic> json) {
    TradeType parseTradeType(dynamic val) {
      final str = val?.toString().toLowerCase();
      if (str == 'auction') return TradeType.auction;
      if (str == 'both') return TradeType.both;
      return TradeType.negotiation;
    }

    DemandStatus parseDemandStatus(dynamic val) {
      final str = val?.toString().toLowerCase();
      if (str == 'expired') return DemandStatus.expired;
      if (str == 'fulfilled') return DemandStatus.fulfilled;
      return DemandStatus.active;
    }

    DateTime parseDate(dynamic val, DateTime fallback) {
      if (val == null) return fallback;
      return DateTime.tryParse(val.toString()) ?? fallback;
    }

    double parseDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? 0.0;
    }

    double? parseNullableDouble(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString());
    }

    String? parseOptStr(dynamic val) {
      if (val == null) return null;
      final str = val.toString().trim();
      if (str.isEmpty || str.toLowerCase() == 'null') return null;
      return str;
    }

    final buyerObj = json['buyer'] is Map ? Map<String, dynamic>.from(json['buyer'] as Map) : null;

    return DemandPost(
      id: (json['id'] ?? json['_id'] ?? 'd_${DateTime.now().millisecondsSinceEpoch}').toString(),
      buyerId: (json['buyerId'] ?? json['buyer_id'] ?? json['userId'] ?? json['user_id'] ?? buyerObj?['id'] ?? '').toString(),
      productName: (json['productName'] ?? json['product_name'] ?? '').toString(),
      quantity: parseDouble(json['quantity']),
      callingPrice: parseDouble(json['callingPrice'] ?? json['calling_price']),
      deliveryLocation: (json['deliveryLocation'] ?? json['delivery_location'] ?? '').toString(),
      expiryTime: parseDate(json['expiryTime'] ?? json['expiry_time'], DateTime.now().add(const Duration(days: 3))),
      status: parseDemandStatus(json['status']),
      tradeType: parseTradeType(json['tradeType'] ?? json['trade_type']),
      imageUrl: (json['imageUrl'] ?? json['image_url'] ?? '').toString(),
      grade: parseOptStr(json['grade']),
      gradeDescription: parseOptStr(
        json['gradeDescription'] ?? json['grade_description'],
      ),
      buyerName: parseOptStr(buyerObj?['name'] ?? json['buyerName'] ?? json['buyer_name']),
      buyerPhone: parseOptStr(buyerObj?['phone'] ?? json['buyerPhone'] ?? json['buyer_phone']),
      buyerAvatarUrl: parseOptStr(
        buyerObj?['avatarUrl'] ?? buyerObj?['avatar_url'] ?? json['buyerAvatarUrl'] ?? json['buyer_avatar_url'],
      ),
      buyerDistrict: parseOptStr(
        buyerObj?['district'] ?? json['buyerDistrict'] ?? json['buyer_district'],
      ),
      buyerRating: parseNullableDouble(
        buyerObj?['rating'] ?? json['buyerRating'] ?? json['buyer_rating'],
      ),
      offersCount: json['offersCount'] is num
          ? (json['offersCount'] as num).toInt()
          : (json['_count'] is Map && (json['_count'] as Map)['offers'] is num
              ? ((json['_count'] as Map)['offers'] as num).toInt()
              : int.tryParse(json['offersCount']?.toString() ?? '')),
      createdAt: json['createdAt'] != null || json['created_at'] != null
          ? parseDate(json['createdAt'] ?? json['created_at'], DateTime.now())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'buyerId': buyerId,
      'buyer_id': buyerId,
      'productName': productName,
      'product_name': productName,
      'quantity': quantity,
      'callingPrice': callingPrice,
      'calling_price': callingPrice,
      'deliveryLocation': deliveryLocation,
      'delivery_location': deliveryLocation,
      'expiryTime': expiryTime.toUtc().toIso8601String(),
      'expiry_time': expiryTime.toUtc().toIso8601String(),
      'status': status.name,
      'tradeType': tradeType.name,
      'trade_type': tradeType.name,
      'imageUrl': imageUrl,
      'image_url': imageUrl,
      if (grade != null && grade!.isNotEmpty) 'grade': grade,
      if (gradeDescription != null && gradeDescription!.isNotEmpty) ...{
        'gradeDescription': gradeDescription,
        'grade_description': gradeDescription,
      },
      if (buyerName != null) 'buyerName': buyerName,
      if (buyerPhone != null) 'buyerPhone': buyerPhone,
      if (buyerAvatarUrl != null) 'buyerAvatarUrl': buyerAvatarUrl,
      if (buyerDistrict != null) 'buyerDistrict': buyerDistrict,
      if (buyerRating != null) 'buyerRating': buyerRating,
      if (offersCount != null) 'offersCount': offersCount,
      if (createdAt != null) 'createdAt': createdAt!.toUtc().toIso8601String(),
    };
  }
}

class DirectoryUser {
  final String id;
  final String name;
  final String phone;
  final UserRole role;
  final double rating;
  final int ratingCount;
  final bool isVerified;
  final bool nidVerified;
  final String? district;
  final String? address;
  final String? avatarUrl;
  final String? email;
  final int? totalOrders;
  final int? totalListings;
  final DateTime? createdAt;

  const DirectoryUser({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    this.rating = 0.0,
    this.ratingCount = 0,
    this.isVerified = false,
    this.nidVerified = false,
    this.district,
    this.address,
    this.avatarUrl,
    this.email,
    this.totalOrders,
    this.totalListings,
    this.createdAt,
  });

  factory DirectoryUser.fromJson(
    Map<String, dynamic> json, {
    UserRole fallbackRole = UserRole.farmer,
  }) {
    double parseDouble(dynamic v) {
      if (v == null) return 0.0;
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString()) ?? 0.0;
    }

    int parseInt(dynamic v) {
      if (v == null) return 0;
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v.toString()) ?? 0;
    }

    String? parseOpt(dynamic v) {
      if (v == null) return null;
      final s = v.toString().trim();
      return (s.isEmpty || s.toLowerCase() == 'null') ? null : s;
    }

    final roleStr = (json['role'] ?? '').toString().toLowerCase();
    final role = roleStr == 'buyer'
        ? UserRole.buyer
        : (roleStr == 'farmer'
            ? UserRole.farmer
            : (roleStr == 'admin' ? UserRole.admin : fallbackRole));

    final createdRaw = json['createdAt'] ?? json['created_at'];

    return DirectoryUser(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: parseOpt(json['name'] ?? json['fullName']) ?? 'User',
      phone: (json['phone'] ?? '').toString(),
      role: role,
      rating: parseDouble(json['rating']),
      ratingCount: parseInt(json['ratingCount'] ?? json['rating_count']),
      isVerified: json['isVerified'] == true || json['is_verified'] == true,
      nidVerified: json['nidVerified'] == true || json['nid_verified'] == true,
      district: parseOpt(json['district']),
      address: parseOpt(json['address']),
      avatarUrl: parseOpt(json['avatarUrl'] ?? json['avatar_url'] ?? json['avatar']),
      email: parseOpt(json['email']),
      totalOrders: json['totalOrders'] is num ? (json['totalOrders'] as num).toInt() : null,
      totalListings: json['totalProducts'] is num
          ? (json['totalProducts'] as num).toInt()
          : (json['totalDemands'] is num ? (json['totalDemands'] as num).toInt() : null),
      createdAt: createdRaw != null ? DateTime.tryParse(createdRaw.toString()) : null,
    );
  }
}

class DemandOfferFarmer {
  final String id;
  final String name;
  final String? phone;
  final double rating;
  final String? avatarUrl;
  final String? district;

  DemandOfferFarmer({
    required this.id,
    required this.name,
    this.phone,
    this.rating = 0.0,
    this.avatarUrl,
    this.district,
  });

  factory DemandOfferFarmer.fromJson(Map<String, dynamic> json) {
    double parseDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? 0.0;
    }

    return DemandOfferFarmer(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Farmer').toString(),
      phone: json['phone']?.toString(),
      rating: parseDouble(json['rating']),
      avatarUrl: json['avatarUrl']?.toString() ?? json['avatar_url']?.toString(),
      district: json['district']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      if (phone != null) 'phone': phone,
      'rating': rating,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      if (district != null) 'district': district,
    };
  }
}

class DemandOffer {
  final String id;
  final String demandId;
  final String farmerId;
  final double offerPrice;
  final String? note;
  final DateTime createdAt;
  final DemandOfferFarmer? farmer;

  DemandOffer({
    required this.id,
    required this.demandId,
    required this.farmerId,
    required this.offerPrice,
    this.note,
    required this.createdAt,
    this.farmer,
  });

  DemandOffer copyWith({
    String? id,
    String? demandId,
    String? farmerId,
    double? offerPrice,
    String? note,
    DateTime? createdAt,
    DemandOfferFarmer? farmer,
  }) {
    return DemandOffer(
      id: id ?? this.id,
      demandId: demandId ?? this.demandId,
      farmerId: farmerId ?? this.farmerId,
      offerPrice: offerPrice ?? this.offerPrice,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      farmer: farmer ?? this.farmer,
    );
  }

  factory DemandOffer.fromJson(Map<String, dynamic> json) {
    double parseDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? 0.0;
    }

    return DemandOffer(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      demandId: (json['demandId'] ?? json['demand_id'] ?? '').toString(),
      farmerId: (json['farmerId'] ?? json['farmer_id'] ?? '').toString(),
      offerPrice: parseDouble(json['offerPrice'] ?? json['offer_price']),
      note: json['note']?.toString(),
      createdAt: DateTime.tryParse(
            json['createdAt']?.toString() ??
                json['created_at']?.toString() ??
                '',
          ) ??
          DateTime.now(),
      farmer: json['farmer'] is Map<String, dynamic>
          ? DemandOfferFarmer.fromJson(json['farmer'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'demandId': demandId,
      'demand_id': demandId,
      'farmerId': farmerId,
      'farmer_id': farmerId,
      'offerPrice': offerPrice,
      'offer_price': offerPrice,
      if (note != null) 'note': note,
      'createdAt': createdAt.toUtc().toIso8601String(),
      if (farmer != null) 'farmer': farmer!.toJson(),
    };
  }
}

class AcceptDemandOfferResult {
  final bool success;
  final String message;
  final String demandId;
  final String offerId;
  final String status;
  final Map<String, dynamic>? order;

  AcceptDemandOfferResult({
    required this.success,
    required this.message,
    required this.demandId,
    required this.offerId,
    required this.status,
    this.order,
  });

  factory AcceptDemandOfferResult.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return AcceptDemandOfferResult(
      success: json['success'] == true,
      message: (json['message'] ?? 'Offer accepted successfully').toString(),
      demandId: (data['demandId'] ?? data['demand_id'] ?? '').toString(),
      offerId: (data['offerId'] ?? data['offer_id'] ?? '').toString(),
      status: (data['status'] ?? 'fulfilled').toString(),
      order: data['order'] is Map<String, dynamic>
          ? data['order'] as Map<String, dynamic>
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'success': success,
      'message': message,
      'demandId': demandId,
      'offerId': offerId,
      'status': status,
      if (order != null) 'order': order,
    };
  }
}

class OrderProductInfo {
  final String id;
  final String productName;
  final String unit;
  final String imageUrl;

  const OrderProductInfo({
    required this.id,
    required this.productName,
    this.unit = 'KG',
    this.imageUrl = '',
  });

  factory OrderProductInfo.fromJson(Map<String, dynamic> json) {
    return OrderProductInfo(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      productName: (json['productName'] ??
              json['product_name'] ??
              json['name'] ??
              'Agricultural Product')
          .toString(),
      unit: (json['unit'] ?? 'KG').toString(),
      imageUrl: (json['imageUrl'] ?? json['image_url'] ?? json['image'] ?? '')
          .toString(),
    );
  }
}

class OrderParticipantInfo {
  final String id;
  final String name;
  final String? phone;
  final String? district;
  final String? avatarUrl;

  const OrderParticipantInfo({
    required this.id,
    required this.name,
    this.phone,
    this.district,
    this.avatarUrl,
  });

  factory OrderParticipantInfo.fromJson(Map<String, dynamic> json) {
    String? cleanOpt(dynamic val) {
      if (val == null) return null;
      final str = val.toString().trim();
      if (str.isEmpty || str.toLowerCase() == 'null') return null;
      return str;
    }

    return OrderParticipantInfo(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: cleanOpt(json['name'] ?? json['fullName']) ?? 'User',
      phone: cleanOpt(json['phone']),
      district: cleanOpt(json['district']),
      avatarUrl: cleanOpt(json['avatarUrl'] ?? json['avatar_url'] ?? json['avatar']),
    );
  }
}

class OrdersPaginationMeta {
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  const OrdersPaginationMeta({
    this.page = 1,
    this.limit = 10,
    this.total = 0,
    this.totalPages = 1,
  });

  bool get hasMore => page < totalPages;

  factory OrdersPaginationMeta.fromJson(Map<String, dynamic> json) {
    int parseInt(dynamic val, int fallback) {
      if (val == null) return fallback;
      if (val is int) return val;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString()) ?? fallback;
    }

    return OrdersPaginationMeta(
      page: parseInt(json['page'], 1),
      limit: parseInt(json['limit'], 10),
      total: parseInt(json['total'], 0),
      totalPages: parseInt(json['totalPages'] ?? json['total_pages'], 1),
    );
  }
}

class OrdersPageResult {
  final List<Order> orders;
  final OrdersPaginationMeta meta;

  const OrdersPageResult({
    required this.orders,
    required this.meta,
  });
}

class Order {
  final String id;
  final String? supplyId;
  final String? demandId;
  final String buyerId;
  final String farmerId;
  final double finalPrice;
  final double quantity;
  final double commission;
  final double? totalAmount;
  final OrderStatus status;
  final String rawStatus;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final OrderProductInfo? product;
  final OrderParticipantInfo? buyer;
  final OrderParticipantInfo? farmer;
  final String? escrowStatus;
  final double? escrowAmount;
  final String? escrowId;
  final double? farmerReceivableAmount;
  final String? transactionReference;
  final DateTime? transactionDate;

  Order({
    required this.id,
    this.supplyId,
    this.demandId,
    required this.buyerId,
    required this.farmerId,
    required this.finalPrice,
    required this.quantity,
    required this.commission,
    this.totalAmount,
    required this.status,
    String? rawStatus,
    this.createdAt,
    this.updatedAt,
    this.product,
    this.buyer,
    this.farmer,
    this.escrowStatus,
    this.escrowAmount,
    this.escrowId,
    this.farmerReceivableAmount,
    this.transactionReference,
    this.transactionDate,
  }) : rawStatus = (rawStatus != null && rawStatus.trim().isNotEmpty)
            ? rawStatus.trim()
            : status.name;

  double get effectiveTotal => totalAmount ?? finalPrice;

  double get effectiveFarmerReceivable =>
      farmerReceivableAmount ?? (effectiveTotal - commission).clamp(0.0, double.infinity);

  EscrowPaymentStatus get effectiveEscrowStatus {
    if (escrowStatus != null && escrowStatus!.trim().isNotEmpty) {
      return EscrowPaymentStatus.fromString(escrowStatus);
    }
    switch (status) {
      case OrderStatus.delivered:
        return EscrowPaymentStatus.released;
      case OrderStatus.cancelled:
        return EscrowPaymentStatus.refunded;
      case OrderStatus.confirmed:
      case OrderStatus.dispatched:
        return EscrowPaymentStatus.locked;
    }
  }

  String get unitLabel => product?.unit ?? 'KG';

  String get displayStatus {
    final s = rawStatus.trim();
    if (s.isEmpty) return status.name.toUpperCase();
    return s[0].toUpperCase() + s.substring(1).toLowerCase();
  }

  factory Order.fromJson(Map<String, dynamic> json) {
    double parseDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? 0.0;
    }

    double? parseNullableDouble(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString());
    }

    DateTime? parseDate(dynamic val) {
      if (val == null) return null;
      return DateTime.tryParse(val.toString());
    }

    final rawStatusStr = (json['status'] ?? 'confirmed').toString().trim();
    final lowerStatus = rawStatusStr.toLowerCase();
    OrderStatus parsedStatus;
    if (lowerStatus == 'dispatched' ||
        lowerStatus == 'shipped' ||
        lowerStatus == 'in_transit') {
      parsedStatus = OrderStatus.dispatched;
    } else if (lowerStatus == 'delivered' || lowerStatus == 'completed') {
      parsedStatus = OrderStatus.delivered;
    } else if (lowerStatus == 'cancelled' ||
        lowerStatus == 'canceled' ||
        lowerStatus == 'rejected') {
      parsedStatus = OrderStatus.cancelled;
    } else {
      parsedStatus = OrderStatus.confirmed;
    }

    final productMap = json['product'] is Map
        ? Map<String, dynamic>.from(json['product'] as Map)
        : null;
    final buyerMap = json['buyer'] is Map
        ? Map<String, dynamic>.from(json['buyer'] as Map)
        : null;
    final farmerMap = (json['farmer'] ?? json['seller']) is Map
        ? Map<String, dynamic>.from((json['farmer'] ?? json['seller']) as Map)
        : null;
    final escrowMap = json['escrow'] is Map
        ? Map<String, dynamic>.from(json['escrow'] as Map)
        : null;

    return Order(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      supplyId: (json['supplyId'] ?? json['supply_id'])?.toString(),
      demandId: (json['demandId'] ?? json['demand_id'])?.toString(),
      buyerId: (json['buyerId'] ??
              json['buyer_id'] ??
              buyerMap?['id'] ??
              '')
          .toString(),
      farmerId: (json['farmerId'] ??
              json['farmer_id'] ??
              farmerMap?['id'] ??
              '')
          .toString(),
      finalPrice: parseDouble(json['finalPrice'] ?? json['final_price']),
      quantity: parseDouble(json['quantity']),
      commission: parseDouble(json['commission']),
      totalAmount: parseNullableDouble(
        json['totalAmount'] ?? json['total_amount'],
      ),
      status: parsedStatus,
      rawStatus: rawStatusStr,
      createdAt: parseDate(json['createdAt'] ?? json['created_at']),
      updatedAt: parseDate(json['updatedAt'] ?? json['updated_at']),
      product: productMap != null ? OrderProductInfo.fromJson(productMap) : null,
      buyer: buyerMap != null ? OrderParticipantInfo.fromJson(buyerMap) : null,
      farmer:
          farmerMap != null ? OrderParticipantInfo.fromJson(farmerMap) : null,
      escrowStatus: (json['escrowStatus'] ??
              json['escrow_status'] ??
              escrowMap?['status'])
          ?.toString(),
      escrowAmount: parseNullableDouble(
        json['escrowAmount'] ??
            json['escrow_amount'] ??
            escrowMap?['amount'] ??
            escrowMap?['lockedAmount'],
      ),
      escrowId: (json['escrowId'] ??
              json['escrow_id'] ??
              escrowMap?['id'] ??
              escrowMap?['_id'])
          ?.toString(),
      farmerReceivableAmount: parseNullableDouble(
        json['farmerReceivableAmount'] ??
            json['farmer_receivable_amount'] ??
            json['farmerReceivable'] ??
            json['netAmount'],
      ),
      transactionReference: (json['transactionReference'] ??
              json['transaction_reference'] ??
              json['referenceId'] ??
              escrowMap?['transactionReference'] ??
              escrowMap?['referenceId'])
          ?.toString(),
      transactionDate: parseDate(
        json['transactionDate'] ??
            json['transaction_date'] ??
            escrowMap?['updatedAt'] ??
            escrowMap?['createdAt'],
      ),
    );
  }

  Order copyWith({
    String? id,
    String? supplyId,
    String? demandId,
    String? buyerId,
    String? farmerId,
    double? finalPrice,
    double? quantity,
    double? commission,
    double? totalAmount,
    OrderStatus? status,
    String? rawStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
    OrderProductInfo? product,
    OrderParticipantInfo? buyer,
    OrderParticipantInfo? farmer,
    String? escrowStatus,
    double? escrowAmount,
    String? escrowId,
    double? farmerReceivableAmount,
    String? transactionReference,
    DateTime? transactionDate,
  }) {
    return Order(
      id: id ?? this.id,
      supplyId: supplyId ?? this.supplyId,
      demandId: demandId ?? this.demandId,
      buyerId: buyerId ?? this.buyerId,
      farmerId: farmerId ?? this.farmerId,
      finalPrice: finalPrice ?? this.finalPrice,
      quantity: quantity ?? this.quantity,
      commission: commission ?? this.commission,
      totalAmount: totalAmount ?? this.totalAmount,
      status: status ?? this.status,
      rawStatus: rawStatus ?? this.rawStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      product: product ?? this.product,
      buyer: buyer ?? this.buyer,
      farmer: farmer ?? this.farmer,
      escrowStatus: escrowStatus ?? this.escrowStatus,
      escrowAmount: escrowAmount ?? this.escrowAmount,
      escrowId: escrowId ?? this.escrowId,
      farmerReceivableAmount:
          farmerReceivableAmount ?? this.farmerReceivableAmount,
      transactionReference: transactionReference ?? this.transactionReference,
      transactionDate: transactionDate ?? this.transactionDate,
    );
  }
}

class Transaction {
  final String id;
  final String userId;
  final TransactionType type;
  final double amount;
  final DateTime createdAt;
  final String? paymentMethod;
  final String? referenceId;
  final String? note;
  final String? status;
  final double? balanceAfter;
  final String? rawType;

  Transaction({
    required this.id,
    required this.userId,
    required this.type,
    required this.amount,
    required this.createdAt,
    this.paymentMethod,
    this.referenceId,
    this.note,
    this.status,
    this.balanceAfter,
    this.rawType,
  });

  String get displayTypeLabel {
    switch (type) {
      case TransactionType.deposit:
        return 'Deposit';
      case TransactionType.bidReservation:
        return 'Bid Reservation';
      case TransactionType.reservationRelease:
        return 'Reservation Release';
      case TransactionType.escrow:
        return 'Escrow Lock';
      case TransactionType.release:
        return 'Escrow Release';
      case TransactionType.refund:
        return 'Refund';
      case TransactionType.commission:
        return 'Commission';
      case TransactionType.withdrawal:
        return 'Withdrawal';
    }
  }

  bool get isCredit =>
      type == TransactionType.deposit ||
      type == TransactionType.reservationRelease ||
      type == TransactionType.release ||
      type == TransactionType.refund;

  factory Transaction.fromJson(Map<String, dynamic> json) {
    TransactionType parseType(dynamic val) {
      final s = val?.toString().toLowerCase().trim() ?? '';
      if (s.contains('reservation_release') ||
          s.contains('reservation release') ||
          s.contains('bid_release') ||
          s.contains('release_reservation')) {
        return TransactionType.reservationRelease;
      }
      if (s.contains('bid_reservation') ||
          s.contains('bid reservation') ||
          s.contains('reserve')) {
        return TransactionType.bidReservation;
      }
      if (s.contains('refund')) {
        return TransactionType.refund;
      }
      if (s.contains('commission') || s.contains('platform_fee')) {
        return TransactionType.commission;
      }
      if (s.contains('deposit') ||
          s.contains('credit') ||
          s.contains('topup') ||
          s.contains('recharge')) {
        return TransactionType.deposit;
      }
      if (s.contains('release') || s.contains('payout')) {
        return TransactionType.release;
      }
      if (s.contains('escrow') || s.contains('lock') || s.contains('hold')) {
        return TransactionType.escrow;
      }
      return TransactionType.withdrawal;
    }

    double parseDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? 0.0;
    }

    double? parseNullableDouble(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString());
    }

    final rawTypeVal = json['type'] ?? json['transactionType'] ?? json['transaction_type'];

    return Transaction(
      id: (json['id'] ?? json['_id'] ?? 'tx_${DateTime.now().millisecondsSinceEpoch}').toString(),
      userId: (json['userId'] ?? json['user_id'] ?? '').toString(),
      type: parseType(rawTypeVal),
      amount: parseDouble(json['amount']),
      createdAt: DateTime.tryParse(
            (json['createdAt'] ?? json['created_at'] ?? '').toString(),
          ) ??
          DateTime.now(),
      paymentMethod: (json['paymentMethod'] ?? json['payment_method'])?.toString(),
      referenceId: (json['referenceId'] ?? json['reference_id'])?.toString(),
      note: (json['note'] ?? json['description'] ?? json['message'])?.toString(),
      status: json['status']?.toString(),
      balanceAfter: parseNullableDouble(json['balanceAfter'] ?? json['balance_after']),
      rawType: rawTypeVal?.toString(),
    );
  }
}

class WalletBalance {
  final double availableBalance;
  final double reservedBalance;
  final double lockedBalance;
  final double totalBalance;
  final double pendingDeposits;
  final double pendingWithdrawals;
  final double totalDeposited;
  final double totalWithdrawn;
  final double? withdrawableBalance;
  final double? pendingEarnings;
  final String status;
  final String currency;

  const WalletBalance({
    required this.availableBalance,
    this.reservedBalance = 0.0,
    this.lockedBalance = 0.0,
    double? totalBalance,
    this.pendingDeposits = 0.0,
    this.pendingWithdrawals = 0.0,
    this.totalDeposited = 0.0,
    this.totalWithdrawn = 0.0,
    this.withdrawableBalance,
    this.pendingEarnings,
    this.status = 'active',
    this.currency = 'BDT',
  }) : totalBalance =
            totalBalance ?? (availableBalance + reservedBalance + lockedBalance);

  double get effectiveWithdrawable => withdrawableBalance ?? availableBalance;

  factory WalletBalance.fromJson(Map<String, dynamic> json) {
    double? parseNullableDouble(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString());
    }

    final available = parseNullableDouble(
          json['availableBalance'] ??
              json['available_balance'] ??
              json['balance'] ??
              json['walletBalance'] ??
              json['wallet_balance'],
        ) ??
        0.0;
    final reserved = parseNullableDouble(
          json['reservedBalance'] ??
              json['reserved_balance'] ??
              json['bidReservedBalance'] ??
              json['bid_reserved_balance'] ??
              json['reserved'],
        ) ??
        0.0;
    final locked = parseNullableDouble(
          json['lockedBalance'] ??
              json['locked_balance'] ??
              json['escrowBalance'] ??
              json['escrow_balance'] ??
              json['escrowLockedBalance'] ??
              json['escrow_locked_balance'] ??
              json['locked'],
        ) ??
        0.0;
    final total = parseNullableDouble(
          json['totalBalance'] ?? json['total_balance'],
        ) ??
        (available + reserved + locked);
    final withdrawable = parseNullableDouble(
      json['withdrawableBalance'] ?? json['withdrawable_balance'],
    );
    final pendingEarnings = parseNullableDouble(
      json['pendingEarnings'] ??
          json['pending_earnings'] ??
          json['expectedEarnings'] ??
          json['expected_earnings'],
    );
    final pendingDeposits = parseNullableDouble(
          json['pendingDeposits'] ?? json['pending_deposits'],
        ) ??
        0.0;
    final pendingWithdrawals = parseNullableDouble(
          json['pendingWithdrawals'] ?? json['pending_withdrawals'],
        ) ??
        0.0;
    final totalDeposited = parseNullableDouble(
          json['totalDeposited'] ?? json['total_deposited'],
        ) ??
        0.0;
    final totalWithdrawn = parseNullableDouble(
          json['totalWithdrawn'] ?? json['total_withdrawn'],
        ) ??
        0.0;

    return WalletBalance(
      availableBalance: available,
      reservedBalance: reserved,
      lockedBalance: locked,
      totalBalance: total,
      pendingDeposits: pendingDeposits,
      pendingWithdrawals: pendingWithdrawals,
      totalDeposited: totalDeposited,
      totalWithdrawn: totalWithdrawn,
      withdrawableBalance: withdrawable,
      pendingEarnings: pendingEarnings,
      status: (json['status'] ?? 'active').toString(),
      currency: (json['currency'] ?? 'BDT').toString(),
    );
  }
}

class EscrowRecord {
  final String id;
  final String orderId;
  final double amount;
  final String status;
  final String? productName;
  final String? buyerName;
  final String? farmerName;
  final String? note;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<Transaction> transactions;

  const EscrowRecord({
    required this.id,
    required this.orderId,
    required this.amount,
    required this.status,
    this.productName,
    this.buyerName,
    this.farmerName,
    this.note,
    this.createdAt,
    this.updatedAt,
    this.transactions = const [],
  });

  factory EscrowRecord.fromJson(Map<String, dynamic> json) {
    double parseDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? 0.0;
    }

    final orderMap = json['order'] is Map
        ? Map<String, dynamic>.from(json['order'] as Map)
        : null;
    final productMap = orderMap?['product'] is Map
        ? Map<String, dynamic>.from(orderMap!['product'] as Map)
        : (json['product'] is Map
            ? Map<String, dynamic>.from(json['product'] as Map)
            : null);
    final buyerMap = json['buyer'] is Map
        ? Map<String, dynamic>.from(json['buyer'] as Map)
        : null;
    final farmerMap = (json['farmer'] ?? json['seller']) is Map
        ? Map<String, dynamic>.from((json['farmer'] ?? json['seller']) as Map)
        : null;

    final rawTxs = json['transactions'] ??
        json['transactionHistory'] ??
        json['transaction_history'] ??
        json['history'];
    final List<Transaction> parsedTxs = rawTxs is List
        ? rawTxs
            .whereType<Map>()
            .map((e) => Transaction.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const [];

    return EscrowRecord(
      id: (json['id'] ?? json['_id'] ?? json['escrowId'] ?? '').toString(),
      orderId: (json['orderId'] ??
              json['order_id'] ??
              orderMap?['id'] ??
              '')
          .toString(),
      amount: parseDouble(
        json['amount'] ?? json['lockedAmount'] ?? json['locked_amount'],
      ),
      status: (json['status'] ?? 'locked').toString(),
      productName: (productMap?['productName'] ??
              productMap?['name'] ??
              json['productName'] ??
              json['product_name'])
          ?.toString(),
      buyerName: (buyerMap?['name'] ?? json['buyerName'] ?? json['buyer_name'])
          ?.toString(),
      farmerName:
          (farmerMap?['name'] ?? json['farmerName'] ?? json['farmer_name'])
              ?.toString(),
      note: (json['note'] ?? json['description'])?.toString(),
      createdAt: DateTime.tryParse(
        (json['createdAt'] ?? json['created_at'] ?? '').toString(),
      ),
      updatedAt: DateTime.tryParse(
        (json['updatedAt'] ?? json['updated_at'] ?? '').toString(),
      ),
      transactions: parsedTxs,
    );
  }
}

enum GroupBuyStatus { open, active, fulfilled, cancelled }

enum NotificationType {
  order,
  payment,
  alert,
  promo,
  bid,
  negotiation,
  demand,
  group,
  system,
}

class AppNotification {
  final String id;
  final String? userId;
  final String title;
  final String message;
  final DateTime createdAt;
  final NotificationType type;
  final bool isRead;
  final String? typeString;
  final String? imageUrl;
  final Map<String, dynamic>? data;

  AppNotification({
    required this.id,
    this.userId,
    required this.title,
    required this.message,
    required this.createdAt,
    required this.type,
    this.isRead = false,
    this.typeString,
    this.imageUrl,
    this.data,
  });

  /// Alias matching the backend `metadata` field.
  Map<String, dynamic>? get metadata => data;

  AppNotification copyWith({
    String? id,
    String? userId,
    String? title,
    String? message,
    DateTime? createdAt,
    NotificationType? type,
    bool? isRead,
    String? typeString,
    String? imageUrl,
    Map<String, dynamic>? data,
  }) {
    return AppNotification(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      message: message ?? this.message,
      createdAt: createdAt ?? this.createdAt,
      type: type ?? this.type,
      isRead: isRead ?? this.isRead,
      typeString: typeString ?? this.typeString,
      imageUrl: imageUrl ?? this.imageUrl,
      data: data ?? this.data,
    );
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    NotificationType parseType(dynamic val) {
      final str = val?.toString().toLowerCase() ?? '';
      if (str.contains('order')) return NotificationType.order;
      if (str.contains('pay') || str.contains('wallet')) return NotificationType.payment;
      if (str.contains('negotiat')) return NotificationType.negotiation;
      if (str.contains('bid') || str.contains('offer') || str.contains('auction')) {
        return NotificationType.bid;
      }
      if (str.contains('demand')) return NotificationType.demand;
      if (str.contains('group')) return NotificationType.group;
      if (str.contains('alert') || str.contains('warn')) return NotificationType.alert;
      if (str.contains('promo')) return NotificationType.promo;
      if (str.contains('system')) return NotificationType.system;
      return NotificationType.alert;
    }

    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      try {
        return DateTime.parse(val.toString()).toLocal();
      } catch (_) {
        return DateTime.now();
      }
    }

    Map<String, dynamic>? parseMap(dynamic val) {
      if (val is Map<String, dynamic>) return val;
      if (val is Map) return Map<String, dynamic>.from(val);
      return null;
    }

    final parsedMetadata = parseMap(json['metadata']) ??
        parseMap(json['additional_data']) ??
        parseMap(json['data']);

    final rawType = json['type']?.toString() ?? parsedMetadata?['type']?.toString();
    final isReadVal = json['isRead'] == true ||
        json['is_read'] == true ||
        json['read'] == true ||
        json['status'] == 'read';

    final text = json['message']?.toString() ??
        json['body']?.toString() ??
        json['content']?.toString() ??
        json['description']?.toString() ??
        '';

    final title = json['title']?.toString() ??
        json['subject']?.toString() ??
        (text.isNotEmpty ? (text.length > 30 ? text.substring(0, 30) : text) : 'Notification');

    final rawImage = json['image']?.toString() ??
        json['imageUrl']?.toString() ??
        json['image_url']?.toString();

    return AppNotification(
      id: json['id']?.toString() ??
          json['_id']?.toString() ??
          'notif_${DateTime.now().millisecondsSinceEpoch}',
      userId: json['userId']?.toString() ?? json['user_id']?.toString(),
      title: title,
      message: text,
      createdAt: parseDate(json['createdAt'] ?? json['created_at'] ?? json['timestamp']),
      type: parseType(rawType),
      isRead: isReadVal,
      typeString: rawType,
      imageUrl: (rawImage != null && rawImage.trim().isNotEmpty) ? rawImage.trim() : null,
      data: parsedMetadata,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    if (userId != null) 'userId': userId,
    'title': title,
    'message': message,
    'createdAt': createdAt.toIso8601String(),
    'type': type.name,
    'isRead': isRead,
    if (typeString != null) 'typeString': typeString,
    if (imageUrl != null) 'image': imageUrl,
    if (data != null) 'metadata': data,
  };
}

class GroupMessage {
  final String id;
  final String groupId;
  final String senderId;
  final String senderName;
  final String message;
  final DateTime createdAt;

  GroupMessage({
    required this.id,
    required this.groupId,
    required this.senderId,
    required this.senderName,
    required this.message,
    required this.createdAt,
  });

  factory GroupMessage.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      try {
        return DateTime.parse(val.toString());
      } catch (_) {
        return DateTime.now();
      }
    }

    final senderObj = json['sender'] is Map<String, dynamic> ? json['sender'] as Map<String, dynamic> : null;
    final userObj = json['user'] is Map<String, dynamic> ? json['user'] as Map<String, dynamic> : null;

    final sId = json['senderId']?.toString() ??
        json['sender_id']?.toString() ??
        json['userId']?.toString() ??
        json['user_id']?.toString() ??
        senderObj?['id']?.toString() ??
        userObj?['id']?.toString() ??
        '';

    final sName = json['senderName']?.toString() ??
        json['sender_name']?.toString() ??
        json['userName']?.toString() ??
        json['user_name']?.toString() ??
        senderObj?['name']?.toString() ??
        userObj?['name']?.toString() ??
        'User';

    return GroupMessage(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? 'msg_${DateTime.now().millisecondsSinceEpoch}',
      groupId: json['groupId']?.toString() ?? json['group_id']?.toString() ?? '',
      senderId: sId,
      senderName: sName,
      message: json['message']?.toString() ?? json['content']?.toString() ?? json['text']?.toString() ?? '',
      createdAt: parseDate(json['createdAt'] ?? json['created_at']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'groupId': groupId,
    'senderId': senderId,
    'senderName': senderName,
    'message': message,
    'createdAt': createdAt.toIso8601String(),
  };
}

class GroupMember {
  final String userId;
  final String name;
  final double contributionQuantity;
  final bool isPaid;
  final String phone;

  GroupMember({
    required this.userId,
    required this.name,
    required this.contributionQuantity,
    this.isPaid = false,
    this.phone = '',
  });

  factory GroupMember.fromJson(Map<String, dynamic> json) {
    final userObj = json['user'] is Map<String, dynamic> ? json['user'] as Map<String, dynamic> : null;
    final qty = (json['contributionQuantity'] ??
            json['contribution_quantity'] ??
            json['quantity'] ??
            json['contribution'] ??
            0)
        .toDouble();

    return GroupMember(
      userId: json['userId']?.toString() ??
          json['user_id']?.toString() ??
          userObj?['id']?.toString() ??
          json['id']?.toString() ??
          '',
      name: json['name']?.toString() ??
          userObj?['name']?.toString() ??
          'Member',
      contributionQuantity: qty,
      isPaid: json['isPaid'] == true || json['is_paid'] == true,
      phone: json['phone']?.toString() ?? userObj?['phone']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'name': name,
    'contributionQuantity': contributionQuantity,
    'isPaid': isPaid,
    'phone': phone,
  };
}

class BuyingGroup {
  final String id;
  final String name;
  final String productName;
  final String category;
  final double targetQuantity;
  final double filledQuantity;
  final double pricePerKg;
  final String deliveryLocation;
  final String createdBy;
  final List<GroupMember> members;
  final List<GroupMessage> messages;
  final DateTime expiryDate;
  final GroupBuyStatus status;
  final String? linkedDemandId;
  final double initialContribution;
  final String? groupImage;
  final DateTime? createdAt;

  BuyingGroup({
    required this.id,
    required this.name,
    required this.productName,
    required this.category,
    required this.targetQuantity,
    required this.filledQuantity,
    required this.pricePerKg,
    required this.deliveryLocation,
    required this.createdBy,
    required this.members,
    required this.messages,
    required this.expiryDate,
    this.status = GroupBuyStatus.open,
    this.linkedDemandId,
    this.initialContribution = 0.0,
    this.groupImage,
    this.createdAt,
  });

  BuyingGroup copyWith({
    List<GroupMember>? members,
    List<GroupMessage>? messages,
    double? filledQuantity,
    GroupBuyStatus? status,
    String? linkedDemandId,
    double? initialContribution,
    String? groupImage,
    DateTime? createdAt,
  }) {
    return BuyingGroup(
      id: id,
      name: name,
      productName: productName,
      category: category,
      targetQuantity: targetQuantity,
      filledQuantity: filledQuantity ?? this.filledQuantity,
      pricePerKg: pricePerKg,
      deliveryLocation: deliveryLocation,
      createdBy: createdBy,
      members: members ?? this.members,
      messages: messages ?? this.messages,
      expiryDate: expiryDate,
      status: status ?? this.status,
      linkedDemandId: linkedDemandId ?? this.linkedDemandId,
      initialContribution: initialContribution ?? this.initialContribution,
      groupImage: groupImage ?? this.groupImage,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory BuyingGroup.fromJson(Map<String, dynamic> json) {
    GroupBuyStatus parseStatus(dynamic val) {
      final str = val?.toString().toLowerCase();
      if (str == 'active') return GroupBuyStatus.active;
      if (str == 'fulfilled') return GroupBuyStatus.fulfilled;
      if (str == 'cancelled' || str == 'canceled') return GroupBuyStatus.cancelled;
      return GroupBuyStatus.open;
    }

    DateTime parseDate(dynamic val, DateTime fallback) {
      if (val == null) return fallback;
      try {
        return DateTime.parse(val.toString());
      } catch (_) {
        return fallback;
      }
    }

    final membersList = (json['members'] as List?)
            ?.map((m) => m is Map<String, dynamic> ? GroupMember.fromJson(m) : null)
            .whereType<GroupMember>()
            .toList() ??
        [];

    final messagesList = (json['messages'] as List?)
            ?.map((m) => m is Map<String, dynamic> ? GroupMessage.fromJson(m) : null)
            .whereType<GroupMessage>()
            .toList() ??
        [];

    final createdByVal = json['createdBy'] ?? json['created_by'] ?? json['creatorId'] ?? json['userId'];
    final creatorId = createdByVal is Map ? (createdByVal['id']?.toString() ?? '') : (createdByVal?.toString() ?? '');

    final targetQty = (json['targetQuantity'] ?? json['target_quantity'] ?? 0).toDouble();
    final initContrib = (json['initialContribution'] ?? json['initial_contribution'] ?? 0).toDouble();
    final filledQty = (json['filledQuantity'] ??
            json['filled_quantity'] ??
            json['currentQuantity'] ??
            json['current_quantity'] ??
            (initContrib > 0 ? initContrib : 0))
        .toDouble();

    return BuyingGroup(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? json['groupId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      productName: json['productName']?.toString() ?? json['product_name']?.toString() ?? '',
      category: json['category']?.toString() ?? 'Vegetables',
      targetQuantity: targetQty,
      filledQuantity: filledQty,
      pricePerKg: (json['pricePerKg'] ?? json['price_per_kg'] ?? 0).toDouble(),
      deliveryLocation: json['deliveryLocation']?.toString() ?? json['delivery_location']?.toString() ?? '',
      createdBy: creatorId,
      members: membersList,
      messages: messagesList,
      expiryDate: parseDate(json['expiryDate'] ?? json['expiry_date'], DateTime.now().add(const Duration(days: 7))),
      status: parseStatus(json['status']),
      linkedDemandId: json['linkedDemandId']?.toString() ??
          json['linked_demand_id']?.toString() ??
          json['demandId']?.toString() ??
          json['demand_id']?.toString(),
      initialContribution: initContrib,
      groupImage: json['groupImage']?.toString() ?? json['group_image']?.toString(),
      createdAt: json['createdAt'] != null || json['created_at'] != null
          ? parseDate(json['createdAt'] ?? json['created_at'], DateTime.now())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'productName': productName,
    'category': category,
    'targetQuantity': targetQuantity,
    'filledQuantity': filledQuantity,
    'pricePerKg': pricePerKg,
    'deliveryLocation': deliveryLocation,
    'createdBy': createdBy,
    'members': members.map((m) => m.toJson()).toList(),
    'messages': messages.map((m) => m.toJson()).toList(),
    'expiryDate': expiryDate.toIso8601String(),
    'status': status.name,
    'linkedDemandId': linkedDemandId,
    'initialContribution': initialContribution,
    'groupImage': groupImage,
    'createdAt': createdAt?.toIso8601String(),
  };
}

class ReviewUserSummary {
  final String id;
  final String name;
  final String role;
  final double rating;
  final int ratingCount;
  final String? avatarUrl;
  final int? totalReviews;

  const ReviewUserSummary({
    required this.id,
    required this.name,
    required this.role,
    required this.rating,
    required this.ratingCount,
    this.avatarUrl,
    this.totalReviews,
  });

  factory ReviewUserSummary.fromJson(
    Map<String, dynamic> json, {
    int? totalReviews,
  }) {
    final parsedRating = (json['rating'] is num)
        ? (json['rating'] as num).toDouble()
        : (double.tryParse(json['rating']?.toString() ?? '0') ?? 0.0);
    final parsedCount = (json['ratingCount'] is num)
        ? (json['ratingCount'] as num).toInt()
        : (int.tryParse(
                (json['ratingCount'] ?? json['rating_count'] ?? '0').toString(),
              ) ??
            0);
    final rawAvatar =
        (json['avatarUrl'] ?? json['avatar_url'])?.toString().trim();

    return ReviewUserSummary(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString().trim(),
      role: (json['role'] ?? '').toString().trim(),
      rating: parsedRating,
      ratingCount: parsedCount,
      avatarUrl: (rawAvatar != null && rawAvatar.isNotEmpty) ? rawAvatar : null,
      totalReviews: totalReviews,
    );
  }
}

class Review {
  final String id;
  final String reviewerId;
  final String revieweeId;
  final String? orderId;
  final double rating;
  final String? comment;
  final DateTime createdAt;
  final String? reviewerName;
  final String? reviewerAvatarUrl;
  final String? reviewerRole;

  Review({
    required this.id,
    required this.reviewerId,
    required this.revieweeId,
    this.orderId,
    required this.rating,
    this.comment,
    required this.createdAt,
    this.reviewerName,
    this.reviewerAvatarUrl,
    this.reviewerRole,
  });

  factory Review.fromJson(Map<String, dynamic> json) {
    final reviewerMap = json['reviewer'] is Map
        ? Map<String, dynamic>.from(json['reviewer'] as Map)
        : null;
    final rawReviewerName =
        (reviewerMap?['name'] ?? json['reviewerName'] ?? json['reviewer_name'])
            ?.toString()
            .trim();
    final rawReviewerAvatar = (reviewerMap?['avatarUrl'] ??
            reviewerMap?['avatar_url'] ??
            json['reviewerAvatarUrl'])
        ?.toString()
        .trim();
    final rawReviewerRole =
        (reviewerMap?['role'] ?? json['reviewerRole'] ?? json['reviewer_role'])
            ?.toString()
            .trim();

    final parsedReviewerId = json['reviewerId']?.toString() ??
        json['reviewer_id']?.toString() ??
        reviewerMap?['id']?.toString() ??
        json['userId']?.toString() ??
        '';

    return Review(
      id: json['id']?.toString() ??
          json['_id']?.toString() ??
          json['reviewId']?.toString() ??
          'rev_${DateTime.now().millisecondsSinceEpoch}',
      reviewerId: parsedReviewerId,
      revieweeId: json['revieweeId']?.toString() ??
          json['reviewee_id']?.toString() ??
          json['targetUserId']?.toString() ??
          '',
      orderId: json['orderId']?.toString() ?? json['order_id']?.toString(),
      rating: (json['rating'] is num)
          ? (json['rating'] as num).toDouble()
          : (double.tryParse(json['rating']?.toString() ?? '0') ?? 0.0),
      comment: json['comment']?.toString() ?? json['review']?.toString(),
      createdAt: DateTime.tryParse(
            json['createdAt']?.toString() ??
                json['created_at']?.toString() ??
                '',
          ) ??
          DateTime.now(),
      reviewerName: (rawReviewerName != null && rawReviewerName.isNotEmpty)
          ? rawReviewerName
          : null,
      reviewerAvatarUrl:
          (rawReviewerAvatar != null && rawReviewerAvatar.isNotEmpty)
              ? rawReviewerAvatar
              : null,
      reviewerRole: (rawReviewerRole != null && rawReviewerRole.isNotEmpty)
          ? rawReviewerRole
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'reviewerId': reviewerId,
      'revieweeId': revieweeId,
      if (orderId != null) 'orderId': orderId,
      'rating': rating,
      if (comment != null) 'comment': comment,
      'createdAt': createdAt.toIso8601String(),
      if (reviewerName != null) 'reviewerName': reviewerName,
      if (reviewerAvatarUrl != null) 'reviewerAvatarUrl': reviewerAvatarUrl,
      if (reviewerRole != null) 'reviewerRole': reviewerRole,
    };
  }

  Review copyWith({
    String? id,
    String? reviewerId,
    String? revieweeId,
    String? orderId,
    double? rating,
    String? comment,
    DateTime? createdAt,
    String? reviewerName,
    String? reviewerAvatarUrl,
    String? reviewerRole,
  }) {
    return Review(
      id: id ?? this.id,
      reviewerId: reviewerId ?? this.reviewerId,
      revieweeId: revieweeId ?? this.revieweeId,
      orderId: orderId ?? this.orderId,
      rating: rating ?? this.rating,
      comment: comment ?? this.comment,
      createdAt: createdAt ?? this.createdAt,
      reviewerName: reviewerName ?? this.reviewerName,
      reviewerAvatarUrl: reviewerAvatarUrl ?? this.reviewerAvatarUrl,
      reviewerRole: reviewerRole ?? this.reviewerRole,
    );
  }
}
