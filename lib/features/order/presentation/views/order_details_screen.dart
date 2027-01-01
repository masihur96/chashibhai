import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/custom_buttons.dart';
import '../../../../core/presentation/widgets/escrow_status_widgets.dart';
import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../../core/presentation/widgets/reviews_list_sheet.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../account/presentation/state/review_provider.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../buyer/presentation/state/product_provider.dart';
import '../../../wallet/data/datasources/wallet_remote_data_source.dart';
import '../../../wallet/presentation/state/order_provider.dart';
import '../../../wallet/presentation/views/escrow_detail_screen.dart';
import './invoice_screen.dart';
import './rating_dialog.dart';

class OrderDetailsScreen extends StatefulWidget {
  final Order order;

  const OrderDetailsScreen({super.key, required this.order});

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchOrderDetails());
  }

  Future<String> _resolveToken() async {
    String? token;
    try {
      token = context.read<AuthProvider>().token;
    } catch (_) {}
    if (token == null || token.isEmpty) {
      try {
        token = await StorageService().getAccessToken();
      } catch (_) {}
    }
    if (token == null || token.isEmpty) {
      return WalletRemoteDataSourceImpl.defaultMyOrdersToken;
    }
    return token;
  }

  Future<void> _fetchOrderDetails() async {
    if (!mounted) return;
    final token = await _resolveToken();
    if (!mounted) return;
    final orderProvider = context.read<OrderProvider>();
    final fetched = await orderProvider.fetchOrderById(
      orderId: widget.order.id,
      token: token,
    );
    if (!mounted) return;
    final escrowId = fetched?.escrowId ?? widget.order.escrowId;
    if (escrowId != null && escrowId.isNotEmpty) {
      orderProvider.fetchEscrowById(escrowId: escrowId, token: token).ignore();
    } else {
      orderProvider.fetchEscrows(token: token).ignore();
    }
  }

  Order _resolveCurrentOrder(OrderProvider orderProvider) {
    if (orderProvider.selectedOrder?.id == widget.order.id) {
      return orderProvider.selectedOrder!;
    }
    for (final item in orderProvider.orders) {
      if (item.id == widget.order.id) {
        return item;
      }
    }
    return widget.order;
  }

  Future<void> _confirmAndRunAction({
    required String title,
    required String message,
    required String confirmLabel,
    required Color confirmColor,
    required Future<Order> Function(String token) action,
    required String successMessage,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          title,
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep Current'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: confirmColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final token = await _resolveToken();
    if (!mounted) return;

    try {
      await action(token);
      if (!mounted) return;
      final orderProvider = context.read<OrderProvider>();
      final authProvider = context.read<AuthProvider>();
      orderProvider.fetchOrderById(orderId: widget.order.id, token: token).ignore();
      orderProvider
          .fetchWalletBalance(token: token, authProvider: authProvider)
          .ignore();
      orderProvider.fetchEscrows(token: token).ignore();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(successMessage),
          backgroundColor: AppColors.primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final err = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = context.watch<ProductProvider>().products;
    final currentUser = context.watch<AuthProvider>().currentUser;
    final reviewProvider = context.watch<ReviewProvider>();
    final orderProvider = context.watch<OrderProvider>();

    final order = _resolveCurrentOrder(orderProvider);
    final isDetailLoading = orderProvider.isOrderDetailLoading;
    final isActionLoading = orderProvider.isOrderActionLoading;
    final detailError = orderProvider.orderDetailError;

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
    final shortId = order.id.length > 8
        ? order.id.substring(0, 8).toUpperCase()
        : order.id.toUpperCase();

    final isBuyer = currentUser?.id == order.buyerId;
    final isSeller = currentUser != null &&
        currentUser.id.isNotEmpty &&
        currentUser.id == order.farmerId;
    final viewerRole = isSeller
        ? UserRole.farmer
        : (isBuyer
            ? UserRole.buyer
            : (currentUser?.role ?? UserRole.buyer));
    EscrowRecord? matchedEscrow;
    if (order.escrowId != null &&
        orderProvider.selectedEscrow?.id == order.escrowId) {
      matchedEscrow = orderProvider.selectedEscrow;
    } else {
      for (final e in orderProvider.escrows) {
        if (e.orderId == order.id ||
            (order.escrowId != null && e.id == order.escrowId)) {
          matchedEscrow = e;
          break;
        }
      }
    }
    final reviewerId = currentUser?.id ?? '';
    final revieweeId = isBuyer ? order.farmerId : order.buyerId;
    final hasReviewed = reviewProvider.hasReviewedOrder(order.id, reviewerId);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(
        title: Text(
          'Order #$shortId',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh Details',
            onPressed: isDetailLoading ? null : _fetchOrderDetails,
            icon: isDetailLoading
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
          IconButton(
            icon: const Icon(Icons.receipt_long_rounded),
            tooltip: 'View Invoice',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => InvoiceScreen(
                    order: order,
                    product: product,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (isDetailLoading)
            const LinearProgressIndicator(
              minHeight: 2.5,
              color: AppColors.primaryLight,
              backgroundColor: Colors.transparent,
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _fetchOrderDetails,
              color: AppColors.primary,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (detailError != null) ...[
                      _buildErrorBanner(detailError),
                      const SizedBox(height: 14),
                    ],
                    _buildOrderHeaderCard(context, order, shortId),
                    const SizedBox(height: 16),
                    _buildProductSummary(context, order, product, currencyFormat),
                    if (order.farmer != null || order.buyer != null) ...[
                      const SizedBox(height: 22),
                      _sectionTitle('Participants'),
                      const SizedBox(height: 10),
                      _buildParticipantsCard(
                        context,
                        order,
                        currentUser?.id,
                      ),
                    ],
                    const SizedBox(height: 22),
                    _sectionTitle('Order Timeline'),
                    const SizedBox(height: 12),
                    _buildTimelineCard(context, order),
                    const SizedBox(height: 22),
                    _sectionTitle('Payment Summary'),
                    const SizedBox(height: 10),
                    _buildPaymentSummaryCard(context, order, currencyFormat),
                    const SizedBox(height: 22),
                    _sectionTitle('Escrow Payment Details'),
                    const SizedBox(height: 10),
                    EscrowPaymentDetailsCard(
                      order: order,
                      escrow: matchedEscrow,
                      viewerRole: viewerRole,
                      currencyFormat: currencyFormat,
                      onOpenEscrowDetail: matchedEscrow != null
                          ? () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => EscrowDetailScreen(
                                    escrowId: matchedEscrow!.id,
                                    initialEscrow: matchedEscrow,
                                  ),
                                ),
                              );
                            }
                          : null,
                    ),
                    if (
                        (order.status == OrderStatus.confirmed ||
                            order.status == OrderStatus.dispatched)) ...[
                      const SizedBox(height: 22),
                      _sectionTitle('Order Actions'),
                      const SizedBox(height: 10),
                      _buildOrderActionsCard(
                        context,
                        order,
                        isActionLoading,
                        isSellerOrFarmer: isSeller ||
                            currentUser?.role == UserRole.farmer,
                        isAdmin: currentUser?.role == UserRole.admin,
                        isUnauthenticated: currentUser == null,
                      ),
                    ],
                    if (order.status == OrderStatus.delivered &&
                        currentUser != null) ...[
                      const SizedBox(height: 22),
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
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 16),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color:
                                          Colors.green.withValues(alpha: 0.3),
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.check_circle_outline,
                                        color: Colors.green,
                                        size: 18,
                                      ),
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
                                    shape: const RoundedRectangleBorder(
                                      borderRadius: BorderRadius.vertical(
                                        top: Radius.circular(24),
                                      ),
                                    ),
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
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.outfit(
        fontSize: 17.5,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _buildErrorBanner(String error) {
    return Container(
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
              style: TextStyle(
                color: Colors.red.shade900,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: _fetchOrderDetails,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderHeaderCard(
    BuildContext context,
    Order order,
    String shortId,
  ) {
    final createdText = order.createdAt != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(order.createdAt!.toLocal())
        : null;
    final updatedText = order.updatedAt != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(order.updatedAt!.toLocal())
        : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E9E6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: order.id));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Copied Order ID: ${order.id}'),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F6F8),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'ID #$shortId',
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.copy_rounded, size: 13, color: Colors.grey.shade600),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  order.demandId != null ? 'Demand Order' : 'Direct Supply',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
              const Spacer(),
              _buildStatusPill(order),
            ],
          ),
          if (createdText != null || updatedText != null) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFEDF0ED)),
            const SizedBox(height: 10),
            Row(
              children: [
                if (createdText != null)
                  Expanded(
                    child: _TimestampTile(
                      label: 'Created',
                      value: createdText,
                    ),
                  ),
                if (createdText != null && updatedText != null)
                  const SizedBox(width: 12),
                if (updatedText != null)
                  Expanded(
                    child: _TimestampTile(
                      label: 'Last Updated',
                      value: updatedText,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusPill(Order order) {
    Color color;
    IconData icon;

    switch (order.status) {
      case OrderStatus.confirmed:
        color = const Color(0xFF00897B);
        icon = Icons.verified_outlined;
        break;
      case OrderStatus.dispatched:
        color = AppColors.info;
        icon = Icons.local_shipping_outlined;
        break;
      case OrderStatus.delivered:
        color = AppColors.success;
        icon = Icons.check_circle_outline_rounded;
        break;
      case OrderStatus.cancelled:
        color = AppColors.error;
        icon = Icons.cancel_outlined;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            order.displayStatus.toUpperCase(),
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductSummary(
    BuildContext context,
    Order order,
    Product product,
    NumberFormat format,
  ) {
    final qtyText = order.quantity % 1 == 0
        ? order.quantity.toInt().toString()
        : order.quantity.toStringAsFixed(2);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E9E6)),
      ),
      child: Row(
        children: [
          ProductImageView(
            imageUrl: product.imageUrl.isNotEmpty
                ? product.imageUrl
                : (order.product?.imageUrl ?? ''),
            width: 68,
            height: 68,
            borderRadius: BorderRadius.circular(12),
            fallbackIcon: Icons.eco_outlined,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.productName,
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$qtyText ${order.unitLabel} • ${format.format(order.finalPrice)}/${order.unitLabel}',
                  style: TextStyle(
                    color: Colors.grey.shade700,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Total',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade500,
                ),
              ),
              Text(
                format.format(order.effectiveTotal),
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildParticipantsCard(
    BuildContext context,
    Order order,
    String? currentUserId,
  ) {
    Widget buildRow(String role, OrderParticipantInfo p, Color accent) {
      final hasAvatar = p.avatarUrl != null && p.avatarUrl!.isNotEmpty;
      return Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: accent.withValues(alpha: 0.12),
            backgroundImage: hasAvatar ? NetworkImage(p.avatarUrl!) : null,
            child: hasAvatar
                ? null
                : Text(
                    p.name.isNotEmpty ? p.name[0].toUpperCase() : 'U',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: accent,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  role,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: accent,
                  ),
                ),
                Text(
                  p.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (p.district != null || p.phone != null)
                  Text(
                    [
                      if (p.district != null) p.district!,
                      if (p.phone != null) p.phone!,
                    ].join(' • '),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    final isFarmer = currentUserId != null && currentUserId == order.farmerId;
    final isBuyer = currentUserId != null && currentUserId == order.buyerId;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E9E6)),
      ),
      child: Column(
        children: [
          if (order.farmer != null)
            buildRow(
              isFarmer ? 'Farmer (You)' : 'Farmer',
              order.farmer!,
              AppColors.primary,
            ),
          if (order.farmer != null && order.buyer != null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: Color(0xFFEDF0ED)),
            ),
          if (order.buyer != null)
            buildRow(
              isBuyer ? 'Buyer (You)' : 'Buyer',
              order.buyer!,
              AppColors.info,
            ),
        ],
      ),
    );
  }

  Widget _buildTimelineCard(BuildContext context, Order order) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E9E6)),
      ),
      child: order.status == OrderStatus.cancelled
          ? Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.cancel_outlined,
                    color: AppColors.error,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Order Cancelled',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppColors.error,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'This order has been cancelled and is no longer active.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : _buildOrderTimeline(context, order),
    );
  }

  Widget _buildOrderTimeline(BuildContext context, Order order) {
    final steps = [
      {'title': 'Confirmed (Placed)', 'key': 'confirmed'},
      {'title': 'Dispatched', 'key': 'dispatched'},
      {'title': 'Delivered', 'key': 'delivered'},
    ];

    int currentIndex;
    if (order.status == OrderStatus.delivered) {
      currentIndex = 2;
    } else if (order.status == OrderStatus.dispatched) {
      currentIndex = 1;
    } else {
      currentIndex = 0;
    }

    return Column(
      children: List.generate(steps.length, (index) {
        final step = steps[index];
        final isCompleted = index <= currentIndex;
        final isCurrent = index == currentIndex;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isCompleted ? AppColors.primary : Colors.grey.shade300,
                    shape: BoxShape.circle,
                  ),
                  child: isCompleted
                      ? const Icon(Icons.check, color: Colors.white, size: 15)
                      : null,
                ),
                if (index < steps.length - 1)
                  Container(
                    width: 2,
                    height: 36,
                    color: isCompleted && !isCurrent
                        ? AppColors.primary
                        : Colors.grey.shade300,
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step['title'] as String,
                      style: TextStyle(
                        fontWeight: isCurrent || isCompleted
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: isCompleted
                            ? AppColors.textPrimary
                            : Colors.grey.shade500,
                      ),
                    ),
                    if (isCurrent)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          order.status == OrderStatus.confirmed
                              ? 'Escrow locked. Ready for dispatch by farmer.'
                              : order.status == OrderStatus.dispatched
                                  ? 'On the way to the delivery destination.'
                                  : 'Successfully delivered and completed.',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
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

  Widget _buildPaymentSummaryCard(
    BuildContext context,
    Order order,
    NumberFormat format,
  ) {
    final qtyText = order.quantity % 1 == 0
        ? order.quantity.toInt().toString()
        : order.quantity.toStringAsFixed(2);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E9E6)),
      ),
      child: Column(
        children: [
          _buildSummaryRow(
            'Unit Price × Quantity',
            '${format.format(order.finalPrice)} × $qtyText ${order.unitLabel}',
          ),
          const SizedBox(height: 8),
          _buildSummaryRow('Subtotal', format.format(order.finalPrice)),
          const SizedBox(height: 8),
          _buildSummaryRow(
            'Platform Commission',
            format.format(order.commission),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: Color(0xFFEDF0ED)),
          ),
          _buildSummaryRow(
            'Total Amount',
            format.format(order.effectiveTotal),
            isBold: true,
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            color: isBold ? AppColors.textPrimary : Colors.grey.shade600,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            fontSize: isBold ? 16.5 : 14,
            color: isBold ? AppColors.primary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildOrderActionsCard(
    BuildContext context,
    Order order,
    bool isActionLoading, {
    bool isSellerOrFarmer = false,
    bool isAdmin = false,
    bool isUnauthenticated = false,
  }) {
    final orderProvider = context.read<OrderProvider>();
    final authProvider = context.read<AuthProvider>();
    final actorUserId = authProvider.currentUser?.id;
    final canDispatch = order.status == OrderStatus.confirmed &&
        (isSellerOrFarmer || isUnauthenticated);
    final canDeliver = order.status == OrderStatus.dispatched &&
        (isSellerOrFarmer || isAdmin || isUnauthenticated);
    final canCancel = order.status == OrderStatus.confirmed &&
        (!isSellerOrFarmer || isAdmin || isUnauthenticated);
    final canReject = order.status == OrderStatus.confirmed &&
        (isSellerOrFarmer || isAdmin);
    final canDispute = (order.status == OrderStatus.confirmed ||
            order.status == OrderStatus.dispatched) &&
        order.rawStatus.toLowerCase() != 'disputed';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E9E6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canDispatch)
            ElevatedButton.icon(
              onPressed: isActionLoading
                  ? null
                  : () => _confirmAndRunAction(
                        title: 'Mark as Dispatched',
                        message:
                            'Confirm that this order has been packed and handed over for delivery?',
                        confirmLabel: 'Mark Dispatched',
                        confirmColor: AppColors.info,
                        successMessage: 'Order marked as dispatched.',
                        action: (token) => orderProvider.dispatchOrder(
                          orderId: order.id,
                          token: token,
                          authProvider: authProvider,
                        ),
                      ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.info,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: isActionLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.local_shipping_outlined),
              label: Text(
                isActionLoading ? 'Processing...' : 'Mark as Dispatched',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          if (canDeliver)
            ElevatedButton.icon(
              onPressed: isActionLoading
                  ? null
                  : () => _confirmAndRunAction(
                        title: 'Mark as Delivered',
                        message:
                            'Confirm that this order has arrived and been delivered?',
                        confirmLabel: 'Mark Delivered',
                        confirmColor: AppColors.primary,
                        successMessage: 'Order marked as delivered.',
                        action: (token) => orderProvider.deliverOrder(
                          orderId: order.id,
                          actorUserId: actorUserId,
                          token: token,
                          authProvider: authProvider,
                        ),
                      ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: isActionLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline_rounded),
              label: Text(
                isActionLoading ? 'Processing...' : 'Mark as Delivered',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          if (!canDispatch && !canDeliver) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF00897B).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFF00897B).withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: Color(0xFF00897B),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      order.status == OrderStatus.confirmed
                          ? 'Order is confirmed with escrow locked. Waiting for farmer dispatch.'
                          : 'Order is dispatched and in transit. Waiting for delivery confirmation.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF00695C),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (canDispute) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: isActionLoading
                  ? null
                  : () async {
                      final reasonController = TextEditingController();
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (dlgCtx) => AlertDialog(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          title: Text(
                            'Open Order Dispute',
                            style:
                                GoogleFonts.outfit(fontWeight: FontWeight.bold),
                          ),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Opening a dispute keeps the escrow payment locked until our admin team reviews and resolves the issue.',
                                style: TextStyle(fontSize: 13),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: reasonController,
                                maxLines: 3,
                                decoration: InputDecoration(
                                  labelText: 'Dispute Reason',
                                  hintText:
                                      'Describe quality, quantity, or delivery issue...',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dlgCtx, false),
                              child: const Text('Cancel'),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange.shade800,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => Navigator.pop(dlgCtx, true),
                              child: const Text('Submit Dispute'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !mounted) return;
                      final token = await _resolveToken();
                      if (!mounted) return;
                      try {
                        await orderProvider.disputeOrder(
                          orderId: order.id,
                          reason: reasonController.text.trim(),
                          actorUserId: actorUserId,
                          token: token,
                        );
                        if (!mounted) return;
                        orderProvider
                            .fetchOrderById(orderId: order.id, token: token)
                            .ignore();
                        orderProvider
                            .fetchWalletBalance(
                                token: token, authProvider: authProvider)
                            .ignore();
                        orderProvider.fetchEscrows(token: token).ignore();
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Dispute opened. Escrow funds are safely held pending review.',
                            ),
                            backgroundColor: Colors.orange,
                          ),
                        );
                      } catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text(
                              e.toString().replaceFirst('Exception: ', ''),
                            ),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    },
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.orange.shade800,
                side: BorderSide(color: Colors.orange.shade400),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.report_problem_outlined, size: 19),
              label: Text(
                'Open Dispute',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                ),
              ),
            ),
          ],
          if (canReject) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: isActionLoading
                  ? null
                  : () => _confirmAndRunAction(
                        title: 'Reject Order',
                        message:
                            'Are you sure you want to reject this order? Buyer escrow funds will be refunded.',
                        confirmLabel: 'Reject Order',
                        confirmColor: AppColors.error,
                        successMessage: 'Order rejected.',
                        action: (token) => orderProvider.rejectOrder(
                          orderId: order.id,
                          actorUserId: actorUserId,
                          token: token,
                          authProvider: authProvider,
                        ),
                      ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: BorderSide(color: AppColors.error.withValues(alpha: 0.45)),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.block_outlined, size: 19),
              label: Text(
                'Reject Order',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                ),
              ),
            ),
          ],
          if (canCancel) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: isActionLoading
                  ? null
                  : () => _confirmAndRunAction(
                        title: 'Cancel Order',
                        message:
                            'Are you sure you want to cancel this order? This action cannot be undone.',
                        confirmLabel: 'Cancel Order',
                        confirmColor: AppColors.error,
                        successMessage: 'Order cancelled.',
                        action: (token) => orderProvider.cancelOrder(
                          orderId: order.id,
                          actorUserId: actorUserId,
                          token: token,
                          authProvider: authProvider,
                        ),
                      ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: BorderSide(color: AppColors.error.withValues(alpha: 0.45)),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.cancel_outlined, size: 19),
              label: Text(
                'Cancel Order',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TimestampTile extends StatelessWidget {
  final String label;
  final String value;

  const _TimestampTile({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade500,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
