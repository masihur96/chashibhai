import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/app_shimmer.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/presentation/widgets/escrow_status_widgets.dart';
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
    'bid_reservation': 'Bid Reservation',
    'reservation_release': 'Reservation Release',
    'escrow': 'Escrow Lock',
    'release': 'Escrow Release',
    'refund': 'Refund',
    'commission': 'Commission',
    'withdrawal': 'Withdrawal',
  };

  String _selectedDateFilter = 'all'; // all, today, 7d, 30d, custom
  DateTimeRange? _customDateRange;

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

  List<Transaction> _applyDateFilter(List<Transaction> items) {
    if (_selectedDateFilter == 'all') return items;
    final now = DateTime.now();
    return items.where((tx) {
      final d = tx.createdAt;
      if (_selectedDateFilter == 'today') {
        return d.year == now.year && d.month == now.month && d.day == now.day;
      }
      if (_selectedDateFilter == '7d') {
        return d.isAfter(now.subtract(const Duration(days: 7)));
      }
      if (_selectedDateFilter == '30d') {
        return d.isAfter(now.subtract(const Duration(days: 30)));
      }
      if (_selectedDateFilter == 'custom' && _customDateRange != null) {
        final start = DateTime(
          _customDateRange!.start.year,
          _customDateRange!.start.month,
          _customDateRange!.start.day,
        );
        final end = DateTime(
          _customDateRange!.end.year,
          _customDateRange!.end.month,
          _customDateRange!.end.day,
          23,
          59,
          59,
        );
        return !d.isBefore(start) && !d.isAfter(end);
      }
      return true;
    }).toList();
  }

  Future<void> _pickCustomDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: _customDateRange,
    );
    if (picked != null && mounted) {
      setState(() {
        _customDateRange = picked;
        _selectedDateFilter = 'custom';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final transactions = _applyDateFilter(provider.transactions);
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _dateChip('all', 'All Dates'),
                  const SizedBox(width: 8),
                  _dateChip('today', 'Today'),
                  const SizedBox(width: 8),
                  _dateChip('7d', 'Last 7 Days'),
                  const SizedBox(width: 8),
                  _dateChip('30d', 'Last 30 Days'),
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.date_range_rounded, size: 15),
                    label: Text(
                      _selectedDateFilter == 'custom' &&
                              _customDateRange != null
                          ? '${DateFormat('dd MMM').format(_customDateRange!.start)} - ${DateFormat('dd MMM').format(_customDateRange!.end)}'
                          : 'Custom Range',
                      style: TextStyle(
                        fontSize: 12,
                        color: _selectedDateFilter == 'custom'
                            ? const Color(0xFF2E7D32)
                            : Colors.grey.shade700,
                        fontWeight: _selectedDateFilter == 'custom'
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    backgroundColor: _selectedDateFilter == 'custom'
                        ? const Color(0xFF2E7D32).withValues(alpha: 0.15)
                        : Colors.white,
                    onPressed: _pickCustomDateRange,
                  ),
                ],
              ),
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
                  ? const TransactionListShimmer(
                      itemCount: 6,
                      shrinkWrap: false,
                      padding: EdgeInsets.all(16),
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
                              description: '${tx.displayTypeLabel} #$shortId',
                              currencyFormat: currencyFormat,
                              onTap: () => showTransactionDetailsSheet(
                                context,
                                transaction: tx,
                                currencyFormat: currencyFormat,
                              ),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateChip(String key, String label) {
    final selected = _selectedDateFilter == key;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _selectedDateFilter = key),
      selectedColor: const Color(0xFF2E7D32).withValues(alpha: 0.15),
      backgroundColor: Colors.white,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 12,
        color: selected ? const Color(0xFF2E7D32) : Colors.grey.shade700,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }
}
