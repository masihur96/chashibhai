import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/custom_buttons.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../wallet/presentation/state/order_provider.dart';

class InvoiceScreen extends StatefulWidget {
  final Order order;
  final Product product;

  const InvoiceScreen({
    super.key,
    required this.order,
    required this.product,
  });

  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  Map<String, dynamic>? _invoiceData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInvoice());
  }

  Future<void> _loadInvoice() async {
    if (!mounted) return;
    try {
      final token = context.read<AuthProvider>().token;
      final data = await context.read<OrderProvider>().fetchOrderInvoice(
            orderId: widget.order.id,
            token: token,
          );
      if (!mounted) return;
      setState(() {
        _invoiceData = data;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  double _parseNum(dynamic value, double fallback) {
    if (value == null) return fallback;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? fallback;
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final product = widget.product;
    final inv = _invoiceData;
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 2);

    final shortId = order.id.length > 8
        ? order.id.substring(0, 8).toUpperCase()
        : order.id.toUpperCase();
    final invoiceNumber =
        (inv?['invoiceNumber'] ?? inv?['invoice_number'])?.toString() ??
            'INV-$shortId';
    final issuedRaw =
        (inv?['issuedAt'] ?? inv?['createdAt'] ?? inv?['date'])?.toString();
    final issuedDate = (issuedRaw != null ? DateTime.tryParse(issuedRaw) : null) ??
        order.createdAt ??
        DateTime.now();
    final date = DateFormat('dd MMM, yyyy').format(issuedDate.toLocal());

    final buyerName = (inv?['buyerName'] ??
            (inv?['buyer'] is Map ? (inv!['buyer'] as Map)['name'] : null) ??
            order.buyer?.name)
        ?.toString();
    final farmerName = (inv?['farmerName'] ??
            (inv?['farmer'] is Map ? (inv!['farmer'] as Map)['name'] : null) ??
            order.farmer?.name)
        ?.toString();

    final itemName = (inv?['productName'] ??
            (inv?['product'] is Map
                ? (inv!['product'] as Map)['productName']
                : null) ??
            product.productName)
        .toString();
    final quantity = _parseNum(inv?['quantity'], order.quantity);
    final subtotal = _parseNum(
      inv?['subtotal'] ?? inv?['finalPrice'],
      order.finalPrice,
    );
    final commission = _parseNum(
      inv?['commission'] ?? inv?['platformFee'],
      order.commission,
    );
    final totalPaid = _parseNum(
      inv?['totalAmount'] ?? inv?['total'],
      order.effectiveTotal,
    );

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: Text(
          'Invoice',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh Invoice',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _isLoading ? null : _loadInvoice,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'চাষী মঞ্চ',
                        style: GoogleFonts.outfit(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Official Order Receipt',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        invoiceNumber,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        date,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Divider(thickness: 1.5),
              ),

              // Bill To / From
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Billed To',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          buyerName?.isNotEmpty == true ? buyerName! : 'Buyer',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'ID: ${order.buyerId.length > 8 ? order.buyerId.substring(0, 8) : order.buyerId}',
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Supplied By',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          farmerName?.isNotEmpty == true
                              ? farmerName!
                              : 'Farmer',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'ID: ${order.farmerId.length > 8 ? order.farmerId.substring(0, 8) : order.farmerId}',
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // Item details
              Text(
                'Items',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                color: Colors.grey.shade50,
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        'Description',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Text(
                        'Qty',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'Amount',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(flex: 3, child: Text(itemName)),
                    Expanded(
                      flex: 1,
                      child: Text(
                        '${quantity.toStringAsFixed(0)} ${order.unitLabel}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        currencyFormat.format(subtotal),
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Divider(),
              ),

              // Totals
              _buildTotalRow('Subtotal', currencyFormat.format(subtotal)),
              const SizedBox(height: 8),
              _buildTotalRow(
                'Platform Commission',
                currencyFormat.format(commission),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: _buildTotalRow(
                  'Total Amount',
                  currencyFormat.format(totalPaid),
                  isBold: true,
                  isTotal: true,
                ),
              ),
              const SizedBox(height: 36),

              SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  text: 'Copy Receipt Details',
                  onPressed: () {
                    final summary = [
                      'চাষী মঞ্চ Receipt ($invoiceNumber)',
                      'Date: $date',
                      'Order ID: ${order.id}',
                      'Item: $itemName (${quantity.toStringAsFixed(0)} ${order.unitLabel})',
                      'Subtotal: ${currencyFormat.format(subtotal)}',
                      'Commission: ${currencyFormat.format(commission)}',
                      'Total: ${currencyFormat.format(totalPaid)}',
                      'Status: ${order.displayStatus}',
                    ].join('\n');
                    Clipboard.setData(ClipboardData(text: summary));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Receipt summary copied to clipboard!'),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTotalRow(
    String label,
    String value, {
    bool isBold = false,
    bool isTotal = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            color: isBold ? Colors.black87 : Colors.grey.shade600,
            fontSize: isTotal ? 16 : 14,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            fontSize: isTotal ? 18 : 14,
          ),
        ),
      ],
    );
  }
}
