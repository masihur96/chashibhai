import '../../../../core/constants/api_path.dart';
import '../../../../core/models/models.dart';

enum AdvertisementType {
  product,
  demand;

  String get apiValue {
    switch (this) {
      case AdvertisementType.product:
        return 'product';
      case AdvertisementType.demand:
        return 'demand';
    }
  }

  String label({bool isBangla = false}) {
    switch (this) {
      case AdvertisementType.product:
        return isBangla ? 'পণ্য' : 'Product';
      case AdvertisementType.demand:
        return isBangla ? 'চাহিদা' : 'Demand';
    }
  }

  static AdvertisementType fromString(dynamic raw) {
    final normalized = (raw ?? '').toString().trim().toLowerCase();
    if (normalized == 'demand') return AdvertisementType.demand;
    return AdvertisementType.product;
  }
}

enum AdvertisementScheduleStatus {
  live,
  scheduled,
  expired,
  inactive;

  String label({bool isBangla = false}) {
    switch (this) {
      case AdvertisementScheduleStatus.live:
        return isBangla ? 'সক্রিয়' : 'Live';
      case AdvertisementScheduleStatus.scheduled:
        return isBangla ? 'নির্ধারিত' : 'Scheduled';
      case AdvertisementScheduleStatus.expired:
        return isBangla ? 'মেয়াদোত্তীর্ণ' : 'Expired';
      case AdvertisementScheduleStatus.inactive:
        return isBangla ? 'নিষ্ক্রিয়' : 'Inactive';
    }
  }
}

class AdvertisementModel {
  final String id;
  final String? title;
  final AdvertisementType type;
  final String bannerUrl;
  final String? productId;
  final String? demandId;
  final bool isActive;
  final int displayOrder;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final Product? product;
  final DemandPost? demand;

  const AdvertisementModel({
    required this.id,
    this.title,
    required this.type,
    required this.bannerUrl,
    this.productId,
    this.demandId,
    this.isActive = true,
    this.displayOrder = 0,
    this.startDate,
    this.endDate,
    this.createdAt,
    this.updatedAt,
    this.product,
    this.demand,
  });

  /// Returns the linked productId or demandId depending on [type].
  String? get targetId {
    if (type == AdvertisementType.product) {
      return (productId != null && productId!.isNotEmpty)
          ? productId
          : product?.id;
    }
    return (demandId != null && demandId!.isNotEmpty)
        ? demandId
        : demand?.id;
  }

  /// Resolves relative server URLs (e.g. `/uploads/...`) against `ApiPath.serverOrigin`.
  String get resolvedBannerUrl {
    final trimmed = bannerUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('data:image')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) {
      return '${ApiPath.serverOrigin}$trimmed';
    }
    return '${ApiPath.serverOrigin}/$trimmed';
  }

  /// Human-friendly display title falling back to linked entity name.
  String get displayTitle {
    if (title != null && title!.trim().isNotEmpty) {
      return title!.trim();
    }
    if (type == AdvertisementType.product &&
        product != null &&
        product!.productName.trim().isNotEmpty) {
      return product!.productName.trim();
    }
    if (type == AdvertisementType.demand &&
        demand != null &&
        demand!.productName.trim().isNotEmpty) {
      return demand!.productName.trim();
    }
    return type == AdvertisementType.product
        ? 'Featured Product'
        : 'Featured Demand';
  }

  /// Evaluates current schedule state at [now] (defaults to `DateTime.now()`).
  AdvertisementScheduleStatus scheduleStatusAt([DateTime? now]) {
    if (!isActive) return AdvertisementScheduleStatus.inactive;
    final ref = now ?? DateTime.now();
    if (startDate != null && ref.isBefore(startDate!)) {
      return AdvertisementScheduleStatus.scheduled;
    }
    if (endDate != null && ref.isAfter(endDate!)) {
      return AdvertisementScheduleStatus.expired;
    }
    return AdvertisementScheduleStatus.live;
  }

  AdvertisementScheduleStatus get scheduleStatus => scheduleStatusAt();

  bool get isLiveNow => scheduleStatus == AdvertisementScheduleStatus.live;

  AdvertisementModel copyWith({
    String? id,
    String? title,
    bool clearTitle = false,
    AdvertisementType? type,
    String? bannerUrl,
    String? productId,
    bool clearProductId = false,
    String? demandId,
    bool clearDemandId = false,
    bool? isActive,
    int? displayOrder,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    Product? product,
    DemandPost? demand,
  }) {
    return AdvertisementModel(
      id: id ?? this.id,
      title: clearTitle ? null : (title ?? this.title),
      type: type ?? this.type,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      productId: clearProductId ? null : (productId ?? this.productId),
      demandId: clearDemandId ? null : (demandId ?? this.demandId),
      isActive: isActive ?? this.isActive,
      displayOrder: displayOrder ?? this.displayOrder,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      product: product ?? this.product,
      demand: demand ?? this.demand,
    );
  }

  factory AdvertisementModel.fromJson(Map<String, dynamic> json) {
    String? parseStr(dynamic val) {
      if (val == null) return null;
      final str = val.toString().trim();
      return str.isEmpty ? null : str;
    }

    bool parseBool(dynamic val, {bool fallback = true}) {
      if (val == null) return fallback;
      if (val is bool) return val;
      if (val is num) return val != 0;
      final str = val.toString().trim().toLowerCase();
      if (str == 'true' || str == '1') return true;
      if (str == 'false' || str == '0') return false;
      return fallback;
    }

    int parseInt(dynamic val, {int fallback = 0}) {
      if (val == null) return fallback;
      if (val is int) return val;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString().trim()) ?? fallback;
    }

    DateTime? parseDate(dynamic val) {
      if (val == null) return null;
      final str = val.toString().trim();
      if (str.isEmpty) return null;
      return DateTime.tryParse(str);
    }

    Product? parsedProduct;
    if (json['product'] is Map<String, dynamic>) {
      try {
        parsedProduct = Product.fromJson(
          json['product'] as Map<String, dynamic>,
        );
      } catch (_) {}
    } else if (json['product'] is Map) {
      try {
        parsedProduct = Product.fromJson(
          Map<String, dynamic>.from(json['product'] as Map),
        );
      } catch (_) {}
    }

    DemandPost? parsedDemand;
    if (json['demand'] is Map<String, dynamic>) {
      try {
        parsedDemand = DemandPost.fromJson(
          json['demand'] as Map<String, dynamic>,
        );
      } catch (_) {}
    } else if (json['demand'] is Map) {
      try {
        parsedDemand = DemandPost.fromJson(
          Map<String, dynamic>.from(json['demand'] as Map),
        );
      } catch (_) {}
    }

    final rawBanner = parseStr(
          json['bannerUrl'] ??
              json['banner_url'] ??
              json['imageUrl'] ??
              json['image_url'] ??
              json['banner'],
        ) ??
        '';

    final rawProductId =
        parseStr(json['productId'] ?? json['product_id']) ?? parsedProduct?.id;
    final rawDemandId =
        parseStr(json['demandId'] ?? json['demand_id']) ?? parsedDemand?.id;

    final rawType = json['type'];
    final type = rawType != null
        ? AdvertisementType.fromString(rawType)
        : (rawDemandId != null && rawProductId == null
              ? AdvertisementType.demand
              : AdvertisementType.product);

    return AdvertisementModel(
      id: parseStr(json['id'] ?? json['_id']) ?? '',
      title: parseStr(json['title']),
      type: type,
      bannerUrl: rawBanner,
      productId: rawProductId,
      demandId: rawDemandId,
      isActive: parseBool(json['isActive'] ?? json['is_active'], fallback: true),
      displayOrder: parseInt(
        json['displayOrder'] ?? json['display_order'],
        fallback: 0,
      ),
      startDate: parseDate(json['startDate'] ?? json['start_date']),
      endDate: parseDate(json['endDate'] ?? json['end_date']),
      createdAt: parseDate(json['createdAt'] ?? json['created_at']),
      updatedAt: parseDate(json['updatedAt'] ?? json['updated_at']),
      product: parsedProduct,
      demand: parsedDemand,
    );
  }
}

class AdvertisementsPageResponse {
  final List<AdvertisementModel> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const AdvertisementsPageResponse({
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
  });

  factory AdvertisementsPageResponse.fromJson(
    dynamic decoded, {
    int page = 1,
    int limit = 20,
  }) {
    List<dynamic> rawList = const [];
    Map<String, dynamic>? meta;

    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map) {
      final map = Map<String, dynamic>.from(decoded);
      if (map['meta'] is Map) {
        meta = Map<String, dynamic>.from(map['meta'] as Map);
      } else if (map['pagination'] is Map) {
        meta = Map<String, dynamic>.from(map['pagination'] as Map);
      }

      final data = map['data'];
      if (data is List) {
        rawList = data;
      } else if (data is Map) {
        final dataMap = Map<String, dynamic>.from(data);
        if (dataMap['meta'] is Map) {
          meta ??= Map<String, dynamic>.from(dataMap['meta'] as Map);
        }
        final nested =
            dataMap['items'] ??
            dataMap['advertisements'] ??
            dataMap['banners'] ??
            dataMap['data'];
        if (nested is List) {
          rawList = nested;
        }
      } else if (map['items'] is List) {
        rawList = map['items'] as List;
      } else if (map['advertisements'] is List) {
        rawList = map['advertisements'] as List;
      }
    }

    final parsedItems = rawList
        .whereType<Map>()
        .map((e) => AdvertisementModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    int parseInt(dynamic v, int fallback) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? fallback;
    }

    final total = parseInt(meta?['total'], parsedItems.length);
    final currentPage = parseInt(meta?['page'], page);
    final currentLimit = parseInt(meta?['limit'], limit);
    final computedTotalPages = currentLimit > 0
        ? (total / currentLimit).ceil()
        : 1;
    final totalPages = parseInt(
      meta?['totalPages'] ?? meta?['total_pages'],
      computedTotalPages,
    );

    return AdvertisementsPageResponse(
      items: parsedItems,
      total: total,
      page: currentPage < 1 ? 1 : currentPage,
      limit: currentLimit < 1 ? limit : currentLimit,
      totalPages: totalPages < 1 ? 1 : totalPages,
    );
  }
}
