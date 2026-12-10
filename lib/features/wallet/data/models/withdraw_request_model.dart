/// Request model for POST /api/v1/wallet/withdraw.
class WithdrawRequestModel {
  final double amount;
  final String paymentMethod;
  final String accountNumber;
  final String? note;

  const WithdrawRequestModel({
    required this.amount,
    required this.paymentMethod,
    required this.accountNumber,
    this.note,
  });

  Map<String, dynamic> toJson() {
    return {
      'amount': amount,
      'paymentMethod': paymentMethod,
      'accountNumber': accountNumber.trim(),
      if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
    };
  }
}
