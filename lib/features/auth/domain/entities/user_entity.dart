class UserEntity {
  final String? id;
  final String name;
  final String phone;
  final String role;
  final String? email;
  final String? token;
  final String? refreshToken;
  final String? avatarUrl;
  final String? district;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String? nidNumber;
  final String? nidFrontUrl;
  final String? nidBackUrl;
  final String? kycStatus;
  final bool isVerified;
  final double walletBalance;
  final double rating;

  const UserEntity({
    this.id,
    required this.name,
    required this.phone,
    required this.role,
    this.email,
    this.token,
    this.refreshToken,
    this.avatarUrl,
    this.district,
    this.address,
    this.latitude,
    this.longitude,
    this.nidNumber,
    this.nidFrontUrl,
    this.nidBackUrl,
    this.kycStatus,
    this.isVerified = false,
    this.walletBalance = 0.0,
    this.rating = 0.0,
  });
}
