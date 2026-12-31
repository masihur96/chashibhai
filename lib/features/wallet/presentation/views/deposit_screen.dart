import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/presentation/widgets/custom_buttons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../data/models/deposit_request_model.dart';
import '../state/order_provider.dart';

class _PaymentMethodOption {
  final String value;
  final String displayName;
  final String shortName;
  final String categoryTag;
  final String etaLabel;
  final Color accentColor;
  final Color softTint;
  final String refLabel;
  final String refHint;
  final String refHelper;
  final String noteHint;
  final String accountTitle;
  final String accountNumber;
  final String? accountHolder;
  final List<String> steps;

  const _PaymentMethodOption({
    required this.value,
    required this.displayName,
    required this.shortName,
    required this.categoryTag,
    required this.etaLabel,
    required this.accentColor,
    required this.softTint,
    required this.refLabel,
    required this.refHint,
    required this.refHelper,
    required this.noteHint,
    required this.accountTitle,
    required this.accountNumber,
    this.accountHolder,
    required this.steps,
  });
}

class DepositScreen extends StatefulWidget {
  final double? initialAmount;

  const DepositScreen({super.key, this.initialAmount});

  @override
  State<DepositScreen> createState() => _DepositScreenState();
}

class _DepositScreenState extends State<DepositScreen> {
  static const List<int> _presetAmounts = [500, 1000, 2000, 5000, 10000];

  static const List<_PaymentMethodOption> _methods = [
    _PaymentMethodOption(
      value: 'bkash',
      displayName: 'bKash',
      shortName: 'bKash',
      categoryTag: 'MFS • Instant',
      etaLabel: 'Instant credit',
      accentColor: Color(0xFFE2136E),
      softTint: Color(0xFFFDF2F7),
      refLabel: 'bKash TrxID',
      refHint: 'e.g., TRX987654321',
      refHelper: 'Copy the TrxID from your bKash SMS or in-app receipt.',
      noteHint: 'e.g., Deposit via bKash',
      accountTitle: 'bKash Number',
      accountNumber: '01740719204',
      steps: [
        'Open your bKash app and choose Send Money or Payment to 01740719204.',
        'Transfer the exact deposit amount and note the TrxID.',
        'Enter the TrxID below to verify and credit your wallet.',
      ],
    ),
    _PaymentMethodOption(
      value: 'nagad',
      displayName: 'Nagad',
      shortName: 'Nagad',
      categoryTag: 'MFS • Instant',
      etaLabel: 'Instant credit',
      accentColor: Color(0xFFE84A1A),
      softTint: Color(0xFFFFF5F0),
      refLabel: 'Nagad TxnID',
      refHint: 'e.g., 72AB34CD56',
      refHelper: 'Copy the TxnID from your Nagad confirmation screen or SMS.',
      noteHint: 'e.g., Deposit via Nagad',
      accountTitle: 'Nagad Number',
      accountNumber: '01740719204',
      steps: [
        'Open your Nagad app and select Send Money or Merchant Pay to 01740719204.',
        'Complete the transfer and save the confirmation TxnID.',
        'Enter the TxnID below to submit your deposit request.',
      ],
    ),
    _PaymentMethodOption(
      value: 'bank',
      displayName: 'Bank Transfer',
      shortName: 'Bank',
      categoryTag: 'NPSB / BEFTN',
      etaLabel: '1–3 hrs verify',
      accentColor: Color(0xFF1565C0),
      softTint: Color(0xFFF0F6FF),
      refLabel: 'Bank Reference / Slip ID',
      refHint: 'e.g., NPSB20261227001',
      refHelper: 'Use the transfer reference, NPSB tracking, or deposit slip ID.',
      noteHint: 'e.g., Deposit via Bank Transfer',
      accountTitle: 'City Bank',
      accountNumber: '2304650333001',
      accountHolder: 'MD. MASIHUR RAHMAN',
      steps: [
        'Transfer to City Bank A/C 2304650333001 (MD. MASIHUR RAHMAN) via NPSB, BEFTN, RTGS, or branch deposit.',
        'Keep the bank receipt or online tracking reference ID.',
        'Enter the reference ID below for quick verification.',
      ],
    ),
  ];

  late final TextEditingController _amountController;
  final _referenceController = TextEditingController();
  final _noteController = TextEditingController();
  String _selectedMethod = 'bkash';
  String? _localError;

  final NumberFormat _currencyFormat = NumberFormat.currency(
    symbol: '৳',
    decimalDigits: 2,
  );
  final NumberFormat _compactFormat = NumberFormat('#,##0.##');

  _PaymentMethodOption get _currentMethod => _methods.firstWhere(
    (m) => m.value == _selectedMethod,
    orElse: () => _methods.first,
  );

  double? get _parsedAmount {
    final raw = _amountController.text.replaceAll(',', '').trim();
    if (raw.isEmpty) return null;
    final val = double.tryParse(raw);
    if (val == null || val <= 0) return null;
    return val;
  }

  String _formatEditableAmount(double value) {
    return value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(2);
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialAmount;
    _amountController = TextEditingController(
      text: initial != null && initial > 0 ? _formatEditableAmount(initial) : '',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _referenceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<String?> _resolveToken() async {
    String? token;
    try {
      token = context.read<AuthProvider>().token;
    } catch (_) {}
    if (token == null || token.isEmpty) {
      try {
        token = await StorageService().getAccessToken();
      } catch (_) {}
    }
    return token;
  }

  Future<void> _submitDeposit() async {
    FocusScope.of(context).unfocus();
    final amount = double.tryParse(
      _amountController.text.replaceAll(',', '').trim(),
    );
    if (amount == null || amount <= 0) {
      setState(() => _localError = 'Please enter a valid deposit amount.');
      return;
    }

    setState(() => _localError = null);

    try {
      final authProvider = context.read<AuthProvider>();
      final orderProvider = context.read<OrderProvider>();
      final token = await _resolveToken();

      final request = DepositRequestModel(
        amount: amount,
        paymentMethod: _selectedMethod,
        referenceId: _referenceController.text.trim(),
        note: _noteController.text.trim().isNotEmpty
            ? _noteController.text.trim()
            : 'Deposit via ${_currentMethod.displayName}',
      );

      await orderProvider.depositFunds(
        request: request,
        token: token,
        authProvider: authProvider,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Text(
            '৳${_compactFormat.format(amount)} deposited via ${_currentMethod.displayName}!',
          ),
          backgroundColor: AppColors.primary,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _localError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _selectPreset(double amount) {
    HapticFeedback.selectionClick();
    setState(() {
      _amountController.text = _formatEditableAmount(amount);
      _amountController.selection = TextSelection.fromPosition(
        TextPosition(offset: _amountController.text.length),
      );
      _localError = null;
    });
  }

  void _selectMethod(String value) {
    if (_selectedMethod == value) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedMethod = value;
      _localError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final orderProvider = context.watch<OrderProvider>();
    final authProvider = context.watch<AuthProvider>();
    final isSubmitting = orderProvider.isSubmitting;
    final availableBalance =
        orderProvider.walletBalance?.availableBalance ??
        authProvider.walletBalance;
    final enteredAmount = _parsedAmount;
    final projectedBalance = enteredAmount != null
        ? availableBalance + enteredAmount
        : availableBalance;
    final suggestedAmount =
        (widget.initialAmount != null && widget.initialAmount! > 0)
        ? widget.initialAmount!
        : null;
    final method = _currentMethod;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6F8),
        appBar: AppBar(
          title: Text(
            'Deposit Funds',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.bold,
              fontSize: 19,
            ),
          ),
          centerTitle: true,
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          elevation: 0,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 13,
                      color: Colors.white,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Secure',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildWalletHeroCard(
                availableBalance: availableBalance,
                enteredAmount: enteredAmount,
                projectedBalance: projectedBalance,
                suggestedAmount: suggestedAmount,
              ),
              if (_localError != null) ...[
                const SizedBox(height: 14),
                _buildErrorBanner(_localError!),
              ],
              const SizedBox(height: 16),
              _buildAmountCard(
                isSubmitting: isSubmitting,
                enteredAmount: enteredAmount,
                suggestedAmount: suggestedAmount,
              ),
              const SizedBox(height: 16),
              _buildPaymentMethodSection(
                isSubmitting: isSubmitting,
                selected: method,
              ),
              const SizedBox(height: 16),
              _buildTransactionDetailsCard(
                isSubmitting: isSubmitting,
                method: method,
              ),
              const SizedBox(height: 16),
              _buildSummaryCard(
                method: method,
                availableBalance: availableBalance,
                enteredAmount: enteredAmount,
                projectedBalance: projectedBalance,
                suggestedAmount: suggestedAmount,
              ),
            ],
          ),
        ),
        bottomNavigationBar: _buildStickyBottomBar(
          method: method,
          enteredAmount: enteredAmount,
          isSubmitting: isSubmitting,
        ),
      ),
    );
  }

  Widget _buildWalletHeroCard({
    required double availableBalance,
    required double? enteredAmount,
    required double projectedBalance,
    required double? suggestedAmount,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primary, Color(0xFF388E3C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Current Available Balance',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      _currencyFormat.format(availableBalance),
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'BDT',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(12),
            ),
            child: enteredAmount != null
                ? Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Deposit Amount',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              '+${_currencyFormat.format(enteredAmount)}',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFFB9F6CA),
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'New Balance',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              _currencyFormat.format(projectedBalance),
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      const Icon(
                        Icons.bolt_rounded,
                        size: 16,
                        color: Color(0xFFB9F6CA),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Zero deposit fee • Credited directly to your wallet',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          if (suggestedAmount != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.amber.shade400.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.amber.shade200.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 15,
                    color: Color(0xFFFFF59D),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Pre-filled ${_currencyFormat.format(suggestedAmount)} to cover your shortfall.',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String error) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline_rounded,
            color: Colors.red.shade700,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              error,
              style: TextStyle(
                color: Colors.red.shade900,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _localError = null),
            icon: Icon(Icons.close, size: 17, color: Colors.red.shade700),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({required Widget child, EdgeInsets? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6EAF0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildAmountCard({
    required bool isSubmitting,
    required double? enteredAmount,
    required double? suggestedAmount,
  }) {
    final bool hasSuggestedChip =
        suggestedAmount != null &&
        !_presetAmounts.any((p) => (p - suggestedAmount).abs() < 0.01);

    return _buildSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Deposit Amount',
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  '0% Fee',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountController,
            enabled: !isSubmitting,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
            ],
            onChanged: (_) => setState(() => _localError = null),
            style: GoogleFonts.outfit(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
              letterSpacing: 0.2,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 16,
              ),
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 14, right: 10),
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '৳',
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 0,
                minHeight: 0,
              ),
              suffixIcon:
                  (!isSubmitting && _amountController.text.trim().isNotEmpty)
                  ? IconButton(
                      icon: Icon(
                        Icons.cancel_rounded,
                        color: Colors.grey.shade400,
                        size: 20,
                      ),
                      onPressed: () {
                        setState(() {
                          _amountController.clear();
                          _localError = null;
                        });
                      },
                    )
                  : null,
              hintText: '1,000',
              hintStyle: GoogleFonts.outfit(
                fontSize: 28,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade400,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFDCE3EB)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFDCE3EB)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.8,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Quick Select',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (hasSuggestedChip)
                _buildPresetChip(
                  label: 'Needed ৳${_compactFormat.format(suggestedAmount)}',
                  selected:
                      enteredAmount != null &&
                      (enteredAmount - suggestedAmount).abs() < 0.01,
                  enabled: !isSubmitting,
                  isHighlightedSuggestion: true,
                  onTap: () => _selectPreset(suggestedAmount),
                ),
              ..._presetAmounts.map((preset) {
                final isSelected =
                    enteredAmount != null &&
                    (enteredAmount - preset).abs() < 0.01;
                return _buildPresetChip(
                  label: '৳${_compactFormat.format(preset)}',
                  selected: isSelected,
                  enabled: !isSubmitting,
                  onTap: () => _selectPreset(preset.toDouble()),
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPresetChip({
    required String label,
    required bool selected,
    required bool enabled,
    required VoidCallback onTap,
    bool isHighlightedSuggestion = false,
  }) {
    final Color bgColor;
    final Color borderColor;
    final Color textColor;

    if (selected) {
      bgColor = AppColors.primary;
      borderColor = AppColors.primary;
      textColor = Colors.white;
    } else if (isHighlightedSuggestion) {
      bgColor = const Color(0xFFFFF8E1);
      borderColor = const Color(0xFFFFB300);
      textColor = const Color(0xFF9C6500);
    } else {
      bgColor = const Color(0xFFF3F6F9);
      borderColor = const Color(0xFFE2E8F0);
      textColor = const Color(0xFF334155);
    }

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(24),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: borderColor, width: selected ? 1.2 : 1),
          ),
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: selected || isHighlightedSuggestion
                  ? FontWeight.w700
                  : FontWeight.w600,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentMethodSection({
    required bool isSubmitting,
    required _PaymentMethodOption selected,
  }) {
    return _buildSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Select Payment Method',
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: selected.softTint,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected.accentColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: selected.accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      selected.displayName,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: selected.accentColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: List.generate(_methods.length, (index) {
              final option = _methods[index];
              final isSelected = option.value == _selectedMethod;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: index < _methods.length - 1 ? 10 : 0,
                  ),
                  child: _PaymentMethodLogoCard(
                    option: option,
                    isSelected: isSelected,
                    enabled: !isSubmitting,
                    onTap: () => _selectMethod(option.value),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _buildMethodInstructionsBox(selected),
          ),
        ],
      ),
    );
  }

  Widget _buildMethodInstructionsBox(_PaymentMethodOption option) {
    return Container(
      key: ValueKey<String>(option.value),
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: option.softTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: option.accentColor.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _PaymentMethodLogo(
                method: option.value,
                size: 24,
                borderRadius: 6,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'How to pay via ${option.displayName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: option.accentColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  option.etaLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: option.accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: option.accentColor.withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        option.accountTitle,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: option.accentColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      SelectableText(
                        option.accountNumber,
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.4,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (option.accountHolder != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          option.accountHolder!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: option.accountNumber));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Copied ${option.accountNumber}'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: option.accentColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.copy_rounded,
                          size: 14,
                          color: option.accentColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Copy',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: option.accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ...List.generate(option.steps.length, (i) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: i < option.steps.length - 1 ? 6 : 0,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    margin: const EdgeInsets.only(top: 1),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: option.accentColor.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: option.accentColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      option.steps[i],
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTransactionDetailsCard({
    required bool isSubmitting,
    required _PaymentMethodOption method,
  }) {
    return _buildSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Verification Details',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  method.refLabel,
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF334155),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: method.softTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Recommended',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: method.accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _referenceController,
            enabled: !isSubmitting,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              prefixIcon: Icon(
                Icons.receipt_long_rounded,
                size: 20,
                color: method.accentColor,
              ),
              suffixIcon:
                  (!isSubmitting && _referenceController.text.trim().isNotEmpty)
                  ? IconButton(
                      icon: Icon(
                        Icons.cancel_rounded,
                        color: Colors.grey.shade400,
                        size: 18,
                      ),
                      onPressed: () {
                        setState(() => _referenceController.clear());
                      },
                    )
                  : null,
              hintText: method.refHint,
              hintStyle: TextStyle(
                color: Colors.grey.shade400,
                fontWeight: FontWeight.w400,
                letterSpacing: 0,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFDCE3EB)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFDCE3EB)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: method.accentColor, width: 1.6),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            method.refHelper,
            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: Color(0xFFEDF1F5)),
          ),
          Row(
            children: [
              Text(
                'Note',
                style: GoogleFonts.outfit(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF334155),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '(Optional)',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _noteController,
            enabled: !isSubmitting,
            minLines: 1,
            maxLines: 2,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              prefixIcon: Icon(
                Icons.sticky_note_2_outlined,
                size: 20,
                color: Colors.grey.shade500,
              ),
              hintText: method.noteHint,
              hintStyle: TextStyle(color: Colors.grey.shade400),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFDCE3EB)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFDCE3EB)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.6,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard({
    required _PaymentMethodOption method,
    required double availableBalance,
    required double? enteredAmount,
    required double projectedBalance,
    required double? suggestedAmount,
  }) {
    final bool coversShortfall =
        suggestedAmount != null &&
        enteredAmount != null &&
        enteredAmount + 0.01 >= suggestedAmount;
    final double remainingShortfall = suggestedAmount != null
        ? (suggestedAmount - (enteredAmount ?? 0)).clamp(0.0, double.infinity)
        : 0.0;

    return _buildSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Deposit Summary',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          _summaryRow(
            label: 'Payment Method',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PaymentMethodLogo(
                  method: method.value,
                  size: 18,
                  borderRadius: 5,
                ),
                const SizedBox(width: 6),
                Text(
                  method.displayName,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          _summaryRow(
            label: 'Deposit Amount',
            trailing: Text(
              enteredAmount != null
                  ? _currencyFormat.format(enteredAmount)
                  : '—',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 9),
          _summaryRow(
            label: 'Processing Fee',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'FREE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  '৳0.00',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryDark,
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: Color(0xFFE6EAF0)),
          ),
          _summaryRow(
            label: 'Total to Credit',
            labelStyle: GoogleFonts.outfit(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
            trailing: Text(
              enteredAmount != null
                  ? _currencyFormat.format(enteredAmount)
                  : '৳0.00',
              style: GoogleFonts.outfit(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryDark,
              ),
            ),
          ),
          const SizedBox(height: 6),
          _summaryRow(
            label: 'Est. Wallet Balance',
            trailing: Text(
              _currencyFormat.format(
                enteredAmount != null ? projectedBalance : availableBalance,
              ),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF475569),
              ),
            ),
          ),
          if (suggestedAmount != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: coversShortfall
                    ? const Color(0xFFE8F5E9)
                    : Colors.orange.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: coversShortfall
                      ? const Color(0xFFA5D6A7)
                      : Colors.orange.shade200,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    coversShortfall
                        ? Icons.check_circle_rounded
                        : Icons.schedule_rounded,
                    size: 16,
                    color: coversShortfall
                        ? AppColors.primaryDark
                        : Colors.orange.shade800,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      coversShortfall
                          ? 'Covers your required shortfall of ${_currencyFormat.format(suggestedAmount)}.'
                          : '${_currencyFormat.format(remainingShortfall)} more needed to meet the suggested ${_currencyFormat.format(suggestedAmount)}.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: coversShortfall
                            ? AppColors.primaryDark
                            : Colors.orange.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryRow({
    required String label,
    required Widget trailing,
    TextStyle? labelStyle,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style:
              labelStyle ??
              const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
        ),
        trailing,
      ],
    );
  }

  Widget _buildStickyBottomBar({
    required _PaymentMethodOption method,
    required double? enteredAmount,
    required bool isSubmitting,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: Color(0xFFE6EAF0))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Deposit',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        enteredAmount != null
                            ? _currencyFormat.format(enteredAmount)
                            : 'Enter an amount',
                        style: GoogleFonts.outfit(
                          fontSize: enteredAmount != null ? 18 : 14,
                          fontWeight: FontWeight.bold,
                          color: enteredAmount != null
                              ? AppColors.textPrimary
                              : Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: method.softTint,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: method.accentColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _PaymentMethodLogo(
                          method: method.value,
                          size: 18,
                          borderRadius: 5,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          method.shortName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: method.accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                text: isSubmitting ? 'Depositing...' : 'Deposit Funds',
                icon: Icons.lock_outline_rounded,
                isLoading: isSubmitting,
                onPressed: () {
                  if (!isSubmitting) _submitDeposit();
                },
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 13,
                    color: Colors.grey.shade500,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Protected by ChashiBhai encrypted wallet ledger',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentMethodLogoCard extends StatelessWidget {
  final _PaymentMethodOption option;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onTap;

  const _PaymentMethodLogoCard({
    required this.option,
    required this.isSelected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
          decoration: BoxDecoration(
            color: isSelected ? option.softTint : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? option.accentColor : const Color(0xFFE2E8F0),
              width: isSelected ? 1.9 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: option.accentColor.withValues(alpha: 0.16),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: -4,
                right: -1,
                child: AnimatedScale(
                  scale: isSelected ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  child: Container(
                    width: 19,
                    height: 19,
                    decoration: BoxDecoration(
                      color: option.accentColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 12,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: isSelected ? 1.0 : 0.88,
                      child: _PaymentMethodLogo(
                        method: option.value,
                        size: 46,
                        borderRadius: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        option.shortName,
                        maxLines: 1,
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.w600,
                          color: isSelected
                              ? option.accentColor
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        option.categoryTag,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 9.8,
                          fontWeight: FontWeight.w600,
                          color: isSelected
                              ? option.accentColor.withValues(alpha: 0.85)
                              : Colors.grey.shade500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vector-rendered brand emblems for bKash, Nagad, and Bank Transfer so logos
/// stay razor-sharp on every screen density without external asset dependencies.
class _PaymentMethodLogo extends StatelessWidget {
  final String method;
  final double size;
  final double borderRadius;

  const _PaymentMethodLogo({
    required this.method,
    this.size = 44,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final Gradient gradient;
    final CustomPainter painter;

    switch (method) {
      case 'bkash':
        gradient = const LinearGradient(
          colors: [Color(0xFFEC1A7B), Color(0xFFC20E60)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
        painter = const _BkashLogoPainter();
        break;
      case 'nagad':
        gradient = const LinearGradient(
          colors: [Color(0xFFF7941D), Color(0xFFEB1C24)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
        painter = const _NagadLogoPainter();
        break;
      default:
        gradient = const LinearGradient(
          colors: [Color(0xFF1E88E5), Color(0xFF0D47A1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
        painter = const _BankLogoPainter();
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: size * 0.16,
            offset: Offset(0, size * 0.06),
          ),
        ],
      ),
      child: CustomPaint(painter: painter),
    );
  }
}

class _BkashLogoPainter extends CustomPainter {
  const _BkashLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final solidWhite = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final softWhite = Paint()
      ..color = Colors.white.withValues(alpha: 0.72)
      ..style = PaintingStyle.fill;
    final midWhite = Paint()
      ..color = Colors.white.withValues(alpha: 0.88)
      ..style = PaintingStyle.fill;

    // Upper folded wing
    final upperWing = Path()
      ..moveTo(w * 0.24, h * 0.24)
      ..lineTo(w * 0.56, h * 0.31)
      ..lineTo(w * 0.48, h * 0.52)
      ..close();
    canvas.drawPath(upperWing, solidWhite);

    // Front body / lower wing
    final bodyWing = Path()
      ..moveTo(w * 0.48, h * 0.52)
      ..lineTo(w * 0.77, h * 0.39)
      ..lineTo(w * 0.59, h * 0.67)
      ..close();
    canvas.drawPath(bodyWing, midWhite);

    // Secondary wing crest
    final backCrest = Path()
      ..moveTo(w * 0.56, h * 0.31)
      ..lineTo(w * 0.71, h * 0.25)
      ..lineTo(w * 0.77, h * 0.39)
      ..close();
    canvas.drawPath(backCrest, softWhite);

    // Tail fold
    final tail = Path()
      ..moveTo(w * 0.48, h * 0.52)
      ..lineTo(w * 0.59, h * 0.67)
      ..lineTo(w * 0.35, h * 0.77)
      ..close();
    canvas.drawPath(tail, solidWhite);

    // Small beak accent
    final beak = Path()
      ..moveTo(w * 0.77, h * 0.39)
      ..lineTo(w * 0.86, h * 0.38)
      ..lineTo(w * 0.74, h * 0.46)
      ..close();
    canvas.drawPath(beak, softWhite);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _NagadLogoPainter extends CustomPainter {
  const _NagadLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.52);

    // Outer open ring
    final ringPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.085
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: w * 0.27),
      -0.35,
      4.95,
      false,
      ringPaint,
    );

    // Dynamic inner flame/swoosh stroke
    final swooshPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.94)
      ..style = PaintingStyle.fill;

    final swoosh = Path()
      ..moveTo(w * 0.58, h * 0.20)
      ..quadraticBezierTo(w * 0.42, h * 0.38, w * 0.52, h * 0.55)
      ..quadraticBezierTo(w * 0.58, h * 0.64, w * 0.45, h * 0.72)
      ..quadraticBezierTo(w * 0.36, h * 0.58, w * 0.40, h * 0.43)
      ..quadraticBezierTo(w * 0.44, h * 0.29, w * 0.58, h * 0.20)
      ..close();
    canvas.drawPath(swoosh, swooshPaint);

    // Accent spark dot
    canvas.drawCircle(
      Offset(w * 0.66, h * 0.33),
      w * 0.055,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BankLogoPainter extends CustomPainter {
  const _BankLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final softPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.86)
      ..style = PaintingStyle.fill;

    // Pediment roof triangle
    final roof = Path()
      ..moveTo(w * 0.50, h * 0.19)
      ..lineTo(w * 0.80, h * 0.38)
      ..lineTo(w * 0.20, h * 0.38)
      ..close();
    canvas.drawPath(roof, paint);

    // Roof architrave beam
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(w * 0.21, h * 0.40, w * 0.79, h * 0.46),
        Radius.circular(w * 0.02),
      ),
      softPaint,
    );

    // Three classical pillars
    final pillarPositions = [0.27, 0.46, 0.65];
    for (final x in pillarPositions) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * x, h * 0.48, w * 0.085, h * 0.22),
          Radius.circular(w * 0.015),
        ),
        paint,
      );
    }

    // Steps / base plinth
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(w * 0.21, h * 0.72, w * 0.79, h * 0.78),
        Radius.circular(w * 0.02),
      ),
      softPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(w * 0.16, h * 0.79, w * 0.84, h * 0.84),
        Radius.circular(w * 0.02),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
