import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../state/order_provider.dart';
import 'escrow_detail_screen.dart';

class EscrowScreen extends StatefulWidget {
  const EscrowScreen({super.key});

  @override
  State<EscrowScreen> createState() => _EscrowScreenState();
}

class _EscrowScreenState extends State<EscrowScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadEscrows());
  }

  Future<void> _loadEscrows() async {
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
    await context.read<OrderProvider>().fetchEscrows(token: token);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final escrows = provider.escrows;
    final isLoading = provider.isEscrowsLoading;
    final error = provider.escrowError;
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 2);
    final totalEscrow = escrows.isNotEmpty
        ? escrows.fold(0.0, (sum, e) => sum + e.amount)
        : provider.totalEscrowAmount;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          'Escrow Vault',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF2E7D32),
        foregroundColor: Colors.white,
        elevation: 0,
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
            onPressed: isLoading ? null : _loadEscrows,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadEscrows,
        color: const Color(0xFF2E7D32),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Column(
                children: [
                  Icon(Icons.lock_outline, color: Colors.orange.shade700, size: 32),
                  const SizedBox(height: 10),
                  Text(
                    'Total Locked Funds',
                    style: TextStyle(
                      color: Colors.orange.shade900,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    currencyFormat.format(totalEscrow),
                    style: GoogleFonts.outfit(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange.shade900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${escrows.length} active escrow lock${escrows.length == 1 ? '' : 's'} • Held until delivery confirmation.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.orange.shade800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (error != null && escrows.isEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  error,
                  style: TextStyle(color: Colors.red.shade800, fontSize: 12.5),
                ),
              ),
            if (isLoading && escrows.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
                ),
              )
            else if (escrows.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: EmptyStateWidget(
                  icon: Icons.shield_outlined,
                  title: 'No Escrow Funds',
                  subtitle: 'You currently do not have any funds locked in escrow.',
                ),
              )
            else
              ...escrows.map((escrow) => _buildEscrowTile(escrow, currencyFormat)),
          ],
        ),
      ),
    );
  }

  Widget _buildEscrowTile(EscrowRecord escrow, NumberFormat currencyFormat) {
    final shortId = escrow.id.length > 8 ? escrow.id.substring(0, 8) : escrow.id;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => EscrowDetailScreen(
                escrowId: escrow.id,
                initialEscrow: escrow,
              ),
            ),
          );
        },
        leading: CircleAvatar(
          backgroundColor: Colors.orange.shade50,
          child: Icon(Icons.lock_outline, color: Colors.orange.shade800, size: 20),
        ),
        title: Text(
          escrow.productName?.isNotEmpty == true
              ? escrow.productName!
              : 'Escrow #$shortId',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Text(
          [
            if (escrow.orderId.isNotEmpty) 'Order #${escrow.orderId}',
            if (escrow.createdAt != null)
              DateFormat('dd MMM yyyy').format(escrow.createdAt!),
          ].join(' • '),
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              currencyFormat.format(escrow.amount),
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: Colors.orange.shade900,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              escrow.status.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.orange.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
