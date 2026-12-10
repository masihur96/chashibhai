import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/utils/auth_guard.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../state/order_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/presentation/widgets/wallet_card.dart';
import '../../../../core/presentation/widgets/transaction_card.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import './deposit_screen.dart';
import './withdraw_screen.dart';
import './escrow_screen.dart';
import './transactions_screen.dart';

class WalletScreen extends StatelessWidget {
  final double? requiredAmount;

  const WalletScreen({super.key, this.requiredAmount});

  @override
  Widget build(BuildContext context) {
    final balance = context.watch<AuthProvider>().walletBalance;
    final transactions = context.watch<OrderProvider>().transactions;
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 2);
    final hasShortfall = requiredAmount != null && balance < requiredAmount!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Wallet'),
      ),
      body: Column(
        children: [
          if (hasShortfall)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Container(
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
                            'Need ${currencyFormat.format(requiredAmount! - balance)} more to cover ${currencyFormat.format(requiredAmount!)} (Est. Total Value).',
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
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const DepositScreen(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minimumSize: const Size(0, 34),
                      ),
                      child: const Text(
                        'Recharge',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: WalletCard(
              balance: balance,
              currencyFormat: currencyFormat,
              onAddFunds: () async {
                final ok = await AuthGuard.ensureAuthenticated(
                  context,
                  actionName: 'add funds to your wallet',
                );
                if (!ok || !context.mounted) return;
                Navigator.push(context, MaterialPageRoute(builder: (context) => const DepositScreen()));
              },
              onWithdraw: () async {
                final ok = await AuthGuard.ensureAuthenticated(
                  context,
                  actionName: 'withdraw funds from your wallet',
                );
                if (!ok || !context.mounted) return;
                Navigator.push(context, MaterialPageRoute(builder: (context) => const WithdrawScreen()));
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.orange.shade200),
              ),
              color: Colors.orange.shade50,
              child: ListTile(
                leading: Icon(Icons.lock_outline, color: Colors.orange.shade700),
                title: const Text('Escrow Vault', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Manage locked funds and deliveries'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final ok = await AuthGuard.ensureAuthenticated(
                    context,
                    actionName: 'access your escrow vault',
                  );
                  if (!ok || !context.mounted) return;
                  Navigator.push(context, MaterialPageRoute(builder: (context) => const EscrowScreen()));
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Transactions',
                  style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const TransactionsScreen()));
                  },
                  child: const Text('View All'),
                ),
              ],
            ),
          ),
          Expanded(
            child: transactions.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24.0),
                      child: EmptyStateWidget(
                        icon: Icons.receipt_long_outlined,
                        title: 'No Recent Transactions',
                        subtitle:
                            'Your wallet deposits, payments, and transaction history will appear here once activity begins.',
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: transactions.length > 5 ? 5 : transactions.length, // Show up to 5 recent
                    itemBuilder: (context, index) {
                      final tx = transactions[index];
                      final shortId = tx.id.length > 6 ? tx.id.substring(0, 6) : tx.id;
                      return TransactionCard(
                        transaction: tx,
                        description: 'Transaction #$shortId',
                        currencyFormat: currencyFormat,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
