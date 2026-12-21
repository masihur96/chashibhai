import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../../core/models/models.dart';

class TransactionCard extends StatelessWidget {
  final Transaction transaction;
  final String description;
  final NumberFormat currencyFormat;
  final VoidCallback? onTap;

  const TransactionCard({
    super.key,
    required this.transaction,
    required this.description,
    required this.currencyFormat,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isCredit = transaction.isCredit;
    final bool isReserved =
        transaction.type == TransactionType.bidReservation;
    final bool isEscrow = transaction.type == TransactionType.escrow;
    final bool isCommission = transaction.type == TransactionType.commission;

    final Color iconColor;
    final IconData iconData;
    final Color bgColor;

    if (isCredit) {
      iconColor = Colors.green.shade700;
      iconData = transaction.type == TransactionType.reservationRelease
          ? Icons.lock_open_rounded
          : Icons.arrow_downward_rounded;
      bgColor = Colors.green.shade50;
    } else if (isReserved) {
      iconColor = Colors.amber.shade800;
      iconData = Icons.gavel_rounded;
      bgColor = Colors.amber.shade50;
    } else if (isEscrow) {
      iconColor = Colors.orange.shade700;
      iconData = Icons.lock_outline_rounded;
      bgColor = Colors.orange.shade50;
    } else if (isCommission) {
      iconColor = Colors.purple.shade700;
      iconData = Icons.percent_rounded;
      bgColor = Colors.purple.shade50;
    } else {
      iconColor = Colors.red.shade700;
      iconData = Icons.arrow_upward_rounded;
      bgColor = Colors.red.shade50;
    }

    final titleText = (transaction.note != null && transaction.note!.trim().isNotEmpty)
        ? transaction.note!.trim()
        : description;

    final metaParts = <String>[
      transaction.displayTypeLabel,
      DateFormat('MMM dd, yyyy • hh:mm a').format(transaction.createdAt),
      if (transaction.paymentMethod != null &&
          transaction.paymentMethod!.trim().isNotEmpty)
        transaction.paymentMethod!.toUpperCase(),
      if (transaction.referenceId != null &&
          transaction.referenceId!.trim().isNotEmpty)
        transaction.referenceId!.trim(),
    ];

    final badgeText = isEscrow
        ? 'IN ESCROW'
        : isReserved
            ? 'RESERVED'
            : (transaction.status != null && transaction.status!.trim().isNotEmpty
                ? transaction.status!.trim().toUpperCase()
                : transaction.displayTypeLabel.toUpperCase());

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: bgColor,
            shape: BoxShape.circle,
          ),
          child: Icon(iconData, color: iconColor, size: 20),
        ),
        title: Text(
          titleText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 14.5),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4.0),
          child: Text(
            metaParts.join(' • '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 11.5),
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${isCredit ? '+' : '-'} ${currencyFormat.format(transaction.amount)}',
              style: GoogleFonts.outfit(
                color: isCredit ? Colors.green.shade700 : Colors.black87,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            if (badgeText.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isEscrow
                      ? Colors.orange.shade100
                      : isReserved
                          ? Colors.amber.shade100
                          : bgColor,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 9,
                    color: isEscrow
                        ? Colors.orange.shade800
                        : isReserved
                            ? Colors.amber.shade900
                            : iconColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
