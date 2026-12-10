import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/presentation/widgets/transaction_card.dart';
import '../../../../core/utils/auth_guard.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../state/order_provider.dart';
import './deposit_screen.dart';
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
    'deposit': 'Deposits',
    'withdrawal': 'Withdrawals',
    'escrow': 'Escrow',
  };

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
    final token = await _resolveToken();
    if (!mounted) return;

    await Future.wait([
      orderProvider.fetchWalletBalance(
        token: token,
        authProvider: authProvider,
      ),
      orderProvider.fetchTransactions(page: 1, limit: 10, token: token),
      orderProvider.fetchEscrows(token: token),
    ]);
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
    final walletSummary = orderProvider.walletBalance;
    final availableBalance =
        walletSummary?.availableBalance ?? authProvider.walletBalance;
    final lockedBalance = orderProvider.totalEscrowAmount;
    final totalBalance = walletSummary?.totalBalance ?? (availableBalance + lockedBalance);

    final transactions = orderProvider.transactions;
    final escrows = orderProvider.escrows;
    final isLoading =
        orderProvider.isBalanceLoading || orderProvider.isTransactionsLoading;
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 2);
    final hasShortfall =
        widget.requiredAmount != null && availableBalance < widget.requiredAmount!;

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
              lockedBalance: lockedBalance,
              totalBalance: totalBalance,
              currencyFormat: currencyFormat,
            ),
            const SizedBox(height: 16),
            _buildEscrowVaultCard(
              escrowCount: escrows.length,
              lockedBalance: lockedBalance,
              currencyFormat: currencyFormat,
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Transactions',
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
            ),
            const SizedBox(height: 8),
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
            if (orderProvider.isTransactionsLoading && transactions.isEmpty)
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
                      'Your wallet deposits, withdrawals, and escrow activity will appear here.',
                ),
              )
            else
              ...transactions.take(5).map((tx) {
                final shortId =
                    tx.id.length > 6 ? tx.id.substring(0, 6) : tx.id;
                return TransactionCard(
                  transaction: tx,
                  description: 'Transaction #$shortId',
                  currencyFormat: currencyFormat,
                );
              }),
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

  Widget _buildBalanceHeroCard({
    required double availableBalance,
    required double lockedBalance,
    required double totalBalance,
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
                'Available Balance',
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
                      'BDT Wallet',
                      style: TextStyle(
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
            currencyFormat.format(availableBalance),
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
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'In Escrow',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currencyFormat.format(lockedBalance),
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
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Balance',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currencyFormat.format(totalBalance),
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
          const SizedBox(height: 16),
          Row(
            children: [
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
