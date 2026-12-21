import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/presentation/widgets/escrow_status_widgets.dart';
import '../../../../core/presentation/widgets/transaction_card.dart';
import '../../../../core/utils/auth_guard.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../buyer/presentation/state/demand_provider.dart';
import '../state/order_provider.dart';
import './deposit_screen.dart';
import './escrow_detail_screen.dart';
import './escrow_screen.dart';
import './transactions_screen.dart';
import './withdraw_screen.dart';

class WalletScreen extends StatefulWidget {
  final double? requiredAmount;

  const WalletScreen({super.key, this.requiredAmount});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  static const _txFilters = <String, String>{
    'all': 'All',
    'deposit': 'Deposit',
    'bid_reservation': 'Bid Reservation',
    'reservation_release': 'Reservation Release',
    'escrow': 'Escrow Lock',
    'release': 'Escrow Release',
    'refund': 'Refund',
    'commission': 'Commission',
    'withdrawal': 'Withdrawal',
  };

  int _selectedHistoryTab = 0; // 0: Wallet, 1: Escrow, 2: Reservations

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshWalletData();
    });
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

  Future<void> _refreshWalletData() async {
    if (!mounted) return;
    final authProvider = context.read<AuthProvider>();
    if (!authProvider.isAuthenticated) return;

    final orderProvider = context.read<OrderProvider>();
    DemandProvider? demandProvider;
    try {
      demandProvider = context.read<DemandProvider>();
    } catch (_) {}
    final token = await _resolveToken();
    if (!mounted) return;

    final futures = <Future<dynamic>>[
      orderProvider.fetchWalletBalance(
        token: token,
        authProvider: authProvider,
      ),
      orderProvider.fetchTransactions(page: 1, limit: 10, token: token),
      orderProvider.fetchEscrows(token: token),
    ];
    if (demandProvider != null && authProvider.userRole != UserRole.farmer) {
      futures.add(demandProvider.fetchMyBids(token: token));
    }
    await Future.wait(futures);
  }

  Future<void> _openDeposit({double? initialAmount}) async {
    final ok = await AuthGuard.ensureAuthenticated(
      context,
      actionName: 'add funds to your wallet',
    );
    if (!ok || !mounted) return;
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => DepositScreen(initialAmount: initialAmount),
      ),
    );
    if (updated == true) {
      _refreshWalletData();
    }
  }

  Future<void> _openWithdraw() async {
    final ok = await AuthGuard.ensureAuthenticated(
      context,
      actionName: 'withdraw funds from your wallet',
    );
    if (!ok || !mounted) return;
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const WithdrawScreen()),
    );
    if (updated == true) {
      _refreshWalletData();
    }
  }

  Future<void> _openEscrow() async {
    final ok = await AuthGuard.ensureAuthenticated(
      context,
      actionName: 'access your escrow vault',
    );
    if (!ok || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const EscrowScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final orderProvider = context.watch<OrderProvider>();
    DemandProvider? demandProvider;
    try {
      demandProvider = context.watch<DemandProvider>();
    } catch (_) {}
    final isFarmer = authProvider.userRole == UserRole.farmer;
    final walletSummary = orderProvider.walletBalance;
    final availableBalance =
        walletSummary?.availableBalance ?? authProvider.walletBalance;
    final reservedBalance = walletSummary?.reservedBalance ?? 0.0;
    final lockedBalance = orderProvider.totalEscrowAmount;
    final totalBalance = walletSummary?.totalBalance ??
        (availableBalance + reservedBalance + lockedBalance);
    final pendingDeposits = walletSummary?.pendingDeposits ?? 0.0;
    final pendingWithdrawals = walletSummary?.pendingWithdrawals ?? 0.0;
    final totalDeposited = walletSummary?.totalDeposited ?? 0.0;
    final totalWithdrawn = walletSummary?.totalWithdrawn ?? 0.0;
    final walletStatus = (walletSummary?.status ?? 'active').toUpperCase();

    final transactions = orderProvider.transactions;
    final escrows = orderProvider.escrows;
    final bids = demandProvider?.myBids ?? const <Bid>[];
    final isLoading =
        orderProvider.isBalanceLoading || orderProvider.isTransactionsLoading;
    final walletError = orderProvider.walletError;
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 2);
    final hasShortfall =
        !isFarmer &&
        widget.requiredAmount != null &&
        availableBalance < widget.requiredAmount!;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          'My Wallet',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF2E7D32),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh Wallet',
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
            onPressed: isLoading ? null : _refreshWalletData,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshWalletData,
        color: const Color(0xFF2E7D32),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (walletError != null) ...[
              _buildErrorBanner(walletError),
              const SizedBox(height: 12),
            ],
            if (hasShortfall) ...[
              _buildShortfallBanner(
                availableBalance: availableBalance,
                requiredAmount: widget.requiredAmount!,
                currencyFormat: currencyFormat,
              ),
              const SizedBox(height: 14),
            ],
            _buildBalanceHeroCard(
              availableBalance: availableBalance,
              reservedBalance: reservedBalance,
              lockedBalance: lockedBalance,
              totalBalance: totalBalance,
              walletStatus: walletStatus,
              isFarmer: isFarmer,
              withdrawableBalance: walletSummary?.effectiveWithdrawable ?? availableBalance,
              pendingEarnings: walletSummary?.pendingEarnings ?? lockedBalance,
              currencyFormat: currencyFormat,
            ),
            if (pendingDeposits > 0 || pendingWithdrawals > 0) ...[
              const SizedBox(height: 12),
              _buildPendingActivityCard(
                pendingDeposits: pendingDeposits,
                pendingWithdrawals: pendingWithdrawals,
                currencyFormat: currencyFormat,
              ),
            ],
            const SizedBox(height: 12),
            _buildLifetimeStatsRow(
              totalDeposited: totalDeposited,
              totalWithdrawn: totalWithdrawn,
              currencyFormat: currencyFormat,
            ),
            const SizedBox(height: 12),
            _buildEscrowVaultCard(
              escrowCount: escrows.length,
              lockedBalance: lockedBalance,
              currencyFormat: currencyFormat,
            ),
            const SizedBox(height: 20),
            _buildHistorySectionHeader(context),
            const SizedBox(height: 10),
            _buildHistoryTabs(isFarmer: isFarmer),
            const SizedBox(height: 12),
            if (_selectedHistoryTab == 0)
              _buildWalletTransactionsSection(
                orderProvider: orderProvider,
                transactions: transactions,
                currencyFormat: currencyFormat,
              )
            else if (_selectedHistoryTab == 1)
              _buildEscrowHistorySection(
                orderProvider: orderProvider,
                escrows: escrows,
                currencyFormat: currencyFormat,
              )
            else
              _buildReservationHistorySection(
                bids: bids,
                transactions: transactions,
                isLoading: demandProvider?.isMyBidsLoading ?? false,
                currencyFormat: currencyFormat,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildShortfallBanner({
    required double availableBalance,
    required double requiredAmount,
    required NumberFormat currencyFormat,
  }) {
    final shortfall = (requiredAmount - availableBalance).clamp(0.0, double.infinity);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orange.shade300),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: Colors.orange.shade800,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recharge Wallet Required',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.orange.shade900,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Need ${currencyFormat.format(shortfall)} more to cover ${currencyFormat.format(requiredAmount)} (Est. Total Value).',
                  style: TextStyle(
                    color: Colors.orange.shade900,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () => _openDeposit(initialAmount: shortfall),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade700,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 34),
            ),
            child: const Text(
              'Recharge',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String error) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: Colors.red.shade700, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              error,
              style: TextStyle(color: Colors.red.shade800, fontSize: 12.5),
            ),
          ),
          TextButton(
            onPressed: _refreshWalletData,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildHistorySectionHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Wallet & Escrow Activity',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        TextButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const TransactionsScreen(),
              ),
            );
          },
          child: const Text('View All'),
        ),
      ],
    );
  }

  Widget _buildHistoryTabs({required bool isFarmer}) {
    final tabs = <String>[
      'Wallet History',
      'Escrow History',
      if (!isFarmer) 'Reservations',
    ];
    return Row(
      children: List.generate(tabs.length, (index) {
        final selected = _selectedHistoryTab == index;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index < tabs.length - 1 ? 8 : 0),
            child: ChoiceChip(
              label: Center(
                child: Text(
                  tabs[index],
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: selected ? const Color(0xFF2E7D32) : Colors.grey.shade700,
                  ),
                ),
              ),
              selected: selected,
              onSelected: (_) => setState(() => _selectedHistoryTab = index),
              selectedColor: const Color(0xFF2E7D32).withValues(alpha: 0.14),
              backgroundColor: Colors.white,
              showCheckmark: false,
            ),
          ),
        );
      }),
    );
  }

  Widget _buildWalletTransactionsSection({
    required OrderProvider orderProvider,
    required List<Transaction> transactions,
    required NumberFormat currencyFormat,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _txFilters.entries.map((entry) {
              final isSelected = orderProvider.selectedTxType == entry.key;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(entry.value),
                  selected: isSelected,
                  onSelected: (_) async {
                    final token = await _resolveToken();
                    if (!mounted) return;
                    orderProvider.fetchTransactions(
                      type: entry.key,
                      page: 1,
                      limit: 10,
                      token: token,
                    );
                  },
                  selectedColor:
                      const Color(0xFF2E7D32).withValues(alpha: 0.14),
                  checkmarkColor: const Color(0xFF2E7D32),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    color: isSelected
                        ? const Color(0xFF2E7D32)
                        : Colors.grey.shade700,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                  backgroundColor: Colors.white,
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (orderProvider.transactionsError != null && transactions.isEmpty)
          _buildErrorBanner(orderProvider.transactionsError!)
        else if (orderProvider.isTransactionsLoading && transactions.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
            ),
          )
        else if (transactions.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: EmptyStateWidget(
              icon: Icons.receipt_long_outlined,
              title: 'No Recent Transactions',
              subtitle:
                  'Your wallet deposits, reservations, escrow locks, and withdrawals will appear here.',
            ),
          )
        else
          ...transactions.take(8).map((tx) {
            final shortId = tx.id.length > 6 ? tx.id.substring(0, 6) : tx.id;
            return TransactionCard(
              transaction: tx,
              description: '${tx.displayTypeLabel} #$shortId',
              currencyFormat: currencyFormat,
              onTap: () => showTransactionDetailsSheet(
                context,
                transaction: tx,
                currencyFormat: currencyFormat,
              ),
            );
          }),
      ],
    );
  }

  Widget _buildEscrowHistorySection({
    required OrderProvider orderProvider,
    required List<EscrowRecord> escrows,
    required NumberFormat currencyFormat,
  }) {
    if (orderProvider.escrowError != null && escrows.isEmpty) {
      return _buildErrorBanner(orderProvider.escrowError!);
    }
    if (orderProvider.isEscrowsLoading && escrows.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
        ),
      );
    }
    if (escrows.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: EmptyStateWidget(
          icon: Icons.shield_outlined,
          title: 'No Escrow Transactions',
          subtitle: 'Active and settled escrow locks will appear here.',
        ),
      );
    }
    return Column(
      children: escrows.map((escrow) {
        final status = EscrowPaymentStatus.fromString(escrow.status);
        final shortId =
            escrow.id.length > 8 ? escrow.id.substring(0, 8) : escrow.id;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: ListTile(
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
              backgroundColor: EscrowStatusBadge.bgColorFor(status),
              child: Icon(
                EscrowStatusBadge.iconFor(status),
                color: EscrowStatusBadge.colorFor(status),
                size: 20,
              ),
            ),
            title: Text(
              escrow.productName?.isNotEmpty == true
                  ? escrow.productName!
                  : 'Escrow #$shortId',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 14.5,
              ),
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
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 4),
                EscrowStatusBadge(status: status, compact: true),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildReservationHistorySection({
    required List<Bid> bids,
    required List<Transaction> transactions,
    required bool isLoading,
    required NumberFormat currencyFormat,
  }) {
    final reservationTxs = transactions
        .where(
          (tx) =>
              tx.type == TransactionType.bidReservation ||
              tx.type == TransactionType.reservationRelease,
        )
        .toList();

    if (isLoading && bids.isEmpty && reservationTxs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
        ),
      );
    }

    if (bids.isEmpty && reservationTxs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: EmptyStateWidget(
          icon: Icons.gavel_rounded,
          title: 'No Bid Reservations',
          subtitle:
              'When you place an auction bid, reserved and released funds appear here.',
        ),
      );
    }

    return Column(
      children: [
        ...bids.take(6).map((bid) {
          final statusLower = (bid.reservationStatus ?? bid.status ?? 'active').toLowerCase();
          final isReleased = statusLower.contains('releas') ||
              statusLower == 'outbid' ||
              statusLower == 'lost';
          final isConverted = statusLower.contains('lock') ||
              statusLower.contains('escrow') ||
              bid.escrowStatus?.toLowerCase() == 'locked';
          final reservedAmt = bid.reservedAmount ?? bid.amount;
          final badgeColor = isConverted
              ? Colors.orange.shade800
              : isReleased
                  ? Colors.green.shade700
                  : Colors.amber.shade900;
          final badgeLabel = isConverted
              ? 'CONVERTED TO ESCROW'
              : isReleased
                  ? 'RELEASED'
                  : 'RESERVED';
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              leading: CircleAvatar(
                backgroundColor: badgeColor.withValues(alpha: 0.12),
                child: Icon(Icons.gavel_rounded, color: badgeColor, size: 20),
              ),
              title: Text(
                bid.productName?.isNotEmpty == true
                    ? bid.productName!
                    : 'Auction Bid #${bid.id.length > 6 ? bid.id.substring(0, 6) : bid.id}',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                ),
              ),
              subtitle: Text(
                'Bid: ${currencyFormat.format(bid.amount)} • ${DateFormat('dd MMM, hh:mm a').format(bid.createdAt)}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    currencyFormat.format(reservedAmt),
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      badgeLabel,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: badgeColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        ...reservationTxs.take(4).map((tx) {
          final shortId = tx.id.length > 6 ? tx.id.substring(0, 6) : tx.id;
          return TransactionCard(
            transaction: tx,
            description: '${tx.displayTypeLabel} #$shortId',
            currencyFormat: currencyFormat,
            onTap: () => showTransactionDetailsSheet(
              context,
              transaction: tx,
              currencyFormat: currencyFormat,
            ),
          );
        }),
      ],
    );
  }

  Widget _buildPendingActivityCard({
    required double pendingDeposits,
    required double pendingWithdrawals,
    required NumberFormat currencyFormat,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.hourglass_top_rounded,
            color: Colors.amber.shade900,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pending Wallet Activity',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: Colors.amber.shade900,
                  ),
                ),
                const SizedBox(height: 3),
                if (pendingDeposits > 0)
                  Text(
                    'Pending Deposit: ${currencyFormat.format(pendingDeposits)} (awaiting verification)',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.amber.shade900,
                    ),
                  ),
                if (pendingWithdrawals > 0)
                  Text(
                    'Pending Withdrawal: ${currencyFormat.format(pendingWithdrawals)} (processing)',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.amber.shade900,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLifetimeStatsRow({
    required double totalDeposited,
    required double totalWithdrawn,
    required NumberFormat currencyFormat,
  }) {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            icon: Icons.south_west_rounded,
            iconColor: Colors.green.shade700,
            bgColor: Colors.green.shade50,
            label: 'Total Deposited',
            value: currencyFormat.format(totalDeposited),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildStatCard(
            icon: Icons.north_east_rounded,
            iconColor: Colors.blue.shade700,
            bgColor: Colors.blue.shade50,
            label: 'Total Withdrawn',
            value: currencyFormat.format(totalWithdrawn),
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
            child: Icon(icon, size: 16, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceHeroCard({
    required double availableBalance,
    required double reservedBalance,
    required double lockedBalance,
    required double totalBalance,
    required String walletStatus,
    required bool isFarmer,
    required double withdrawableBalance,
    required double pendingEarnings,
    required NumberFormat currencyFormat,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2E7D32).withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isFarmer ? 'Withdrawable Balance' : 'Available Balance',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      size: 13,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'BDT • $walletStatus',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            currencyFormat.format(
              isFarmer ? withdrawableBalance : availableBalance,
            ),
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: isFarmer
                ? Row(
                    children: [
                      Expanded(
                        child: _heroMetric(
                          'Pending Escrow',
                          currencyFormat.format(pendingEarnings),
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 28,
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _heroMetric(
                          'Total Balance',
                          currencyFormat.format(totalBalance),
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: _heroMetric(
                          'Total Balance',
                          currencyFormat.format(totalBalance),
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 28,
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _heroMetric(
                          'Reserved',
                          currencyFormat.format(reservedBalance),
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 28,
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _heroMetric(
                          'Escrow Locked',
                          currencyFormat.format(lockedBalance),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (!isFarmer) ...[
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _openDeposit(),
                    icon: const Icon(Icons.add_circle_outline, size: 18),
                    label: const Text(
                      'Add Funds',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF1B5E20),
                      elevation: 0,
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openWithdraw,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                  label: const Text(
                    'Withdraw',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.6)),
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildEscrowVaultCard({
    required int escrowCount,
    required double lockedBalance,
    required NumberFormat currencyFormat,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: _openEscrow,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.orange.shade200),
            color: Colors.orange.shade50.withValues(alpha: 0.55),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  color: Colors.orange.shade800,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Escrow Vault',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      escrowCount > 0
                          ? '$escrowCount active lock${escrowCount == 1 ? '' : 's'} • ${currencyFormat.format(lockedBalance)} locked'
                          : 'View locked funds & delivery escrow history',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.orange.shade700),
            ],
          ),
        ),
      ),
    );
  }
}
