class AdminUserModel {
  final String id;
  final String name;
  final String phone;
  final String role; // 'farmer', 'buyer', 'admin'
  final String? email;
  final String? avatarUrl;
  final String? district;
  final String? address;
  final double? latitude;
  final double? longitude;
  final bool isVerified;
  final bool nidVerified;
  final bool isBanned;
  final double rating;
  final int ratingCount;
  final double walletBalance;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? deletedAt;
  final String? nidNumber;
  final String? nidFrontUrl;
  final String? nidBackUrl;
  final String? fcmToken;

  const AdminUserModel({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    this.email,
    this.avatarUrl,
    this.district,
    this.address,
    this.latitude,
    this.longitude,
    this.isVerified = false,
    this.nidVerified = false,
    this.isBanned = false,
    this.rating = 0.0,
    this.ratingCount = 0,
    this.walletBalance = 0.0,
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
    this.nidNumber,
    this.nidFrontUrl,
    this.nidBackUrl,
    this.fcmToken,
  });

  String? get nid => nidNumber;
  bool get hasNidNumber => nidNumber != null && nidNumber!.trim().isNotEmpty;
  bool get hasNidFront => nidFrontUrl != null && nidFrontUrl!.trim().isNotEmpty;
  bool get hasNidBack => nidBackUrl != null && nidBackUrl!.trim().isNotEmpty;
  bool get hasAnyKycData => hasNidNumber || hasNidFront || hasNidBack;
  bool get hasCompleteKycData => hasNidNumber && hasNidFront && hasNidBack;
  bool get hasCoordinates => latitude != null && longitude != null;
  bool get isDeleted => deletedAt != null;
  bool get hasFcmToken => fcmToken != null && fcmToken!.trim().isNotEmpty;

  static String? _parseOptionalString(dynamic value) {
    if (value == null) return null;
    final trimmed = value.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value == null) return 0.0;
    return double.tryParse(value.toString()) ?? 0.0;
  }

  static double? _parseOptionalDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value == null) return 0;
    return int.tryParse(value.toString()) ?? 0;
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  factory AdminUserModel.fromJson(Map<String, dynamic> json) {
    return AdminUserModel(
      id: (json['id'] ?? json['_id'] ?? json['uuid'] ?? 'u_${DateTime.now().millisecondsSinceEpoch}').toString(),
      name: (json['name'] ?? json['fullName'] ?? json['full_name'] ?? 'User').toString(),
      phone: (json['phone'] ?? json['phoneNumber'] ?? json['mobile'] ?? '').toString(),
      role: (json['role'] ?? 'buyer').toString().toLowerCase(),
      email: _parseOptionalString(json['email']),
      avatarUrl: _parseOptionalString(json['avatarUrl'] ?? json['avatar_url'] ?? json['avatar']),
      district: _parseOptionalString(json['district'] ?? json['location']),
      address: _parseOptionalString(json['address']),
      latitude: _parseOptionalDouble(json['latitude'] ?? json['lat']),
      longitude: _parseOptionalDouble(json['longitude'] ?? json['lng'] ?? json['lon']),
      isVerified: json['isVerified'] == true || json['is_verified'] == true || json['verified'] == true,
      nidVerified: json['nidVerified'] == true || json['nid_verified'] == true,
      isBanned: json['isBanned'] == true || json['is_banned'] == true || json['banned'] == true,
      rating: _parseDouble(json['rating']),
      ratingCount: _parseInt(json['ratingCount'] ?? json['rating_count']),
      walletBalance: _parseDouble(json['walletBalance'] ?? json['wallet_balance']),
      createdAt: _parseDateTime(json['createdAt'] ?? json['created_at']),
      updatedAt: _parseDateTime(json['updatedAt'] ?? json['updated_at']),
      deletedAt: _parseDateTime(json['deletedAt'] ?? json['deleted_at']),
      nidNumber: _parseOptionalString(json['nidNumber'] ?? json['nid_number'] ?? json['nid']),
      nidFrontUrl: _parseOptionalString(json['nidFrontUrl'] ?? json['nid_front_url']),
      nidBackUrl: _parseOptionalString(json['nidBackUrl'] ?? json['nid_back_url']),
      fcmToken: _parseOptionalString(json['fcmToken'] ?? json['fcm_token']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'role': role,
      'email': email,
      'avatarUrl': avatarUrl,
      'district': district,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'isVerified': isVerified,
      'nidVerified': nidVerified,
      'isBanned': isBanned,
      'rating': rating,
      'ratingCount': ratingCount,
      'walletBalance': walletBalance,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'deletedAt': deletedAt?.toIso8601String(),
      'nidNumber': nidNumber,
      'nidFrontUrl': nidFrontUrl,
      'nidBackUrl': nidBackUrl,
      'fcmToken': fcmToken,
    };
  }

  AdminUserModel copyWith({
    String? id,
    String? name,
    String? phone,
    String? role,
    String? email,
    String? avatarUrl,
    String? district,
    String? address,
    double? latitude,
    double? longitude,
    bool? isVerified,
    bool? nidVerified,
    bool? isBanned,
    double? rating,
    int? ratingCount,
    double? walletBalance,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    String? nidNumber,
    String? nidFrontUrl,
    String? nidBackUrl,
    String? fcmToken,
    String? nid,
  }) {
    return AdminUserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      district: district ?? this.district,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isVerified: isVerified ?? this.isVerified,
      nidVerified: nidVerified ?? this.nidVerified,
      isBanned: isBanned ?? this.isBanned,
      rating: rating ?? this.rating,
      ratingCount: ratingCount ?? this.ratingCount,
      walletBalance: walletBalance ?? this.walletBalance,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      nidNumber: nidNumber ?? nid ?? this.nidNumber,
      nidFrontUrl: nidFrontUrl ?? this.nidFrontUrl,
      nidBackUrl: nidBackUrl ?? this.nidBackUrl,
      fcmToken: fcmToken ?? this.fcmToken,
    );
  }
}

class AdminUsersResponseModel {
  final List<AdminUserModel> users;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const AdminUsersResponseModel({
    required this.users,
    this.total = 0,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  factory AdminUsersResponseModel.fromJson(dynamic json, {int page = 1, int limit = 20}) {
    List<AdminUserModel> userList = [];
    int totalCount = 0;
    int curPage = page;
    int pageLimit = limit;
    int pages = 1;

    if (json is Map<String, dynamic>) {
      dynamic rawUsers = json['data'] ?? json['users'] ?? json['items'];
      if (rawUsers is Map<String, dynamic>) {
        if (rawUsers['users'] is List) rawUsers = rawUsers['users'];
        else if (rawUsers['data'] is List) rawUsers = rawUsers['data'];
        else if (rawUsers['items'] is List) rawUsers = rawUsers['items'];
      }

      if (rawUsers is List) {
        userList = rawUsers.whereType<Map<String, dynamic>>().map((e) => AdminUserModel.fromJson(e)).toList();
      }

      final meta = json['meta'] ?? json['pagination'] ?? (json['data'] is Map ? json['data']['meta'] : null);
      if (meta is Map<String, dynamic>) {
        totalCount = (meta['total'] as num?)?.toInt() ?? (meta['totalCount'] as num?)?.toInt() ?? userList.length;
        curPage = (meta['page'] as num?)?.toInt() ?? (meta['currentPage'] as num?)?.toInt() ?? page;
        pageLimit = (meta['limit'] as num?)?.toInt() ?? (meta['pageSize'] as num?)?.toInt() ?? limit;
        pages = (meta['totalPages'] as num?)?.toInt() ?? (meta['pageCount'] as num?)?.toInt() ?? 1;
      } else {
        totalCount = (json['total'] as num?)?.toInt() ?? userList.length;
        pages = (totalCount / pageLimit).ceil().clamp(1, 9999);
      }
    } else if (json is List) {
      userList = json.whereType<Map<String, dynamic>>().map((e) => AdminUserModel.fromJson(e)).toList();
      totalCount = userList.length;
      pages = (totalCount / pageLimit).ceil().clamp(1, 9999);
    }

    return AdminUsersResponseModel(
      users: userList,
      total: totalCount,
      page: curPage,
      limit: pageLimit,
      totalPages: pages,
    );
  }
}
