import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/custom_buttons.dart';
import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../buyer/presentation/state/product_provider.dart';
import '../../../account/presentation/state/review_provider.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import './invoice_screen.dart';
import './rating_dialog.dart';
import '../../../../core/presentation/widgets/reviews_list_sheet.dart';

class OrderDetailsScreen extends StatelessWidget {
  final Order order;

  const OrderDetailsScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final products = context.watch<ProductProvider>().products;
    final currentUser = context.watch<AuthProvider>().currentUser;
    final reviewProvider = context.watch<ReviewProvider>();
    
    final fallbackProduct = Product(
      id: order.product?.id ?? order.supplyId ?? '',
      farmerId: order.farmerId,
      productName: order.product?.productName.isNotEmpty == true
          ? order.product!.productName
          : 'Unknown Product',
      imageUrl: order.product?.imageUrl ?? '',
      quantity: order.quantity,
      unit: order.unitLabel,
      minimumPrice: order.finalPrice,
      tradeType: TradeType.negotiation,
      startTime: order.createdAt ?? DateTime.now(),
      endTime: order.updatedAt ?? DateTime.now(),
      category: '',
      farmerName: order.farmer?.name,
      farmerPhone: order.farmer?.phone,
      farmerAvatarUrl: order.farmer?.avatarUrl,
      farmerDistrict: order.farmer?.district,
    );

    final product = products.firstWhere(
      (p) => p.id == order.supplyId,
      orElse: () => fallbackProduct,
    );

    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 2);
    
    final isBuyer = currentUser?.id == order.buyerId;
    final reviewerId = currentUser?.id ?? '';
    final revieweeId = isBuyer ? order.farmerId : order.buyerId;
    final hasReviewed = reviewProvider.hasReviewedOrder(order.id, reviewerId);

    return Scaffold(
      appBar: AppBar(
        title: Text('Order #${order.id.length > 8 ? order.id.substring(0, 8) : order.id}', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),

        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long),
            tooltip: 'View Invoice',
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => InvoiceScreen(order: order, product: product)));
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildProductSummary(context, product, currencyFormat),
            if (order.farmer != null || order.buyer != null) ...[
              const SizedBox(height: 24),
              Text('Participants', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _buildParticipantsCard(context),
            ],
            const SizedBox(height: 28),
            Text('Order Timeline', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _buildOrderTimeline(context),
            const SizedBox(height: 32),
            Text('Payment Summary', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _buildPaymentSummary(context, currencyFormat),
            const SizedBox(height: 32),
            if (order.status == OrderStatus.delivered && currentUser != null)
              SizedBox(
                width: double.infinity,
                child: hasReviewed
                    ? InkWell(
                        onTap: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(24),
                              ),
                            ),
                            builder: (context) => ReviewsListSheet(
                              orderId: order.id,
                              userId: revieweeId,
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.green.withValues(alpha: 0.3),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check_circle_outline,
                                  color: Colors.green, size: 18),
                              SizedBox(width: 8),
                              Text(
                                'You have reviewed this order • View Review',
                                style: TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : PrimaryButton(
                        text: 'Rate your Experience',
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                            builder: (context) => RatingDialog(
                              orderId: order.id,
                              reviewerId: reviewerId,
                              revieweeId: revieweeId,
                            ),
                          );
                        },
                      ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductSummary(BuildContext context, Product product, NumberFormat format) {
    final qtyText = order.quantity % 1 == 0
        ? order.quantity.toInt().toString()
        : order.quantity.toStringAsFixed(2);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          ProductImageView(
            imageUrl: product.imageUrl.isNotEmpty
                ? product.imageUrl
                : (order.product?.imageUrl ?? ''),
            width: 60,
            height: 60,
            borderRadius: BorderRadius.circular(12),
            fallbackIcon: Icons.inventory_2,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.productName, style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('$qtyText ${order.unitLabel}', style: TextStyle(color: Colors.grey.shade600)),
                const SizedBox(height: 4),
                Text(
                  'Status: ${order.displayStatus}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          Text(format.format(order.effectiveTotal), style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
        ],
      ),
    );
  }

  Widget _buildParticipantsCard(BuildContext context) {
    Widget buildRow(String role, OrderParticipantInfo p) {
      return Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
            backgroundImage: p.avatarUrl != null && p.avatarUrl!.isNotEmpty
                ? NetworkImage(p.avatarUrl!)
                : null,
            child: p.avatarUrl != null && p.avatarUrl!.isNotEmpty
                ? null
                : Text(
                    p.name.isNotEmpty ? p.name[0].toUpperCase() : 'U',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(role, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
                Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                if (p.district != null || p.phone != null)
                  Text(
                    [if (p.district != null) p.district!, if (p.phone != null) p.phone!].join(' • '),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          if (order.farmer != null) buildRow('Farmer', order.farmer!),
          if (order.farmer != null && order.buyer != null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1),
            ),
          if (order.buyer != null) buildRow('Buyer', order.buyer!),
        ],
      ),
    );
  }

  Widget _buildOrderTimeline(BuildContext context) {
    final firstTitle =
        order.rawStatus.toLowerCase() == 'confirmed' ? 'Order Confirmed' : 'Order Placed';
    final steps = [
      {'title': firstTitle, 'status': OrderStatus.pending},
      {'title': 'Dispatched', 'status': OrderStatus.dispatched},
      {'title': 'Delivered', 'status': OrderStatus.delivered},
    ];

    int currentIndex = steps.indexWhere((s) => s['status'] == order.status);
    if (currentIndex == -1 && order.status == OrderStatus.cancelled) {
      currentIndex = 0; // Show cancelled state separately or just stop at placed
    }

    return Column(
      children: List.generate(steps.length, (index) {
        final step = steps[index];
        final isCompleted = order.status != OrderStatus.cancelled && index <= currentIndex;
        final isCurrent = order.status != OrderStatus.cancelled && index == currentIndex;
        
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isCompleted ? Theme.of(context).colorScheme.primary : Colors.grey.shade300,
                    shape: BoxShape.circle,
                  ),
                  child: isCompleted ? const Icon(Icons.check, color: Colors.white, size: 16) : null,
                ),
                if (index < steps.length - 1)
                  Container(
                    width: 2,
                    height: 40,
                    color: isCompleted && !isCurrent ? Theme.of(context).colorScheme.primary : Colors.grey.shade300,
                  ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step['title'] as String,
                      style: TextStyle(
                        fontWeight: isCurrent || isCompleted ? FontWeight.bold : FontWeight.normal,
                        color: isCompleted ? Colors.black87 : Colors.grey.shade500,
                      ),
                    ),
                    if (isCurrent)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          order.status == OrderStatus.pending ? 'Waiting for farmer to dispatch.' : 
                          order.status == OrderStatus.dispatched ? 'On the way to delivery location.' : 
                          'Successfully delivered.',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildPaymentSummary(BuildContext context, NumberFormat format) {
    return Column(
      children: [
        _buildSummaryRow('Subtotal', format.format(order.finalPrice)),
        const SizedBox(height: 8),
        _buildSummaryRow('Platform Commission', format.format(order.commission)),
        const SizedBox(height: 8),
        _buildSummaryRow('Escrow Fee', format.format(order.finalPrice * 0.01)),
        const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider()),
        _buildSummaryRow('Total Paid', format.format(order.finalPrice + order.commission + (order.finalPrice * 0.01)), isBold: true),
      ],
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal, color: isBold ? Colors.black87 : Colors.grey.shade600)),
        Text(value, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal, fontSize: isBold ? 16 : 14)),
      ],
    );
  }
}
