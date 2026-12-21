import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/presentation/widgets/escrow_status_widgets.dart';
import '../../../../core/presentation/widgets/transaction_card.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../order/presentation/views/order_details_screen.dart';
import '../../../wallet/presentation/state/order_provider.dart';
import '../../../wallet/presentation/views/withdraw_screen.dart';

/// Farmer-facing Earnings, Escrow Status & Withdrawal dashboard.
/// Never exposes any Buyer's private wallet balance.
class FarmerEarningsEscrowScreen extends StatefulWidget {
  const FarmerEarningsEscrowScreen({super.key});

  @override
  State<FarmerEarningsEscrowScreen> createState() =>
      _FarmerEarningsEscrowScreenState();
}

class _FarmerEarningsEscrowScreenState
    extends State<FarmerEarningsEscrowScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshAll());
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

  Future<void> _refreshAll() async {
    if (!mounted) return;
    final authProvider = context.read<AuthProvider>();
    final orderProvider = context.read<OrderProvider>();
    final token = await _resolveToken();
    if (!mounted) return;

    await Future.wait([
      orderProvider.fetchWalletBalance(
        token: token,
        authProvider: authProvider,
      ),
      orderProvider.fetchMyOrders(status: 'all', page: 1, limit: 20, token: token),
      orderProvider.fetchTransactions(
        type: 'withdrawal',
        page: 1,
        limit: 15,
        token: token,
      ),
      orderProvider.fetchEscrows(token: token),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final orderProvider = context.watch<OrderProvider>();
    final currentUserId = authProvider.currentUser?.id ?? '';
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 2);

    final wallet = orderProvider.walletBalance;
    final withdrawableBalance =
        wallet?.effectiveWithdrawable ?? authProvider.walletBalance;

    // Filter incoming orders for this farmer (or all if farmerId matches / role is farmer)
    final incomingOrders = orderProvider.orders.where((o) {
      if (currentUserId.isEmpty) return true;
      return o.farmerId == currentUserId || o.buyerId != currentUserId;
    }).toList();

    // Expected earnings from active escrow-locked orders (not yet released/settled)
    final activeEscrowOrders = incomingOrders.where(
      (o) =>
          o.status != OrderStatus.cancelled &&
          o.effectiveEscrowStatus == EscrowPaymentStatus.locked,
    );
    final expectedEarnings = wallet?.pendingEarnings ??
        activeEscrowOrders.fold<double>(
          0.0,
          (sum, o) => sum + o.effectiveFarmerReceivable,
        );
    final totalCommission = incomingOrders
        .where((o) => o.status != OrderStatus.cancelled)
        .fold<double>(0.0, (sum, o) => sum + o.commission);

    final withdrawalHistory = orderProvider.transactions
        .where((t) => t.type == TransactionType.withdrawal)
        .toList();

    final isLoading =
        orderProvider.isBalanceLoading || orderProvider.isOrdersLoading;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          'Farmer Earnings & Escrow',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: isLoading ? null : _refreshAll,
            icon: isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshAll,
        color: AppColors.primary,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildEarningsHeroCard(
              withdrawableBalance: withdrawableBalance,
              expectedEarnings: expectedEarnings,
              totalCommission: totalCommission,
              currencyFormat: currencyFormat,
            ),
            const SizedBox(height: 20),
            Text(
              'Incoming Orders & Escrow Status',
              style: GoogleFonts.outfit(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            if (orderProvider.isOrdersLoading && incomingOrders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            else if (incomingOrders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: EmptyStateWidget(
                  icon: Icons.inventory_2_outlined,
                  title: 'No Incoming Orders',
                  subtitle:
                      'Confirmed orders secured by buyer escrow will appear here.',
                ),
              )
            else
              ...incomingOrders.map(
                (order) => _buildFarmerOrderCard(order, currencyFormat),
              ),
            const SizedBox(height: 22),
            Text(
              'Withdrawal History',
              style: GoogleFonts.outfit(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            if (orderProvider.isTransactionsLoading && withdrawalHistory.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            else if (withdrawalHistory.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: EmptyStateWidget(
                  icon: Icons.account_balance_outlined,
                  title: 'No Withdrawals Yet',
                  subtitle:
                      'Your settled earnings withdrawals will appear here.',
                ),
              )
            else
              ...withdrawalHistory.map((tx) {
                final shortId = tx.id.length > 6 ? tx.id.substring(0, 6) : tx.id;
                return TransactionCard(
                  transaction: tx,
                  description: 'Withdrawal #$shortId',
                  currencyFormat: currencyFormat,
                  onTap: () => showTransactionDetailsSheet(
                    context,
                    transaction: tx,
                    currencyFormat: currencyFormat,
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildEarningsHeroCard({
    required double withdrawableBalance,
    required double expectedEarnings,
    required double totalCommission,
    required NumberFormat currencyFormat,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Withdrawable Balance',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            currencyFormat.format(withdrawableBalance),
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Expected Earnings (In Escrow)',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currencyFormat.format(expectedEarnings),
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: Colors.white.withValues(alpha: 0.25),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Commission Details',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currencyFormat.format(totalCommission),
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
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                final updated = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => const WithdrawScreen()),
                );
                if (updated == true) _refreshAll();
              },
              icon: const Icon(Icons.arrow_upward_rounded, size: 18),
              label: const Text(
                'Withdraw Available Earnings',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF1B5E20),
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFarmerOrderCard(Order order, NumberFormat currencyFormat) {
    final escrowStatus = order.effectiveEscrowStatus;
    final isEscrowSecured = escrowStatus == EscrowPaymentStatus.locked ||
        escrowStatus == EscrowPaymentStatus.released;
    final paymentReleaseLabel = escrowStatus == EscrowPaymentStatus.released
        ? 'Released to Wallet'
        : escrowStatus == EscrowPaymentStatus.locked
            ? 'Held in Escrow (Releases on Delivery)'
            : escrowStatus == EscrowPaymentStatus.refunded
                ? 'Refunded to Buyer'
                : escrowStatus == EscrowPaymentStatus.disputed
                    ? 'Held (Dispute Review)'
                    : 'Pending Escrow Confirmation';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => OrderDetailsScreen(order: order)),
          ).then((_) => _refreshAll());
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      order.product?.productName.isNotEmpty == true
                          ? order.product!.productName
                          : 'Order #${order.id}',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                      ),
                    ),
                  ),
                  EscrowStatusBadge(status: escrowStatus, compact: true),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _pill(
                    'Order: ${order.displayStatus}',
                    Colors.blue.shade700,
                    Colors.blue.shade50,
                  ),
                  _pill(
                    'Delivery: ${order.status.name.toUpperCase()}',
                    Colors.teal.shade700,
                    Colors.teal.shade50,
                  ),
                  if (isEscrowSecured)
                    _pill(
                      'Escrow Secured',
                      const Color(0xFF2E7D32),
                      Colors.green.shade50,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              _infoRow(
                'Expected Earnings',
                currencyFormat.format(order.effectiveFarmerReceivable),
                bold: true,
                color: AppColors.primary,
              ),
              _infoRow(
                'Platform Commission',
                currencyFormat.format(order.commission),
              ),
              _infoRow('Payment Release Status', paymentReleaseLabel),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(String text, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }

  Widget _infoRow(
    String label,
    String value, {
    bool bold = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                color: color ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
