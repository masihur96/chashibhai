import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/presentation/widgets/transaction_card.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../state/order_provider.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  static const _filters = <String, String>{
    'all': 'All',
    'deposit': 'Deposit',
    'withdrawal': 'Withdrawal',
    'escrow': 'Escrow',
    'release': 'Release',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadTransactions());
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

  Future<void> _loadTransactions({String? type, int page = 1, bool append = false}) async {
    if (!mounted) return;
    final token = await _resolveToken();
    if (!mounted) return;
    await context.read<OrderProvider>().fetchTransactions(
          type: type,
          page: page,
          limit: 10,
          append: append,
          token: token,
        );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final transactions = provider.transactions;
    final isLoading = provider.isTransactionsLoading;
    final selectedType = provider.selectedTxType;
    final error = provider.transactionsError;
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 2);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          'Transaction History',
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
            onPressed: isLoading ? null : () => _loadTransactions(page: 1),
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: _filters.entries.map((entry) {
                final isSelected = selectedType == entry.key;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(entry.value),
                    selected: isSelected,
                    onSelected: (_) => _loadTransactions(type: entry.key, page: 1),
                    selectedColor: const Color(0xFF2E7D32).withValues(alpha: 0.15),
                    checkmarkColor: const Color(0xFF2E7D32),
                    labelStyle: TextStyle(
                      color: isSelected
                          ? const Color(0xFF2E7D32)
                          : Colors.grey.shade700,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    backgroundColor: Colors.white,
                  ),
                );
              }).toList(),
            ),
          ),
          if (error != null && transactions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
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
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _loadTransactions(page: 1),
              color: const Color(0xFF2E7D32),
              child: isLoading && transactions.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
                    )
                  : transactions.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 80),
                            EmptyStateWidget(
                              icon: Icons.history_toggle_off_rounded,
                              title: 'No transactions found',
                              subtitle: 'Your transaction history is empty.',
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: transactions.length +
                              (provider.hasMoreTransactions ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == transactions.length) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: OutlinedButton(
                                  onPressed: isLoading
                                      ? null
                                      : () => _loadTransactions(
                                            page: provider.currentPage + 1,
                                            append: true,
                                          ),
                                  child: const Text('Load More'),
                                ),
                              );
                            }
                            final tx = transactions[index];
                            final shortId = tx.id.length > 6
                                ? tx.id.substring(0, 6)
                                : tx.id;
                            return TransactionCard(
                              transaction: tx,
                              description: 'Transaction #$shortId',
                              currencyFormat: currencyFormat,
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}
