class CreateBidRequestModel {
  final String productId;
  final double amount;
  final double? reservedAmount;

  const CreateBidRequestModel({
    required this.productId,
    required this.amount,
    this.reservedAmount,
  });

  Map<String, dynamic> toJson() {
    return {
      'productId': productId,
      'product_id': productId,
      'amount': amount,
      if (reservedAmount != null) ...{
        'reservedAmount': reservedAmount,
        'reserved_amount': reservedAmount,
      },
    };
  }

  factory CreateBidRequestModel.fromJson(Map<String, dynamic> json) {
    double parseDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? 0.0;
    }

    final rawReserved = json['reservedAmount'] ?? json['reserved_amount'];

    return CreateBidRequestModel(
      productId: (json['productId'] ?? json['product_id'] ?? '').toString(),
      amount: parseDouble(json['amount']),
      reservedAmount: rawReserved != null ? parseDouble(rawReserved) : null,
    );
  }
}
