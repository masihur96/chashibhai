/// Request model for POST /api/v1/negotiations matching backend cURL specification.
class CreateNegotiationRequestModel {
  final String? productId;
  final String? demandId;
  final String? farmerId;
  final String? buyerId;
  final double amount;
  final double? quantity;
  final String? note;

  const CreateNegotiationRequestModel({
    this.productId,
    this.demandId,
    this.farmerId,
    this.buyerId,
    required this.amount,
    this.quantity,
    this.note,
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'amount': amount % 1 == 0 ? amount.toInt() : amount,
      'initialAmount': amount % 1 == 0 ? amount.toInt() : amount,
      'initial_amount': amount % 1 == 0 ? amount.toInt() : amount,
    };

    if (productId != null && productId!.isNotEmpty) {
      map['productId'] = productId;
      map['product_id'] = productId;
    }
    if (demandId != null && demandId!.isNotEmpty) {
      map['demandId'] = demandId;
      map['demand_id'] = demandId;
    }
    if (farmerId != null && farmerId!.isNotEmpty) {
      map['farmerId'] = farmerId;
      map['farmer_id'] = farmerId;
    }
    if (buyerId != null && buyerId!.isNotEmpty) {
      map['buyerId'] = buyerId;
      map['buyer_id'] = buyerId;
    }
    if (quantity != null && quantity! > 0) {
      map['quantity'] = quantity! % 1 == 0 ? quantity!.toInt() : quantity;
    }
    if (note != null && note!.trim().isNotEmpty) {
      map['note'] = note!.trim();
    }

    return map;
  }
}
