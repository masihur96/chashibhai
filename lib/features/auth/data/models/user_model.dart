import '../../domain/entities/user_entity.dart';

class UserModel extends UserEntity {
  const UserModel({
    super.id,
    required super.name,
    required super.phone,
    required super.role,
    super.email,
    super.token,
    super.refreshToken,
    super.avatarUrl,
    super.district,
    super.address,
    super.latitude,
    super.longitude,
    super.nidNumber,
    super.nidFrontUrl,
    super.nidBackUrl,
    super.kycStatus,
    super.isVerified,
    super.walletBalance,
    super.rating,
  });

  factory UserModel.fromJson(
    Map<String, dynamic> json, [
    String? fallbackToken,
    String? fallbackRefreshToken,
  ]) {
    // Extract tokens from root or nested objects
    String? token = json['token'] as String? ??
        json['accessToken'] as String? ??
        json['access_token'] as String?;

    String? refreshToken = json['refreshToken'] as String? ??
        json['refresh_token'] as String?;

    if (json.containsKey('data') && json['data'] is Map<String, dynamic>) {
      final dataMap = json['data'] as Map<String, dynamic>;
      token ??= dataMap['token'] as String? ??
          dataMap['accessToken'] as String? ??
          dataMap['access_token'] as String?;

      refreshToken ??= dataMap['refreshToken'] as String? ??
          dataMap['refresh_token'] as String?;

      if (dataMap.containsKey('tokens') && dataMap['tokens'] is Map<String, dynamic>) {
        final tokensMap = dataMap['tokens'] as Map<String, dynamic>;
        token ??= tokensMap['accessToken'] as String? ??
            tokensMap['access_token'] as String? ??
            tokensMap['token'] as String?;
        refreshToken ??= tokensMap['refreshToken'] as String? ??
            tokensMap['refresh_token'] as String?;
      }
    }

    // Drill down to the inner user map (handles { data: { user: { role: "farmer", ... } } })
    Map<String, dynamic> userMap = json;
    while (true) {
      if (userMap.containsKey('data') && userMap['data'] is Map<String, dynamic>) {
        userMap = userMap['data'] as Map<String, dynamic>;
      } else if (userMap.containsKey('user') && userMap['user'] is Map<String, dynamic>) {
        userMap = userMap['user'] as Map<String, dynamic>;
      } else {
        break;
      }
    }

    token ??= userMap['token'] as String? ??
        userMap['accessToken'] as String? ??
        userMap['access_token'] as String? ??
        fallbackToken;

    refreshToken ??= userMap['refreshToken'] as String? ??
        userMap['refresh_token'] as String? ??
        fallbackRefreshToken;

    final rawName = userMap['name'] ?? userMap['fullName'] ?? userMap['username'];
    final name = (rawName != null && rawName.toString().isNotEmpty)
        ? rawName.toString()
        : (userMap['phone'] != null && userMap['phone'].toString().isNotEmpty
            ? userMap['phone'].toString()
            : 'User');

    // Extract role accurately from nested userMap (e.g. "farmer", "buyer", "admin")
    final role = (userMap['role'] ?? 'buyer').toString();
    final district = userMap['district']?.toString();

    final locationMap = userMap['location'] is Map
        ? Map<String, dynamic>.from(userMap['location'] as Map)
        : null;

    String? parseOptionalString(dynamic val) {
      if (val == null) return null;
      final s = val.toString().trim();
      if (s.isEmpty || s.toLowerCase() == 'null') return null;
      return s;
    }

    double parseDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? 0.0;
    }

    double? parseNullableDouble(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString().trim());
    }

    final address = parseOptionalString(
      userMap['address'] ??
          userMap['fullAddress'] ??
          userMap['full_address'] ??
          locationMap?['address'],
    );

    double? latitude = parseNullableDouble(
      userMap['latitude'] ??
          userMap['lat'] ??
          locationMap?['latitude'] ??
          locationMap?['lat'],
    );
    double? longitude = parseNullableDouble(
      userMap['longitude'] ??
          userMap['lng'] ??
          userMap['long'] ??
          locationMap?['longitude'] ??
          locationMap?['lng'] ??
          locationMap?['long'],
    );

    // Support GeoJSON coordinates: [lng, lat]
    final coords = locationMap?['coordinates'];
    if ((latitude == null || longitude == null) &&
        coords is List &&
        coords.length >= 2) {
      longitude ??= parseNullableDouble(coords[0]);
      latitude ??= parseNullableDouble(coords[1]);
    }

    final kycMap = userMap['kyc'] is Map
        ? Map<String, dynamic>.from(userMap['kyc'] as Map)
        : null;

    final nidNumber = parseOptionalString(
      userMap['nidNumber'] ??
          userMap['nid_number'] ??
          userMap['nid'] ??
          kycMap?['nidNumber'] ??
          kycMap?['nid_number'],
    );
    final nidFrontUrl = parseOptionalString(
      userMap['nidFront'] ??
          userMap['nidFrontUrl'] ??
          userMap['nid_front'] ??
          userMap['nid_front_url'] ??
          kycMap?['nidFront'] ??
          kycMap?['nidFrontUrl'] ??
          kycMap?['nid_front'] ??
          kycMap?['nid_front_url'],
    );
    final nidBackUrl = parseOptionalString(
      userMap['nidBack'] ??
          userMap['nidBackUrl'] ??
          userMap['nid_back'] ??
          userMap['nid_back_url'] ??
          kycMap?['nidBack'] ??
          kycMap?['nidBackUrl'] ??
          kycMap?['nid_back'] ??
          kycMap?['nid_back_url'],
    );
    final kycStatus = parseOptionalString(
      userMap['kycStatus'] ??
          userMap['kyc_status'] ??
          kycMap?['status'],
    );

    return UserModel(
      id: (userMap['id'] ?? userMap['_id'] ?? userMap['sub'] ?? userMap['supabaseId'])?.toString(),
      name: name,
      phone: (userMap['phone'] ?? userMap['phoneNumber'] ?? '').toString(),
      role: role,
      email: parseOptionalString(userMap['email']),
      token: token,
      refreshToken: refreshToken,
      avatarUrl: parseOptionalString(
        userMap['avatarUrl'] ?? userMap['avatar_url'] ?? userMap['avatar'],
      ),
      district: parseOptionalString(district),
      address: address,
      latitude: latitude,
      longitude: longitude,
      nidNumber: nidNumber,
      nidFrontUrl: nidFrontUrl,
      nidBackUrl: nidBackUrl,
      kycStatus: kycStatus,
      isVerified: userMap['isVerified'] == true || userMap['is_verified'] == true,
      walletBalance: parseDouble(userMap['walletBalance'] ?? userMap['wallet_balance']),
      rating: parseDouble(userMap['rating']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'role': role,
      if (email != null) 'email': email,
      if (token != null) 'token': token,
      if (refreshToken != null) 'refreshToken': refreshToken,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      if (district != null) 'district': district,
      if (address != null) 'address': address,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (nidNumber != null) 'nidNumber': nidNumber,
      if (nidFrontUrl != null) 'nidFront': nidFrontUrl,
      if (nidBackUrl != null) 'nidBack': nidBackUrl,
      if (kycStatus != null) 'kycStatus': kycStatus,
      'isVerified': isVerified,
    };
  }
}
