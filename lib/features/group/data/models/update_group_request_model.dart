class UpdateGroupRequestModel {
  final String name;
  final String productName;
  final String category;
  final double targetQuantity;
  final double pricePerKg;
  final String deliveryLocation;
  final DateTime expiryDate;
  final String status;
  final String? groupImage;

  const UpdateGroupRequestModel({
    required this.name,
    required this.productName,
    required this.category,
    required this.targetQuantity,
    required this.pricePerKg,
    required this.deliveryLocation,
    required this.expiryDate,
    this.status = 'open',
    this.groupImage,
  });

  Map<String, dynamic> toJson() {
    final cat = category.toLowerCase().trim();
    final expiryUtc = expiryDate.toUtc().toIso8601String();
    final targetNum = targetQuantity == targetQuantity.roundToDouble()
        ? targetQuantity.toInt()
        : targetQuantity;
    final priceNum = pricePerKg == pricePerKg.roundToDouble()
        ? pricePerKg.toInt()
        : pricePerKg;
    final trimmedImage = groupImage?.trim();

    return {
      'name': name.trim(),
      'productName': productName.trim(),
      'product_name': productName.trim(),
      'category': cat,
      'targetQuantity': targetNum,
      'target_quantity': targetNum,
      'pricePerKg': priceNum,
      'price_per_kg': priceNum,
      'deliveryLocation': deliveryLocation.trim(),
      'delivery_location': deliveryLocation.trim(),
      'expiryDate': expiryUtc,
      'expiry_date': expiryUtc,
      'status': status.toLowerCase().trim(),
      if (trimmedImage != null && trimmedImage.isNotEmpty) ...{
        'groupImage': trimmedImage,
        'group_image': trimmedImage,
      },
    };
  }
}
