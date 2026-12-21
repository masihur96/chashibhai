import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../models/models.dart';
import '../../theme/app_colors.dart';

/// Displays a consistent status pill for [EscrowPaymentStatus].
class EscrowStatusBadge extends StatelessWidget {
  final EscrowPaymentStatus status;
  final bool compact;

  const EscrowStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  static Color colorFor(EscrowPaymentStatus status) {
    switch (status) {
      case EscrowPaymentStatus.notReserved:
        return Colors.grey.shade700;
      case EscrowPaymentStatus.reserved:
        return Colors.amber.shade900;
      case EscrowPaymentStatus.locked:
        return Colors.orange.shade800;
      case EscrowPaymentStatus.released:
        return const Color(0xFF2E7D32);
      case EscrowPaymentStatus.refunded:
        return Colors.blue.shade700;
      case EscrowPaymentStatus.disputed:
        return Colors.red.shade700;
    }
  }

  static Color bgColorFor(EscrowPaymentStatus status) {
    switch (status) {
      case EscrowPaymentStatus.notReserved:
        return Colors.grey.shade100;
      case EscrowPaymentStatus.reserved:
        return Colors.amber.shade50;
      case EscrowPaymentStatus.locked:
        return Colors.orange.shade50;
      case EscrowPaymentStatus.released:
        return Colors.green.shade50;
      case EscrowPaymentStatus.refunded:
        return Colors.blue.shade50;
      case EscrowPaymentStatus.disputed:
        return Colors.red.shade50;
    }
  }

  static IconData iconFor(EscrowPaymentStatus status) {
    switch (status) {
      case EscrowPaymentStatus.notReserved:
        return Icons.hourglass_empty_rounded;
      case EscrowPaymentStatus.reserved:
        return Icons.gavel_rounded;
      case EscrowPaymentStatus.locked:
        return Icons.lock_outline_rounded;
      case EscrowPaymentStatus.released:
        return Icons.verified_rounded;
      case EscrowPaymentStatus.refunded:
        return Icons.replay_rounded;
      case EscrowPaymentStatus.disputed:
        return Icons.report_problem_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fg = colorFor(status);
    final bg = bgColorFor(status);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconFor(status), size: compact ? 12 : 14, color: fg),
          const SizedBox(width: 5),
          Text(
            status.apiValue,
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.bold,
              color: fg,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable Escrow Payment Details card for Order Details Screen.
/// Enforces role-based visibility so Buyers and Farmers only see
/// financial fields permitted for their role.
class EscrowPaymentDetailsCard extends StatelessWidget {
  final Order order;
  final EscrowRecord? escrow;
  final UserRole viewerRole;
  final NumberFormat currencyFormat;
  final VoidCallback? onOpenEscrowDetail;

  const EscrowPaymentDetailsCard({
    super.key,
    required this.order,
    this.escrow,
    required this.viewerRole,
    required this.currencyFormat,
    this.onOpenEscrowDetail,
  });

  @override
  Widget build(BuildContext context) {
    final status = escrow != null
        ? EscrowPaymentStatus.fromString(escrow!.status)
        : order.effectiveEscrowStatus;
    final fg = EscrowStatusBadge.colorFor(status);
    final bg = EscrowStatusBadge.bgColorFor(status);

    final orderAmount = order.effectiveTotal;
    final escrowAmount =
        escrow?.amount ?? order.escrowAmount ?? (status == EscrowPaymentStatus.notReserved ? 0.0 : orderAmount);
    final txRef = order.transactionReference ??
        (escrow?.transactions.isNotEmpty == true
            ? escrow!.transactions.first.referenceId ?? escrow!.transactions.first.id
            : escrow?.id ?? order.escrowId);
    final txDate = order.transactionDate ??
        (escrow?.transactions.isNotEmpty == true
            ? escrow!.transactions.first.createdAt
            : escrow?.updatedAt ?? escrow?.createdAt ?? order.updatedAt ?? order.createdAt);

    final showFarmerReceivable =
        viewerRole == UserRole.farmer || viewerRole == UserRole.admin;
    final showEscrowLockedAmount =
        viewerRole == UserRole.buyer || viewerRole == UserRole.admin || status != EscrowPaymentStatus.notReserved;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E9E6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Escrow Status',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: AppColors.textPrimary,
                ),
              ),
              EscrowStatusBadge(status: status),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: fg.withValues(alpha: 0.25)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(EscrowStatusBadge.iconFor(status), size: 18, color: fg),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    status.description,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: fg,
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _row('Order Amount', currencyFormat.format(orderAmount)),
          const SizedBox(height: 8),
          _row('Commission', currencyFormat.format(order.commission)),
          if (showFarmerReceivable) ...[
            const SizedBox(height: 8),
            _row(
              'Farmer Receivable Amount',
              currencyFormat.format(order.effectiveFarmerReceivable),
              highlightColor: AppColors.primary,
            ),
          ],
          if (showEscrowLockedAmount) ...[
            const SizedBox(height: 8),
            _row('Escrow Amount', currencyFormat.format(escrowAmount)),
          ],
          if (txRef != null && txRef.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            _row('Transaction Reference', txRef.trim()),
          ],
          if (txDate != null) ...[
            const SizedBox(height: 8),
            _row(
              'Transaction Date',
              DateFormat('dd MMM yyyy, hh:mm a').format(txDate),
            ),
          ],
          if (onOpenEscrowDetail != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onOpenEscrowDetail,
                icon: const Icon(Icons.shield_outlined, size: 17),
                label: const Text('View Escrow Ledger'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Color? highlightColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: highlightColor ?? AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Shows a detailed bottom sheet for a [Transaction].
void showTransactionDetailsSheet(
  BuildContext context, {
  required Transaction transaction,
  required NumberFormat currencyFormat,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      final isCredit = transaction.isCredit;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Transaction Details',
                    style: GoogleFonts.outfit(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(sheetContext),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isCredit ? Colors.green.shade50 : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isCredit
                        ? Colors.green.shade200
                        : Colors.grey.shade200,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      transaction.displayTypeLabel,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${isCredit ? '+' : '-'} ${currencyFormat.format(transaction.amount)}',
                      style: GoogleFonts.outfit(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: isCredit
                            ? Colors.green.shade800
                            : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _detailRow('Transaction ID', transaction.id),
              _detailRow('Type', transaction.displayTypeLabel),
              _detailRow(
                'Date & Time',
                DateFormat('dd MMM yyyy, hh:mm a').format(transaction.createdAt),
              ),
              if (transaction.status != null &&
                  transaction.status!.trim().isNotEmpty)
                _detailRow('Status', transaction.status!.toUpperCase()),
              if (transaction.referenceId != null &&
                  transaction.referenceId!.trim().isNotEmpty)
                _detailRow('Reference ID', transaction.referenceId!),
              if (transaction.paymentMethod != null &&
                  transaction.paymentMethod!.trim().isNotEmpty)
                _detailRow(
                  'Payment Method',
                  transaction.paymentMethod!.toUpperCase(),
                ),
              if (transaction.balanceAfter != null)
                _detailRow(
                  'Balance After',
                  currencyFormat.format(transaction.balanceAfter),
                ),
              if (transaction.note != null &&
                  transaction.note!.trim().isNotEmpty)
                _detailRow('Note', transaction.note!),
            ],
          ),
        ),
      );
    },
  );
}

Widget _detailRow(String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
        ),
        const SizedBox(width: 16),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}
