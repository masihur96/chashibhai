/// Request model for POST /api/v1/wallet/deposit.
class DepositRequestModel {
  final double amount;
  final String paymentMethod;
  final String? referenceId;
  final String? note;

  const DepositRequestModel({
    required this.amount,
    required this.paymentMethod,
    this.referenceId,
    this.note,
  });

  Map<String, dynamic> toJson() {
    return {
      'amount': amount,
      'paymentMethod': paymentMethod,
      if (referenceId != null && referenceId!.trim().isNotEmpty)
        'referenceId': referenceId!.trim(),
      if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
    };
  }
}
