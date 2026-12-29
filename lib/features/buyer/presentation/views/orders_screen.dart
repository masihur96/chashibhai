import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/app_shimmer.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../features/order/presentation/views/order_details_screen.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../auth/presentation/widgets/auth_dialog.dart';
import '../../../wallet/data/datasources/wallet_remote_data_source.dart';
import '../../../wallet/presentation/state/order_provider.dart';

class OrdersScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const OrdersScreen({super.key, this.onOpenDrawer});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isFilterExpanded = false;

  static const Map<String, String> _statusFilters = {
    'all': 'All',
    'pending': 'Pending',
    'dispatched': 'Dispatched',
    'delivered': 'Delivered',
    'cancelled': 'Cancelled',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrders());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  Future<void> _loadOrders({
    String? status,
    int page = 1,
    bool append = false,
  }) async {
    if (!mounted) return;
    final token = await _resolveToken();
    if (!mounted) return;
    await context.read<OrderProvider>().fetchMyOrders(
          status: status,
          page: page,
          limit: 10,
          append: append,
          token: token,
        );
  }

  List<Order> _filterLocally(List<Order> orders) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return orders;
    return orders.where((order) {
      final productName = (order.product?.productName ?? '').toLowerCase();
      final buyerName = (order.buyer?.name ?? '').toLowerCase();
      final farmerName = (order.farmer?.name ?? '').toLowerCase();
      final farmerDistrict = (order.farmer?.district ?? '').toLowerCase();
      final buyerDistrict = (order.buyer?.district ?? '').toLowerCase();
      final status = order.rawStatus.toLowerCase();
      return order.id.toLowerCase().contains(q) ||
          productName.contains(q) ||
          buyerName.contains(q) ||
          farmerName.contains(q) ||
          farmerDistrict.contains(q) ||
          buyerDistrict.contains(q) ||
          status.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().currentUser;
    final orderProvider = context.watch<OrderProvider>();
    final allOrders = orderProvider.orders;
    final filteredOrders = _filterLocally(allOrders);
    final isLoading = orderProvider.isOrdersLoading;
    final error = orderProvider.ordersError;
    final selectedStatus = orderProvider.selectedOrderStatus;
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 2);
    final hasActiveFilter =
        selectedStatus != 'all' || _searchQuery.trim().isNotEmpty;
    final showGuestSignIn = currentUser == null &&
        allOrders.isEmpty &&
        !isLoading &&
        !hasActiveFilter;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(
        leading: widget.onOpenDrawer != null
            ? IconButton(
                icon: const Icon(Icons.menu_rounded, color: Colors.white),
                tooltip: 'Menu',
                onPressed: widget.onOpenDrawer,
              )
            : null,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'My Orders',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            if (orderProvider.ordersTotal > 0 && !showGuestSignIn)
              Text(
                '${orderProvider.ordersTotal} ${orderProvider.ordersTotal == 1 ? 'order' : 'orders'} synced',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Colors.white.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w400,
                ),
              ),
          ],
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (!showGuestSignIn)
            IconButton(
              tooltip: 'Refresh Orders',
              onPressed: isLoading ? null : () => _loadOrders(page: 1),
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
      body: showGuestSignIn
          ? _buildGuestSignInView(context)
          : Column(
              children: [
                _buildSearchAndFilters(selectedStatus, isLoading),
                if (error != null) _buildErrorBanner(error, currentUser == null),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => _loadOrders(page: 1),
                    color: AppColors.primary,
                    child: _buildBody(
                      context: context,
                      orders: filteredOrders,
                      allOrders: allOrders,
                      isLoading: isLoading,
                      error: error,
                      selectedStatus: selectedStatus,
                      orderProvider: orderProvider,
                      currencyFormat: currencyFormat,
                      currentUserId: currentUser?.id,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildGuestSignInView(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE5E9E6)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  size: 32,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Sign in to view your orders',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Track your direct purchases, accepted negotiations, and delivery updates in one place.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFEDF0ED)),
                ),
                child: const Column(
                  children: [
                    _GuestFeatureRow(
                      icon: Icons.local_shipping_outlined,
                      text: 'Real-time dispatch & delivery tracking',
                    ),
                    SizedBox(height: 10),
                    _GuestFeatureRow(
                      icon: Icons.description_outlined,
                      text: 'Digital invoices & payment breakdown',
                    ),
                    SizedBox(height: 10),
                    _GuestFeatureRow(
                      icon: Icons.star_outline_rounded,
                      text: 'Rate farmers and buyers after delivery',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final loggedIn = await AuthDialog.show(context);
                    if (loggedIn && mounted) {
                      _loadOrders(page: 1);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.login_rounded, size: 19),
                  label: Text(
                    'Sign In / Register',
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchAndFilters(String selectedStatus, bool isLoading) {
    final hasStatusFilter = selectedStatus != 'all';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search product, order ID, buyer, farmer, district...',
                    hintStyle: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: 13.5,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: Colors.grey.shade600,
                      size: 20,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF4F6F8),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _buildFilterToggleButton(hasStatusFilter ? 1 : 0),
            ],
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity, height: 0),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Status',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (hasStatusFilter)
                        TextButton(
                          onPressed: isLoading
                              ? null
                              : () => _loadOrders(status: 'all', page: 1),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'Clear',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      scrollDirection: Axis.horizontal,
                      itemCount: _statusFilters.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final entry = _statusFilters.entries.elementAt(index);
                        final isSelected = selectedStatus == entry.key;
                        return FilterChip(
                          label: Text(entry.value),
                          selected: isSelected,
                          onSelected: isLoading
                              ? null
                              : (_) => _loadOrders(status: entry.key, page: 1),
                          selectedColor:
                              AppColors.primary.withValues(alpha: 0.14),
                          checkmarkColor: AppColors.primary,
                          backgroundColor: const Color(0xFFF4F6F8),
                          side: BorderSide(
                            color: isSelected
                                ? AppColors.primary.withValues(alpha: 0.45)
                                : Colors.transparent,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? AppColors.primaryDark
                                : Colors.grey.shade700,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            crossFadeState: _isFilterExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 220),
            sizeCurve: Curves.easeOutCubic,
          ),
        ],
      ),
    );
  }

  Widget _buildFilterToggleButton(int activeCount) {
    final highlighted = _isFilterExpanded || activeCount > 0;

    return Tooltip(
      message: _isFilterExpanded ? 'Hide Filters' : 'Show Filters',
      child: Material(
        color: highlighted ? AppColors.primary : const Color(0xFFF4F6F8),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: () => setState(() => _isFilterExpanded = !_isFilterExpanded),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: highlighted ? AppColors.primary : Colors.grey.shade300,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  _isFilterExpanded
                      ? Icons.filter_list_off_rounded
                      : Icons.tune_rounded,
                  size: 21,
                  color: highlighted ? Colors.white : AppColors.textPrimary,
                ),
                if (!_isFilterExpanded && activeCount > 0)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Text(
                        '$activeCount',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String error, bool showLoginAction) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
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
          if (showLoginAction)
            TextButton(
              onPressed: () async {
                final loggedIn = await AuthDialog.show(context);
                if (loggedIn && mounted) {
                  _loadOrders(page: 1);
                }
              },
              child: const Text('Login'),
            ),
          TextButton(
            onPressed: () => _loadOrders(page: 1),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required List<Order> orders,
    required List<Order> allOrders,
    required bool isLoading,
    required String? error,
    required String selectedStatus,
    required OrderProvider orderProvider,
    required NumberFormat currencyFormat,
    required String? currentUserId,
  }) {
    if (isLoading && allOrders.isEmpty) {
      return const OrderListShimmer(itemCount: 4);
    }

    if (orders.isEmpty) {
      final hasFilter = selectedStatus != 'all' || _searchQuery.trim().isNotEmpty;
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 48),
          EmptyStateWidget(
            icon: hasFilter
                ? Icons.filter_list_off_rounded
                : Icons.shopping_bag_outlined,
            title: hasFilter ? 'No Matching Orders' : 'No Orders Found',
            subtitle: hasFilter
                ? 'Try clearing your search or switching the status filter to see more orders.'
                : 'You have no orders yet. Once a bid or negotiation converts into an order, it will appear here.',
            action: hasFilter
                ? OutlinedButton.icon(
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                      _loadOrders(status: 'all', page: 1);
                    },
                    icon: const Icon(Icons.clear_all_rounded, size: 18),
                    label: const Text('Reset Filters'),
                  )
                : ElevatedButton.icon(
                    onPressed: () => _loadOrders(page: 1),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Refresh'),
                  ),
          ),
        ],
      );
    }

    final totalValue = orders.fold<double>(
      0.0,
      (sum, o) => sum + o.effectiveTotal,
    );
    final activeCount = orders
        .where(
          (o) =>
              o.status == OrderStatus.pending ||
              o.status == OrderStatus.dispatched,
        )
        .length;

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      itemCount: orders.length + 2, // summary header + pagination footer
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _buildSummaryCard(
              totalOrders: orderProvider.ordersTotal > 0 && _searchQuery.isEmpty
                  ? orderProvider.ordersTotal
                  : orders.length,
              totalValue: currencyFormat.format(totalValue),
              activeCount: activeCount,
            ),
          );
        }

        if (index == orders.length + 1) {
          return _buildPaginationFooter(orderProvider, isLoading, orders.length);
        }

        final order = orders[index - 1];
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _OrderCardItem(
            order: order,
            currencyFormat: currencyFormat,
            currentUserId: currentUserId,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OrderDetailsScreen(order: order),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildSummaryCard({
    required int totalOrders,
    required String totalValue,
    required int activeCount,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2E7D32), Color(0xFF1B5E20)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _SummaryMetric(
              label: 'Orders',
              value: '$totalOrders',
              icon: Icons.receipt_long_rounded,
            ),
          ),
          _verticalDivider(),
          Expanded(
            flex: 2,
            child: _SummaryMetric(
              label: 'Order Volume',
              value: totalValue,
              icon: Icons.account_balance_wallet_outlined,
            ),
          ),
          _verticalDivider(),
          Expanded(
            child: _SummaryMetric(
              label: 'Active',
              value: '$activeCount',
              icon: Icons.local_shipping_outlined,
            ),
          ),
        ],
      ),
    );
  }

  Widget _verticalDivider() {
    return Container(
      width: 1,
      height: 34,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: Colors.white.withValues(alpha: 0.2),
    );
  }

  Widget _buildPaginationFooter(
    OrderProvider provider,
    bool isLoading,
    int visibleCount,
  ) {
    final total = provider.ordersTotal > 0 ? provider.ordersTotal : visibleCount;
    return Column(
      children: [
        if (provider.hasMoreOrders)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 10),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: isLoading
                    ? null
                    : () => _loadOrders(
                          page: provider.ordersPage + 1,
                          append: true,
                        ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary.withValues(alpha: 0.4)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: isLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.expand_more_rounded),
                label: Text(isLoading ? 'Loading...' : 'Load More Orders'),
              ),
            ),
          ),
        Text(
          'Showing $visibleCount of $total • Page ${provider.ordersPage} of ${provider.ordersTotalPages}',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.85)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _GuestFeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _GuestFeatureRow({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _OrderCardItem extends StatelessWidget {
  final Order order;
  final NumberFormat currencyFormat;
  final String? currentUserId;
  final VoidCallback onTap;

  const _OrderCardItem({
    required this.order,
    required this.currencyFormat,
    required this.currentUserId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final shortId = order.id.length > 8
        ? order.id.substring(0, 8).toUpperCase()
        : order.id.toUpperCase();
    final productName = order.product?.productName.isNotEmpty == true
        ? order.product!.productName
        : 'Order #$shortId';
    final qtyText = order.quantity % 1 == 0
        ? order.quantity.toInt().toString()
        : order.quantity.toStringAsFixed(2);
    final createdText = order.createdAt != null
        ? DateFormat('dd MMM yyyy • hh:mm a').format(order.createdAt!.toLocal())
        : null;

    final isBuyer = currentUserId != null && currentUserId == order.buyerId;
    final isFarmer = currentUserId != null && currentUserId == order.farmerId;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E9E6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Header: Order ID + Date + Status badge
                Row(
                  children: [
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: order.id));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Copied Order ID #$shortId'),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F6F8),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '#$shortId',
                              style: GoogleFonts.outfit(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.copy_rounded,
                              size: 12,
                              color: Colors.grey.shade500,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: createdText != null
                          ? Text(
                              createdText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.grey.shade600,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    const SizedBox(width: 8),
                    _OrderStatusBadge(order: order),
                  ],
                ),
                const SizedBox(height: 14),

                // 2. Product image + title + quantity/commission + total price
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ProductImageView(
                      imageUrl: order.product?.imageUrl ?? '',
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
                            productName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _MetaChip(
                                icon: Icons.scale_outlined,
                                label: '$qtyText ${order.unitLabel}',
                              ),
                              _MetaChip(
                                icon: Icons.sell_outlined,
                                label:
                                    '${currencyFormat.format(order.finalPrice)}/${order.unitLabel}',
                              ),
                              if (order.commission > 0)
                                _MetaChip(
                                  icon: Icons.percent_rounded,
                                  label:
                                      'Fee ${currencyFormat.format(order.commission)}',
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Total',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          currencyFormat.format(order.effectiveTotal),
                          style: GoogleFonts.outfit(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                // 3. Farmer & Buyer details
                if (order.farmer != null || order.buyer != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAF8),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFEBF0EB)),
                    ),
                    child: Column(
                      children: [
                        if (order.farmer != null)
                          _ParticipantRow(
                            roleLabel: isFarmer ? 'Farmer (You)' : 'Farmer',
                            participant: order.farmer!,
                            accentColor: AppColors.primary,
                          ),
                        if (order.farmer != null && order.buyer != null)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Divider(height: 1, color: Color(0xFFE6EBE6)),
                          ),
                        if (order.buyer != null)
                          _ParticipantRow(
                            roleLabel: isBuyer ? 'Buyer (You)' : 'Buyer',
                            participant: order.buyer!,
                            accentColor: AppColors.info,
                          ),
                      ],
                    ),
                  ),
                ],

                // 4. Mini lifecycle progress + footer
                const SizedBox(height: 12),
                _MiniOrderProgress(order: order),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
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
                    Text(
                      'View Details & Invoice',
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 12,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6F8),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.grey.shade700),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: Colors.grey.shade800,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ParticipantRow extends StatelessWidget {
  final String roleLabel;
  final OrderParticipantInfo participant;
  final Color accentColor;

  const _ParticipantRow({
    required this.roleLabel,
    required this.participant,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final initials = participant.name.isNotEmpty
        ? participant.name[0].toUpperCase()
        : 'U';
    final hasAvatar =
        participant.avatarUrl != null && participant.avatarUrl!.isNotEmpty;

    return Row(
      children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: accentColor.withValues(alpha: 0.14),
          backgroundImage:
              hasAvatar ? NetworkImage(participant.avatarUrl!) : null,
          child: hasAvatar
              ? null
              : Text(
                  initials,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                  ),
                ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    roleLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: accentColor,
                    ),
                  ),
                  if (participant.district != null) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.location_on_outlined,
                      size: 11,
                      color: Colors.grey.shade500,
                    ),
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(
                        participant.district!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              Text(
                participant.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        if (participant.phone != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.phone_outlined, size: 12, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(
                  participant.phone!,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _OrderStatusBadge extends StatelessWidget {
  final Order order;

  const _OrderStatusBadge({required this.order});

  @override
  Widget build(BuildContext context) {
    final lower = order.rawStatus.toLowerCase();
    Color color;
    IconData icon;

    if (lower == 'confirmed') {
      color = const Color(0xFF00897B);
      icon = Icons.verified_outlined;
    } else {
      switch (order.status) {
        case OrderStatus.pending:
          color = AppColors.warning;
          icon = Icons.schedule_rounded;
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
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            order.displayStatus.toUpperCase(),
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniOrderProgress extends StatelessWidget {
  final Order order;

  const _MiniOrderProgress({required this.order});

  @override
  Widget build(BuildContext context) {
    if (order.status == OrderStatus.cancelled) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          children: [
            Icon(Icons.info_outline_rounded, size: 14, color: AppColors.error),
            SizedBox(width: 6),
            Text(
              'This order was cancelled',
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    final int stepIndex;
    switch (order.status) {
      case OrderStatus.pending:
        stepIndex = 0;
        break;
      case OrderStatus.dispatched:
        stepIndex = 1;
        break;
      case OrderStatus.delivered:
        stepIndex = 2;
        break;
      case OrderStatus.cancelled:
        stepIndex = 0;
        break;
    }

    final firstStepLabel =
        order.rawStatus.toLowerCase() == 'confirmed' ? 'Confirmed' : 'Placed';
    final labels = [firstStepLabel, 'Dispatched', 'Delivered'];

    return Row(
      children: List.generate(labels.length, (i) {
        final active = i <= stepIndex;
        return Expanded(
          child: Row(
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: active ? AppColors.primary : Colors.grey.shade300,
                  shape: BoxShape.circle,
                ),
                child: active
                    ? const Icon(Icons.check, size: 10, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 5),
              Text(
                labels[i],
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  color: active ? AppColors.textPrimary : Colors.grey.shade500,
                ),
              ),
              if (i < labels.length - 1)
                Expanded(
                  child: Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    color: i < stepIndex
                        ? AppColors.primary
                        : Colors.grey.shade300,
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }
}
