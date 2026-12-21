import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/presentation/widgets/escrow_status_widgets.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../state/order_provider.dart';
import 'deposit_screen.dart';
import 'escrow_detail_screen.dart';

class EscrowScreen extends StatefulWidget {
  const EscrowScreen({super.key});

  @override
  State<EscrowScreen> createState() => _EscrowScreenState();
}

class _EscrowScreenState extends State<EscrowScreen> {
  String _selectedStatus = 'all';

  static const _statusFilters = <String, String>{
    'all': 'All',
    'locked': 'Locked',
    'released': 'Released',
    'refunded': 'Refunded',
    'disputed': 'Disputed',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadEscrowData());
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

  Future<void> _loadEscrowData() async {
    if (!mounted) return;
    final authProvider = context.read<AuthProvider>();
    final orderProvider = context.read<OrderProvider>();
    final token = await _resolveToken();
    if (!mounted) return;
    await Future.wait([
      orderProvider.fetchEscrows(token: token),
      orderProvider.fetchWalletBalance(
        token: token,
        authProvider: authProvider,
      ),
    ]);
  }

  List<EscrowRecord> _filterEscrows(List<EscrowRecord> escrows) {
    if (_selectedStatus == 'all') return escrows;
    return escrows.where((e) {
      final parsed = EscrowPaymentStatus.fromString(e.status);
      return parsed.name.toLowerCase() == _selectedStatus;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final authProvider = context.watch<AuthProvider>();
    final escrows = provider.escrows;
    final filteredEscrows = _filterEscrows(escrows);
    final wallet = provider.walletBalance;

    final isLoading = provider.isEscrowsLoading || provider.isBalanceLoading;
    final error = provider.escrowError;
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 2);

    final lockedBalance = escrows.isNotEmpty
        ? escrows.fold(0.0, (sum, e) => sum + e.amount)
        : (wallet?.lockedBalance ?? provider.totalEscrowAmount);
    final reservedBalance = wallet?.reservedBalance ?? 0.0;
    final availableBalance =
        wallet?.availableBalance ?? authProvider.walletBalance;
    final pendingDeposits = wallet?.pendingDeposits ?? 0.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F7),
      appBar: AppBar(
        title: Text(
          'Escrow Vault',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh Escrow',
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
            onPressed: isLoading ? null : _loadEscrowData,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadEscrowData,
        color: AppColors.primary,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildVaultHeroCard(
              lockedBalance: lockedBalance,
              reservedBalance: reservedBalance,
              availableBalance: availableBalance,
              pendingDeposits: pendingDeposits,
              activeCount: escrows.length,
              currencyFormat: currencyFormat,
            ),
            if (pendingDeposits > 0) ...[
              const SizedBox(height: 12),
              _buildPendingDepositBanner(
                pendingDeposits: pendingDeposits,
                currencyFormat: currencyFormat,
              ),
            ],
            const SizedBox(height: 16),
            _buildEscrowProtectionGuide(),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Escrow Records',
                  style: GoogleFonts.outfit(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${filteredEscrows.length} ${filteredEscrows.length == 1 ? 'record' : 'records'}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _statusFilters.entries.map((entry) {
                  final isSelected = _selectedStatus == entry.key;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value),
                      selected: isSelected,
                      onSelected: (_) =>
                          setState(() => _selectedStatus = entry.key),
                      selectedColor: AppColors.primary.withValues(alpha: 0.14),
                      backgroundColor: Colors.white,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: isSelected
                            ? AppColors.primary
                            : Colors.grey.shade700,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            if (error != null && escrows.isEmpty)
              _buildErrorCard(error)
            else if (isLoading && escrows.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            else if (filteredEscrows.isEmpty)
              _buildEmptyEscrowCard(
                hasAnyEscrow: escrows.isNotEmpty,
                onDepositTap: () async {
                  final updated = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(builder: (_) => const DepositScreen()),
                  );
                  if (updated == true) _loadEscrowData();
                },
              )
            else
              ...filteredEscrows
                  .map((escrow) => _buildEscrowTile(escrow, currencyFormat)),
          ],
        ),
      ),
    );
  }

  Widget _buildVaultHeroCard({
    required double lockedBalance,
    required double reservedBalance,
    required double availableBalance,
    required double pendingDeposits,
    required int activeCount,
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
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.22),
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
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Total Escrow Locked',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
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
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$activeCount Active',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            currencyFormat.format(lockedBalance),
            style: GoogleFonts.outfit(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _heroMetric(
                    'Available',
                    currencyFormat.format(availableBalance),
                  ),
                ),
                _verticalDivider(),
                Expanded(
                  child: _heroMetric(
                    'Bid Reserved',
                    currencyFormat.format(reservedBalance),
                  ),
                ),
                _verticalDivider(),
                Expanded(
                  child: _heroMetric(
                    'Pending Deposit',
                    currencyFormat.format(pendingDeposits),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 10.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _verticalDivider() {
    return Container(
      width: 1,
      height: 26,
      color: Colors.white.withValues(alpha: 0.25),
    );
  }

  Widget _buildPendingDepositBanner({
    required double pendingDeposits,
    required NumberFormat currencyFormat,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Row(
        children: [
          Icon(Icons.hourglass_top_rounded, color: Colors.amber.shade900, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Pending deposit of ${currencyFormat.format(pendingDeposits)} is awaiting verification before it becomes available for Escrow.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.amber.shade900,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEscrowProtectionGuide() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.shield_outlined,
                color: AppColors.primary,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'How Chashi Bhai Escrow Works',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  fontSize: 14.5,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _guideStep(
            '1',
            'Order Confirmed',
            'Funds lock safely in Escrow when an auction is won, a negotiation is accepted, or a demand offer is confirmed.',
          ),
          const SizedBox(height: 8),
          _guideStep(
            '2',
            'Delivery Verified',
            'Your payment stays protected until the produce is dispatched and you confirm delivery receipt.',
          ),
          const SizedBox(height: 8),
          _guideStep(
            '3',
            'Settled or Refunded',
            'Escrow releases to the farmer upon delivery, or refunds to your wallet if the order is cancelled.',
          ),
        ],
      ),
    );
  }

  Widget _guideStep(String step, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 10,
          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
          child: Text(
            step,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade700,
                height: 1.35,
              ),
              children: [
                TextSpan(
                  text: '$title: ',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                TextSpan(text: subtitle),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorCard(String error) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: Colors.red.shade700),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              error,
              style: TextStyle(color: Colors.red.shade800, fontSize: 12.5),
            ),
          ),
          TextButton(onPressed: _loadEscrowData, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildEmptyEscrowCard({
    required bool hasAnyEscrow,
    required VoidCallback onDepositTap,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          EmptyStateWidget(
            icon: Icons.shield_outlined,
            title: hasAnyEscrow ? 'No Matching Escrow Records' : 'No Active Escrow Locks',
            subtitle: hasAnyEscrow
                ? 'Try selecting a different status filter above.'
                : 'Funds locked for confirmed orders will appear here with full audit tracking.',
          ),
          if (!hasAnyEscrow) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onDepositTap,
              icon: const Icon(Icons.add_circle_outline, size: 18),
              label: const Text('Add Funds to Wallet'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEscrowTile(EscrowRecord escrow, NumberFormat currencyFormat) {
    final shortId = escrow.id.length > 8 ? escrow.id.substring(0, 8) : escrow.id;
    final parsedStatus = EscrowPaymentStatus.fromString(escrow.status);
    final fg = EscrowStatusBadge.colorFor(parsedStatus);
    final bg = EscrowStatusBadge.bgColorFor(parsedStatus);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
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
            MaterialPageRoute(
              builder: (_) => EscrowDetailScreen(
                escrowId: escrow.id,
                initialEscrow: escrow,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: bg,
                child: Icon(
                  EscrowStatusBadge.iconFor(parsedStatus),
                  color: fg,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      escrow.productName?.isNotEmpty == true
                          ? escrow.productName!
                          : 'Escrow #$shortId',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (escrow.orderId.isNotEmpty) 'Order #${escrow.orderId}',
                        if (escrow.createdAt != null)
                          DateFormat('dd MMM yyyy').format(escrow.createdAt!),
                      ].join(' • '),
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    currencyFormat.format(escrow.amount),
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  EscrowStatusBadge(status: parsedStatus, compact: true),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
