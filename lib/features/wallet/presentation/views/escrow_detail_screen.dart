import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/presentation/widgets/transaction_card.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../state/order_provider.dart';

class EscrowDetailScreen extends StatefulWidget {
  final String escrowId;
  final EscrowRecord? initialEscrow;

  const EscrowDetailScreen({
    super.key,
    required this.escrowId,
    this.initialEscrow,
  });

  @override
  State<EscrowDetailScreen> createState() => _EscrowDetailScreenState();
}

class _EscrowDetailScreenState extends State<EscrowDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDetails());
  }

  Future<void> _loadDetails() async {
    if (!mounted) return;
    String? token;
    try {
      token = context.read<AuthProvider>().token;
    } catch (_) {}
    if (token == null || token.isEmpty) {
      try {
        token = await StorageService().getAccessToken();
      } catch (_) {}
    }
    if (!mounted) return;
    await context.read<OrderProvider>().fetchEscrowById(
          escrowId: widget.escrowId,
          token: token,
        );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final selected = provider.selectedEscrow;
    final escrow = (selected != null && selected.id == widget.escrowId)
        ? selected
        : widget.initialEscrow;
    final isLoading = provider.isEscrowDetailLoading;
    final error = provider.escrowError;
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 2);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          'Escrow Lock Details',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF2E7D32),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.refresh),
            onPressed: isLoading ? null : _loadDetails,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDetails,
        color: const Color(0xFF2E7D32),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildEndpointPill(),
            const SizedBox(height: 14),
            if (isLoading && escrow == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
                ),
              )
            else if (error != null && escrow == null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(error, style: TextStyle(color: Colors.red.shade800)),
              )
            else if (escrow != null) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.lock_outline, color: Colors.orange.shade800),
                            const SizedBox(width: 8),
                            Text(
                              'Escrow #${escrow.id}',
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Colors.orange.shade900,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade200,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            escrow.status.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      currencyFormat.format(escrow.amount),
                      style: GoogleFonts.outfit(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: Colors.orange.shade900,
                      ),
                    ),
                    if (escrow.orderId.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Order ID: ${escrow.orderId}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ],
                    if (escrow.productName != null &&
                        escrow.productName!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Product: ${escrow.productName}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ],
                    if (escrow.buyerName != null &&
                        escrow.buyerName!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Buyer: ${escrow.buyerName}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ],
                    if (escrow.farmerName != null &&
                        escrow.farmerName!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Farmer: ${escrow.farmerName}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ],
                    if (escrow.note != null && escrow.note!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        escrow.note!,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                          color: Colors.orange.shade800,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Escrow Transaction History',
                style: GoogleFonts.outfit(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              if (escrow.transactions.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: EmptyStateWidget(
                    icon: Icons.receipt_long_outlined,
                    title: 'No Escrow Transactions',
                    subtitle: 'No transactions recorded for this escrow lock yet.',
                  ),
                )
              else
                ...escrow.transactions.map((tx) {
                  final shortId = tx.id.length > 6 ? tx.id.substring(0, 6) : tx.id;
                  return TransactionCard(
                    transaction: tx,
                    description: 'Escrow Tx #$shortId',
                    currencyFormat: currencyFormat,
                  );
                }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEndpointPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF2E7D32),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text(
              'GET',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 10,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '/api/v1/wallet/escrow/${widget.escrowId}',
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
