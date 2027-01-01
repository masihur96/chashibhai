import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/listing_countdown_badge.dart';
import '../../../../core/presentation/widgets/listing_metrics_chart_card.dart';
import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../../core/presentation/widgets/reviews_list_sheet.dart';
import '../../../../core/utils/auth_guard.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../services/notification_service.dart';
import '../../../account/presentation/state/review_provider.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../wallet/presentation/state/order_provider.dart';
import '../../../wallet/presentation/views/deposit_screen.dart';
import '../../../wallet/presentation/views/wallet_screen.dart';
import '../../data/datasources/buyer_remote_data_source.dart';
import '../../data/models/create_negotiation_request_model.dart';
import '../state/demand_provider.dart';
import '../state/negotiation_provider.dart';
import '../state/product_provider.dart';
import 'negotiation_details_screen.dart';

class ProductDetailsScreen extends StatefulWidget {
  final Product product;

  const ProductDetailsScreen({super.key, required this.product});

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen>
    with SingleTickerProviderStateMixin {
  bool _showAllBids = false;
  bool _showAllNegotiations = false;
  final Set<String> _acceptingNegotiationIds = <String>{};
  final Map<String, Negotiation> _undoneNegotiations = <String, Negotiation>{};
  int _selectedTradeTabIndex = 0;
  late final TabController _tradeTabController;
  Product? _fetchedProduct;

  Product get _product => _fetchedProduct ?? widget.product;

  /// Default bearer token from user curl specification
  static const String _defaultCurlToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIzOTVlMjQzOS0wOTlmLTQxZGEtYTczOS0wMTlmNWEwOGU1MDQiLCJwaG9uZSI6Ijg4MDE0MDcwNzAzMTEiLCJlbWFpbCI6IiIsInJvbGUiOiJidXllciIsImlhdCI6MTc5NTE1ODI5NSwiZXhwIjoxNzk1MTU5MTk1fQ.xJWsu_m_q470KTzWo_CajAUzig4lRpTw4sbhbF6gOMc';

  @override
  void initState() {
    super.initState();
    _tradeTabController = TabController(length: 2, vsync: this);
    _tradeTabController.addListener(() {
      if (!_tradeTabController.indexIsChanging &&
          _selectedTradeTabIndex != _tradeTabController.index) {
        setState(() {
          _selectedTradeTabIndex = _tradeTabController.index;
        });
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialData();
    });
  }

  @override
  void dispose() {
    _tradeTabController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ProductDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.product.id != widget.product.id) {
      _fetchedProduct = null;
    }
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _fetchProductDetails(),
      _fetchBids(),
      _fetchNegotiations(),
    ]);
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
      return _defaultCurlToken;
    }
    return token;
  }

  Future<String> _resolveNegotiationToken() async {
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
      return BuyerRemoteDataSourceImpl.defaultProductNegotiationsToken;
    }
    return token;
  }

  Future<void> _fetchProductDetails({bool force = false}) async {
    if (!mounted) return;
    if (!force &&
        _product.farmerName != null &&
        _product.farmerName!.isNotEmpty) {
      return;
    }

    ProductProvider? productProvider;
    try {
      productProvider = context.read<ProductProvider>();
    } catch (_) {
      return;
    }

    final token = await _resolveToken();
    if (!mounted) return;

    final updated = await productProvider.fetchProductById(
      id: _product.id,
      token: token,
    );
    if (!mounted || updated == null) return;
    setState(() {
      _fetchedProduct = updated;
    });
  }

  Future<void> _fetchBids({bool force = false}) async {
    if (!mounted) return;
    if (_product.tradeType == TradeType.negotiation) return;

    final token = await _resolveToken();

    if (!mounted) return;
    final demandProvider = context.read<DemandProvider>();
    try {
      await demandProvider.fetchProductBids(
        productId: _product.id,
        token: token,
      );
    } catch (_) {
      // Error captured in demandProvider.productBidsError
    }
  }

  Future<void> _fetchNegotiations() async {
    if (!mounted) return;
    if (_product.tradeType == TradeType.auction) return;

    NegotiationProvider? negotiationProvider;
    try {
      negotiationProvider = context.read<NegotiationProvider>();
    } catch (_) {
      return;
    }

    final token = await _resolveNegotiationToken();
    if (!mounted) return;

    try {
      await negotiationProvider.fetchProductNegotiations(
        productId: _product.id,
        token: token,
      );
    } catch (_) {
      // Error captured in negotiationProvider.productNegotiationsError
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      _fetchProductDetails(force: true),
      _fetchBids(force: true),
      _fetchNegotiations(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 0);
    final demandProvider = context.watch<DemandProvider>();
    final bids = demandProvider.getProductBids(_product.id);
    NegotiationProvider? negotiationProvider;
    try {
      negotiationProvider = context.watch<NegotiationProvider>();
    } catch (_) {
      negotiationProvider = null;
    }
    final negotiations =
        (negotiationProvider?.getProductNegotiations(_product.id) ??
                const <Negotiation>[])
            .map((n) => _undoneNegotiations[n.id] ?? n)
            .toList();

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refreshAll,
        color: const Color(0xFF2E7D32),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            _buildSliverAppBar(context),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildProductInfo(context, currencyFormat),
                    const SizedBox(height: 24),
                    _buildFarmerInfo(context),
                    const SizedBox(height: 24),
                    if (_product.tradeType == TradeType.both)
                      _buildBothTradeModeSection(
                        context,
                        bids: bids,
                        negotiations: negotiations,
                        currencyFormat: currencyFormat,
                        demandProvider: demandProvider,
                        negotiationProvider: negotiationProvider,
                      )
                    else ...[
                      if (_product.tradeType != TradeType.negotiation &&
                          bids.isNotEmpty)
                        _buildAuctionSection(
                          context,
                          bids,
                          currencyFormat,
                          demandProvider,
                        ),
                      if (_product.tradeType != TradeType.auction &&
                          negotiationProvider != null &&
                          negotiations.isNotEmpty)
                        _buildNegotiationsSection(
                          context,
                          negotiations,
                          currencyFormat,
                          negotiationProvider,
                        ),
                    ],
                    const SizedBox(height: 100), // Space for bottom action bar
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomSheet: _buildBottomActionBar(context, currencyFormat),
    );
  }

  Widget _buildSliverAppBar(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 300,
      pinned: true,
      backgroundColor: Colors.white,
      leading: CircleAvatar(
        backgroundColor: Colors.black26,
        child: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: _product.id,
              child: ProductImageView(
                imageUrl: _product.imageUrl,
                fit: BoxFit.cover,
              ),
            ),
            Positioned(
              bottom: 14,
              right: 14,
              child: ListingCountdownBadge(
                endTime: _product.endTime,
                isExpired: _product.status.toLowerCase() == 'expired',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductInfo(BuildContext context, NumberFormat currencyFormat) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                _product.productName,
                style: GoogleFonts.outfit(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (_product.grade != null &&
                _product.grade!.trim().isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF2E7D32).withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  'Grade ${_product.grade!.trim()}',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF2E7D32),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'In Stock',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        if (_product.gradeDescription != null &&
            _product.gradeDescription!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            _product.gradeDescription!.trim(),
            style: TextStyle(
              color: Colors.grey[700],
              fontSize: 14,
              height: 1.4,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(
              Icons.scale_rounded,
              size: 16,
              color: Color(0xFF2E7D32),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Total Stock: ${NumberFormat('#,##0.##').format(_product.quantity)} ${_product.unit} • available for immediate trade',
                style: TextStyle(
                  color: Colors.grey[700],
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF6F9F6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.green.shade100),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Base / Minimum Price',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${currencyFormat.format(_product.minimumPrice)} / ${_product.unit}',
                        style: GoogleFonts.outfit(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF2E7D32),
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Est. Total Value',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currencyFormat.format(
                          _product.minimumPrice * _product.quantity,
                        ),
                        style: GoogleFonts.outfit(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _infoChip(
                    Icons.category_outlined,
                    _product.category.isNotEmpty
                        ? _product.category
                        : 'General',
                  ),
                  _infoChip(
                    Icons.handshake_outlined,
                    _product.tradeType.toString().split('.').last.toUpperCase(),
                  ),
                  _infoChip(
                    Icons.schedule_outlined,
                    'Ends ${DateFormat('dd MMM').format(_product.endTime)}',
                  ),
                ],
              ),
              Builder(
                builder: (ctx) {
                  final auth = ctx.watch<AuthProvider>();
                  final estTotal = _product.minimumPrice * _product.quantity;
                  if (!auth.isAuthenticated || auth.walletBalance >= estTotal) {
                    return const SizedBox.shrink();
                  }
                  final shortfall = (estTotal - auth.walletBalance).clamp(
                    0.0,
                    double.infinity,
                  );
                  return Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => Navigator.push(
                        ctx,
                        MaterialPageRoute(
                          builder: (_) =>
                              DepositScreen(initialAmount: shortfall),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.orange.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 16,
                              color: Colors.orange.shade800,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Wallet balance (${currencyFormat.format(auth.walletBalance)}) is below Est. Total Value. Tap to recharge.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.orange.shade900,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 12,
                              color: Colors.orange.shade800,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ListingMetricsChartCard(
          startTime: _product.startTime,
          endTime: _product.endTime,
          currentQuantity: _product.quantity,
          unit: _product.unit,
          timelineTitle: 'Listing Timeline',
          quantityLabel: 'Current Stock',
          statusLabel: _product.quantity > 0 ? 'In Stock' : 'Out of Stock',
          isExpired: _product.status.toLowerCase() == 'expired',
        ),
        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 16),
        Text(
          'Product Description',
          style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Fresh ${_product.productName} (${_product.quantity.toStringAsFixed(0)} ${_product.unit}) listed under ${_product.category.isNotEmpty ? _product.category : 'General'} for direct B2B farm-to-buyer trade.',
          style: TextStyle(color: Colors.grey[700], height: 1.5),
        ),
      ],
    );
  }

  Widget _infoChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF2E7D32)),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildFarmerInfo(BuildContext context) {
    final reviewProvider = context.watch<ReviewProvider>();
    final farmerId = _product.farmerId;
    final reviewsCount = reviewProvider.getReviewsForUser(farmerId).length;
    final double? ratingValue = reviewsCount > 0
        ? reviewProvider.getAverageRating(farmerId)
        : _product.farmerRating;

    final farmerName = _product.farmerName;
    final displayName = (farmerName != null && farmerName.isNotEmpty)
        ? farmerName
        : (farmerId.isNotEmpty
              ? 'Verified Farmer (${farmerId.length > 8 ? farmerId.substring(0, 8) : farmerId})'
              : 'Verified Farmer');
    final avatarUrl = _product.farmerAvatarUrl;
    final district = _product.farmerDistrict;
    final phone = _product.farmerPhone;

    final String ratingSubtitle;
    if (reviewsCount > 0 && ratingValue != null) {
      ratingSubtitle =
          '${ratingValue.toStringAsFixed(1)} ($reviewsCount reviews)';
    } else if (ratingValue != null) {
      ratingSubtitle = ratingValue > 0
          ? '${ratingValue.toStringAsFixed(1)} • Farmer rating'
          : '${ratingValue.toStringAsFixed(1)} • No reviews yet';
    } else {
      ratingSubtitle = 'No reviews yet';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Farmer Information',
          style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Card.outlined(
          margin: EdgeInsets.zero,
          child: InkWell(
            onTap: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                builder: (context) => ReviewsListSheet(userId: farmerId),
              );
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF2E7D32).withValues(alpha: 0.25),
                        width: 1.5,
                      ),
                    ),
                    child: (avatarUrl != null && avatarUrl.isNotEmpty)
                        ? ProductImageView(
                            imageUrl: avatarUrl,
                            width: 52,
                            height: 52,
                            fit: BoxFit.cover,
                            borderRadius: BorderRadius.circular(26),
                            fallbackIcon: Icons.person,
                          )
                        : CircleAvatar(
                            radius: 25,
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.primary,
                            child: Icon(
                              Icons.person,
                              color: Theme.of(context).colorScheme.onPrimary,
                            ),
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            if (ratingValue != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.star_rounded,
                                      color: Colors.amber,
                                      size: 15,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      ratingValue.toStringAsFixed(1),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.amber.shade900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        if ((district != null && district.isNotEmpty) ||
                            (phone != null && phone.isNotEmpty)) ...[
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              if (district != null && district.isNotEmpty)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.location_on_outlined,
                                      size: 14,
                                      color: Colors.grey[600],
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      district,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ],
                                ),
                              if (phone != null && phone.isNotEmpty)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.phone_outlined,
                                      size: 14,
                                      color: Colors.grey[600],
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      phone,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Icon(
                              Icons.star,
                              color: Theme.of(context).colorScheme.secondary,
                              size: 15,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              ratingSubtitle,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, color: Colors.grey),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBothTradeModeSection(
    BuildContext context, {
    required List<Bid> bids,
    required List<Negotiation> negotiations,
    required NumberFormat currencyFormat,
    required DemandProvider demandProvider,
    required NegotiationProvider? negotiationProvider,
  }) {
    final highestBid = bids.isNotEmpty ? bids.first.amount : null;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Informative Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2E7D32).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.swap_horiz_rounded,
                    color: Color(0xFF2E7D32),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trading Options',
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      Text(
                        'Bid in live auction or negotiate directly with the farmer',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Segmented Pill TabBar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: TabBar(
                controller: _tradeTabController,
                onTap: (index) {
                  setState(() {
                    _selectedTradeTabIndex = index;
                  });
                },
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelColor: const Color(0xFF0F172A),
                unselectedLabelColor: Colors.grey.shade600,
                labelStyle: GoogleFonts.outfit(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: GoogleFonts.outfit(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
                tabs: [
                  Tab(
                    height: 40,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.gavel_rounded,
                          size: 16,
                          color: _selectedTradeTabIndex == 0
                              ? const Color(0xFF2E7D32)
                              : Colors.grey.shade600,
                        ),
                        const SizedBox(width: 6),
                        const Flexible(
                          child: Text(
                            'Auction',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _selectedTradeTabIndex == 0
                                ? const Color(0xFFE8F5E9)
                                : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${bids.length}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _selectedTradeTabIndex == 0
                                  ? const Color(0xFF2E7D32)
                                  : Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Tab(
                    height: 40,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.forum_outlined,
                          size: 16,
                          color: _selectedTradeTabIndex == 1
                              ? const Color(0xFF1565C0)
                              : Colors.grey.shade600,
                        ),
                        const SizedBox(width: 6),
                        const Flexible(
                          child: Text(
                            'Negotiation',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _selectedTradeTabIndex == 1
                                ? const Color(0xFFE3F2FD)
                                : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${negotiations.length}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _selectedTradeTabIndex == 1
                                  ? const Color(0xFF1565C0)
                                  : Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Active Tab Body
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _selectedTradeTabIndex == 0
                  ? KeyedSubtree(
                      key: const ValueKey('trade_tab_auction'),
                      child: bids.isNotEmpty
                          ? _buildAuctionSection(
                              context,
                              bids,
                              currencyFormat,
                              demandProvider,
                            )
                          : _buildEmptyAuctionTabContent(
                              context,
                              currencyFormat,
                              highestBid: highestBid,
                            ),
                    )
                  : KeyedSubtree(
                      key: const ValueKey('trade_tab_negotiation'),
                      child:
                          (negotiationProvider != null &&
                              negotiations.isNotEmpty)
                          ? _buildNegotiationsSection(
                              context,
                              negotiations,
                              currencyFormat,
                              negotiationProvider,
                            )
                          : _buildEmptyNegotiationTabContent(
                              context,
                              currencyFormat,
                            ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyAuctionTabContent(
    BuildContext context,
    NumberFormat currencyFormat, {
    double? highestBid,
  }) {
    final minPrice = highestBid ?? _product.minimumPrice;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.gavel_rounded,
                  color: Color(0xFF2E7D32),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No bids placed yet',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                        color: Colors.grey.shade900,
                      ),
                    ),
                    Text(
                      'Starting base price: ${currencyFormat.format(minPrice)} / ${_product.unit}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _showBidSheet(context),
              icon: const Icon(Icons.gavel_rounded, size: 17),
              label: const Text(
                'Place First Bid',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E7D32),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyNegotiationTabContent(
    BuildContext context,
    NumberFormat currencyFormat,
  ) {
    final activeNegotiation = _findActiveUserNegotiation(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F2FD),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.handshake_outlined,
                  color: Color(0xFF1565C0),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Direct Price Negotiation',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                        color: Colors.grey.shade900,
                      ),
                    ),
                    Text(
                      'Propose your own price per ${_product.unit} directly to the farmer',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: activeNegotiation != null
                  ? () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => NegotiationDetailsScreen(
                          negotiationId: activeNegotiation.id,
                          initialNegotiation: activeNegotiation,
                        ),
                      ),
                    ).then((_) => _fetchNegotiations())
                  : () => _showNegotiationSheet(context),
              icon: const Icon(Icons.forum_outlined, size: 17),
              label: Text(
                activeNegotiation != null
                    ? 'View Your Negotiation'
                    : 'Start Negotiation',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF1565C0),
                side: const BorderSide(color: Color(0xFF1565C0)),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuctionSection(
    BuildContext context,
    List<Bid> bids,
    NumberFormat currencyFormat,
    DemandProvider demandProvider,
  ) {
    final isAuctionLoading = demandProvider.isProductBidsLoading;
    final bidsError = demandProvider.productBidsError;
    final highestBid = bids.isNotEmpty ? bids.first : null;
    final currentPrice = highestBid != null
        ? highestBid.amount
        : widget.product.minimumPrice;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Live Auction Header with Countdown and Refresh
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  'Live Auction',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                if (isAuctionLoading)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF2E7D32),
                    ),
                  ),
              ],
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.timer_outlined,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Ends in 12h 30m',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Icons.refresh, size: 20),
                  tooltip: 'Refresh Auction Bids',
                  onPressed: isAuctionLoading
                      ? null
                      : () => _fetchBids(force: true),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Live Endpoint Indicator Chip
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: isAuctionLoading
                      ? Colors.amber
                      : const Color(0xFF2E7D32),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'GET /api/v1/bids/product/${widget.product.id}',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                isAuctionLoading
                    ? 'Syncing...'
                    : '${bids.length} ${bids.length == 1 ? 'bid' : 'bids'}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Error Banner if network failed and no cached bids exist
        if (bidsError != null && bids.isEmpty) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.error_outline, color: Colors.red.shade700, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    bidsError,
                    style: TextStyle(color: Colors.red.shade900, fontSize: 13),
                  ),
                ),
                TextButton(
                  onPressed: () => _fetchBids(force: true),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Loading state
        if (isAuctionLoading && bids.isEmpty)
          Container(
            height: 120,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Color(0xFF2E7D32),
                ),
                const SizedBox(height: 12),
                Text(
                  'Loading live auction list...',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
              ],
            ),
          )
        // Empty State
        else if (bids.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: Colors.green.shade50,
                  child: Icon(
                    Icons.gavel_rounded,
                    color: Colors.green.shade700,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'No Bids Placed Yet',
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Base price starts at ${currencyFormat.format(widget.product.minimumPrice)}. Be the first buyer to place a bid!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => _showBidSheet(context),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Place Opening Bid'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF2E7D32),
                    side: const BorderSide(color: Color(0xFF2E7D32)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          )
        // Active Bids List
        else ...[
          // Auction Highlights Bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF2E7D32).withValues(alpha: 0.08),
                  Colors.green.shade50,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HIGHEST BID',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Colors.green.shade800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      currencyFormat.format(currentPrice),
                      style: GoogleFonts.outfit(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF2E7D32),
                      ),
                    ),
                  ],
                ),
                Container(height: 40, width: 1, color: Colors.green.shade200),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'STARTING PRICE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      currencyFormat.format(widget.product.minimumPrice),
                      style: GoogleFonts.outfit(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ],
                ),
                Container(height: 40, width: 1, color: Colors.green.shade200),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TOTAL BIDS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${bids.length}',
                      style: GoogleFonts.outfit(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Leaderboard Title & Count
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Auction Leaderboard',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade800,
                ),
              ),
              Text(
                'Ranked by Offer',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Render Bid Cards
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _showAllBids
                ? bids.length
                : (bids.length > 3 ? 3 : bids.length),
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final bid = bids[index];
              final isTopBid = index == 0;
              final isSecond = index == 1;
              final isThird = index == 2;

              final bidderTitle =
                  bid.bidderName != null && bid.bidderName!.isNotEmpty
                  ? bid.bidderName!
                  : _formatBuyerLabel(bid.buyerId);

              return Container(
                decoration: BoxDecoration(
                  color: isTopBid
                      ? Colors.green.shade50.withValues(alpha: 0.5)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isTopBid
                        ? Colors.green.shade300
                        : Colors.grey.shade200,
                    width: isTopBid ? 1.5 : 1.0,
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: isTopBid
                        ? const Color(0xFFFFD700)
                        : (isSecond
                              ? const Color(0xFFC0C0C0)
                              : (isThird
                                    ? const Color(0xFFCD7F32)
                                    : Colors.grey.shade200)),
                    child: Text(
                      isTopBid ? '👑' : '#${index + 1}',
                      style: TextStyle(
                        fontSize: isTopBid ? 14 : 12,
                        fontWeight: FontWeight.bold,
                        color: isTopBid || isSecond || isThird
                            ? Colors.black87
                            : Colors.grey.shade800,
                      ),
                    ),
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          bidderTitle,
                          style: TextStyle(
                            fontWeight: isTopBid
                                ? FontWeight.bold
                                : FontWeight.w600,
                            fontSize: 14,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isTopBid) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2E7D32),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'HIGHEST',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    _formatBidTime(bid.createdAt),
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                  ),
                  trailing: Text(
                    currencyFormat.format(bid.amount),
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isTopBid
                          ? const Color(0xFF2E7D32)
                          : Colors.grey.shade800,
                    ),
                  ),
                ),
              );
            },
          ),

          // View More / View Less Toggle Button
          if (bids.length > 3) ...[
            const SizedBox(height: 8),
            Center(
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _showAllBids = !_showAllBids;
                  });
                },
                icon: Icon(
                  _showAllBids
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: const Color(0xFF2E7D32),
                ),
                label: Text(
                  _showAllBids
                      ? 'Show Top 3 Bids'
                      : 'Show All ${bids.length} Bids',
                  style: const TextStyle(
                    color: Color(0xFF2E7D32),
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildNegotiationsSection(
    BuildContext context,
    List<Negotiation> negotiations,
    NumberFormat currencyFormat,
    NegotiationProvider negotiationProvider,
  ) {
    final isLoading = negotiationProvider.isProductNegotiationsLoading;
    final error = negotiationProvider.productNegotiationsError;
    final visibleCount = _showAllNegotiations
        ? negotiations.length
        : (negotiations.length > 3 ? 3 : negotiations.length);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF1565C0).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.forum_outlined,
                color: Color(0xFF1565C0),
                size: 20,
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
                        'Negotiations',
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1565C0).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${negotiations.length}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1565C0),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Active offer threads for this product',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Refresh Negotiations',
              onPressed: isLoading ? null : _fetchNegotiations,
              icon: isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (error != null && negotiations.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Colors.red.shade900,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _fetchNegotiations,
                  child: const Text('Retry'),
                ),
              ],
            ),
          )
        else if (isLoading && negotiations.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: const Column(
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
                SizedBox(height: 10),
                Text(
                  'Loading negotiations...',
                  style: TextStyle(fontSize: 13, color: Colors.black54),
                ),
              ],
            ),
          )
        else if (negotiations.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: Colors.grey.shade500,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'No negotiations yet. Tap "Negotiate" below to propose a direct price.',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                  ),
                ),
              ],
            ),
          )
        else ...[
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: visibleCount,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final neg = negotiations[index];
              return _buildNegotiationCard(context, neg, currencyFormat);
            },
          ),
          if (negotiations.length > 3) ...[
            const SizedBox(height: 8),
            Center(
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _showAllNegotiations = !_showAllNegotiations;
                  });
                },
                icon: Icon(
                  _showAllNegotiations
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: const Color(0xFF1565C0),
                ),
                label: Text(
                  _showAllNegotiations
                      ? 'Show Top 3 Negotiations'
                      : 'Show All ${negotiations.length} Negotiations',
                  style: const TextStyle(
                    color: Color(0xFF1565C0),
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildNegotiationCard(
    BuildContext context,
    Negotiation neg,
    NumberFormat currencyFormat,
  ) {
    final entries = _resolveNegotiationEntries(neg);
    final root = entries.first;
    final replies = entries.length > 1
        ? entries.sublist(1)
        : const <_BuyerThreadComment>[];
    final canRespond =
        neg.status == NegotiationStatus.pending ||
        neg.status == NegotiationStatus.countered;
    final statusColor = switch (neg.status) {
      NegotiationStatus.accepted => const Color(0xFF2E7D32),
      NegotiationStatus.rejected => const Color(0xFFE53935),
      NegotiationStatus.countered => const Color(0xFF1565C0),
      NegotiationStatus.pending => const Color(0xFFEF6C00),
    };
    final statusLabel = neg.status.name.toUpperCase();

    final authProvider = context.watch<AuthProvider>();
    final isViewerFarmer =
        authProvider.userRole == UserRole.farmer ||
        (authProvider.currentUser?.id != null &&
            authProvider.currentUser!.id == _product.farmerId);

    Widget? buildItemActions(_BuyerThreadComment comment) {
      if (!canRespond) return null;
      final showForSeller = isViewerFarmer && !comment.isFarmer;
      final showForBuyer = !isViewerFarmer && comment.isFarmer;
      if (!showForSeller && !showForBuyer) return null;
      final isAccepting = _acceptingNegotiationIds.contains(neg.id);

      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _buildNegotiationActionChip(
              icon: Icons.check_circle_outline_rounded,
              label: isAccepting ? 'Accepting...' : 'Accept',
              color: const Color(0xFF2E7D32),
              isLoading: isAccepting,
              onTap: isAccepting
                  ? null
                  : () => _handleAcceptNegotiation(context, neg),
            ),
            _buildNegotiationActionChip(
              icon: Icons.close_rounded,
              label: 'Decline',
              color: const Color(0xFFE53935),
              onTap: isAccepting
                  ? null
                  : () => _handleRejectNegotiation(context, neg),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Root Comment
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildNegotiationAvatar(
                avatarUrl: root.avatarUrl,
                name: root.authorName,
                accentColor: root.isFarmer
                    ? const Color(0xFF2E7D32)
                    : const Color(0xFF1565C0),
                roleIcon: root.isFarmer
                    ? Icons.agriculture_rounded
                    : Icons.shopping_bag_outlined,
                radius: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildNegotiationCommentBubble(
                  authorName: root.authorName,
                  roleLabel: root.isFarmer ? 'Farmer' : 'Buyer',
                  roleIcon: root.isFarmer
                      ? Icons.agriculture_rounded
                      : Icons.shopping_bag_outlined,
                  roleColor: root.isFarmer
                      ? const Color(0xFF2E7D32)
                      : const Color(0xFF1565C0),
                  statusLabel: statusLabel,
                  statusColor: statusColor,
                  timestamp: root.createdAt,
                  priceText:
                      '${currencyFormat.format(root.amount)}/${_product.unit}',
                  quantityText: root.quantity != null && root.quantity! > 0
                      ? '${_formatQuantity(root.quantity!)} ${_product.unit}'
                      : null,
                  totalAmountText: root.quantity != null && root.quantity! > 0
                      ? currencyFormat.format(root.amount * root.quantity!)
                      : null,
                  note: root.note,
                  isRoot: true,
                  bubbleColor: const Color(0xFFF8FAFC),
                  footer: replies.isEmpty ? buildItemActions(root) : null,
                ),
              ),
            ],
          ),

          // Nested Replies with left thread rail
          if (replies.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              margin: const EdgeInsets.only(left: 20),
              padding: const EdgeInsets.only(left: 12),
              decoration: const BoxDecoration(
                border: Border(
                  left: BorderSide(color: Color(0xFFCBD5E1), width: 2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(replies.length, (rIdx) {
                  final reply = replies[rIdx];
                  final isLast = rIdx == replies.length - 1;
                  return Padding(
                    padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildNegotiationAvatar(
                          avatarUrl: reply.avatarUrl,
                          name: reply.authorName,
                          accentColor: reply.isFarmer
                              ? const Color(0xFF2E7D32)
                              : const Color(0xFF1565C0),
                          roleIcon: reply.isFarmer
                              ? Icons.agriculture_rounded
                              : Icons.shopping_bag_outlined,
                          radius: 15,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildNegotiationCommentBubble(
                            authorName: reply.authorName,
                            roleLabel: reply.isFarmer ? 'Farmer' : 'Buyer',
                            roleIcon: reply.isFarmer
                                ? Icons.agriculture_rounded
                                : Icons.shopping_bag_outlined,
                            roleColor: reply.isFarmer
                                ? const Color(0xFF2E7D32)
                                : const Color(0xFF1565C0),
                            timestamp: reply.createdAt,
                            priceText:
                                '${currencyFormat.format(reply.amount)}/${_product.unit}',
                            quantityText:
                                reply.quantity != null && reply.quantity! > 0
                                ? '${_formatQuantity(reply.quantity!)} ${_product.unit}'
                                : null,
                            totalAmountText:
                                reply.quantity != null && reply.quantity! > 0
                                ? currencyFormat.format(
                                    reply.amount * reply.quantity!,
                                  )
                                : null,
                            note: reply.note,
                            isRoot: false,
                            bubbleColor: reply.isFarmer
                                ? const Color(0xFFF3FAF4)
                                : const Color(0xFFF3F7FE),
                            footer: isLast ? buildItemActions(reply) : null,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ],

          if (canRespond) ...[
            const SizedBox(height: 12),
            _buildNegotiationActionChip(
              icon: Icons.reply_rounded,
              label: 'Reply',
              color: const Color(0xFF1565C0),
              onTap: () => _showCounterOfferSheet(context, neg),
            ),
          ],
        ],
      ),
    );
  }

  List<_BuyerThreadComment> _resolveNegotiationEntries(Negotiation neg) {
    final buyerName = (neg.buyerName != null && neg.buyerName!.isNotEmpty)
        ? neg.buyerName!
        : _formatBuyerLabel(neg.buyerId);
    final farmerName = (neg.farmerName != null && neg.farmerName!.isNotEmpty)
        ? neg.farmerName!
        : ((_product.farmerName != null && _product.farmerName!.isNotEmpty)
              ? _product.farmerName!
              : 'Farmer');

    if (neg.offers.isNotEmpty) {
      final sorted = List<NegotiationOffer>.from(neg.offers)
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return sorted.map((offer) {
        final isFarmer =
            (neg.farmerId.isNotEmpty && offer.senderId == neg.farmerId) ||
            offer.senderRole?.toLowerCase() == 'farmer';
        return _BuyerThreadComment(
          authorName: offer.senderName?.isNotEmpty == true
              ? offer.senderName!
              : (isFarmer ? farmerName : buyerName),
          avatarUrl: offer.senderAvatar?.isNotEmpty == true
              ? offer.senderAvatar
              : (isFarmer
                    ? (neg.farmerAvatarUrl ?? _product.farmerAvatarUrl)
                    : neg.buyerAvatarUrl),
          isFarmer: isFarmer,
          amount: offer.amount,
          quantity: offer.quantity ?? neg.quantity,
          note: offer.note,
          createdAt: offer.createdAt,
        );
      }).toList();
    }

    final initialAmount = neg.offerPrice ?? neg.initialAmount ?? 0.0;
    return [
      _BuyerThreadComment(
        authorName: buyerName,
        avatarUrl: neg.buyerAvatarUrl,
        isFarmer: false,
        amount: initialAmount,
        quantity: neg.quantity,
        note: neg.message,
        createdAt: neg.createdAt ?? DateTime.now(),
      ),
    ];
  }

  Widget _buildNegotiationAvatar({
    String? avatarUrl,
    required String name,
    required Color accentColor,
    IconData? roleIcon,
    double radius = 18,
  }) {
    final hasImage = avatarUrl != null && avatarUrl.trim().isNotEmpty;
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(
              color: accentColor.withValues(alpha: 0.35),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: 0.12),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: CircleAvatar(
            radius: radius,
            backgroundColor: accentColor.withValues(alpha: 0.12),
            backgroundImage: hasImage ? NetworkImage(avatarUrl.trim()) : null,
            child: hasImage
                ? null
                : Text(
                    initial,
                    style: GoogleFonts.outfit(
                      fontSize: radius * 0.75,
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                    ),
                  ),
          ),
        ),
        if (roleIcon != null)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: accentColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Icon(
                roleIcon,
                size: radius >= 18 ? 10 : 8.5,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildNegotiationCommentBubble({
    required String authorName,
    required String roleLabel,
    required IconData roleIcon,
    required Color roleColor,
    String? statusLabel,
    Color? statusColor,
    required DateTime timestamp,
    required String priceText,
    String? quantityText,
    String? totalAmountText,
    String? note,
    required bool isRoot,
    Color? bubbleColor,
    Widget? footer,
  }) {
    final bgColor =
        bubbleColor ??
        (isRoot ? const Color(0xFFF8FAFC) : const Color(0xFFF9FBFD));

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isRoot ? 13 : 11,
        vertical: isRoot ? 11 : 9,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      authorName,
                      style: GoogleFonts.outfit(
                        fontSize: isRoot ? 14.5 : 13.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                        height: 1.2,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: roleColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        roleLabel,
                        style: GoogleFonts.outfit(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: roleColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (statusLabel != null && statusColor != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        statusLabel,
                        style: GoogleFonts.outfit(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            _formatBidTime(timestamp.toLocal()),
            style: GoogleFonts.outfit(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 9),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildOfferMetricItem(
                        label: 'Unit Price',
                        value: priceText,
                        valueColor: const Color(0xFF0F172A),
                      ),
                    ),
                    if (quantityText != null) ...[
                      Container(
                        width: 1,
                        height: 28,
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        color: const Color(0xFFE2E8F0),
                      ),
                      Expanded(
                        child: _buildOfferMetricItem(
                          label: 'Quantity',
                          value: quantityText,
                          valueColor: const Color(0xFF0D47A1),
                        ),
                      ),
                    ],
                  ],
                ),
                if (totalAmountText != null) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 7),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: Color(0xFFF1F5F9),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Amount',
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          totalAmountText,
                          textAlign: TextAlign.end,
                          style: GoogleFonts.outfit(
                            fontSize: isRoot ? 14 : 13,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1B5E20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (note != null && note.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              note.trim(),
              style: GoogleFonts.outfit(
                fontSize: isRoot ? 13 : 12.5,
                color: const Color(0xFF334155),
                height: 1.4,
              ),
            ),
          ],
          if (footer != null) footer,
        ],
      ),
    );
  }

  Widget _buildOfferMetricItem({
    required String label,
    required String value,
    required Color valueColor,
    bool isEmphasized = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: isEmphasized ? 13 : 12.5,
            fontWeight: isEmphasized ? FontWeight.w700 : FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Widget _buildNegotiationActionChip({
    required IconData icon,
    required String label,
    required Color color,
    VoidCallback? onTap,
    bool isLoading = false,
  }) {
    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              SizedBox(
                width: 13,
                height: 13,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              )
            else
              Icon(icon, size: 13.5, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleAcceptNegotiation(
    BuildContext context,
    Negotiation neg,
  ) async {
    if (_acceptingNegotiationIds.contains(neg.id)) return;

    final authProvider = context.read<AuthProvider>();
    final isBuyer =
        authProvider.isAuthenticated &&
        authProvider.userRole == UserRole.buyer &&
        authProvider.currentUser?.id != _product.farmerId;
    if (isBuyer) {
      final entries = _resolveNegotiationEntries(neg);
      final latest = entries.last;
      final qty = (latest.quantity != null && latest.quantity! > 0)
          ? latest.quantity!
          : 1.0;
      final requiredAmount = latest.amount * qty;

      final orderProvider = context.read<OrderProvider>();
      final availableBalance =
          orderProvider.walletBalance?.availableBalance ??
          authProvider.walletBalance;

      if (requiredAmount > 0 && availableBalance < requiredAmount) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Insufficient wallet balance. Need ৳${requiredAmount.toStringAsFixed(requiredAmount % 1 == 0 ? 0 : 2)} to accept this deal.',
            ),
            backgroundColor: Colors.orange.shade800,
          ),
        );
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => WalletScreen(requiredAmount: requiredAmount),
          ),
        );
        return;
      }
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Accept Negotiation?'),
        content: const Text('Accept this offer and lock the agreed deal?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dlgCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
            ),
            child: const Text('Accept'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    setState(() {
      _acceptingNegotiationIds.add(neg.id);
      _undoneNegotiations.remove(neg.id);
    });
    final previousNeg = neg;
    try {
      final token = await _resolveNegotiationToken();
      if (!context.mounted) return;
      final negProv = context.read<NegotiationProvider>();
      final currentUserId = context.read<AuthProvider>().currentUser?.id;
      final recipientUserId = isBuyer
          ? (neg.farmerId.isNotEmpty ? neg.farmerId : _product.farmerId)
          : neg.buyerId;
      await negProv.acceptNegotiationDeal(
        negotiationId: neg.id,
        senderId: currentUserId,
        recipientUserId: recipientUserId.isNotEmpty ? recipientUserId : null,
        actedByFarmer: !isBuyer,
        buyerId: neg.buyerId,
        farmerId: neg.farmerId.isNotEmpty ? neg.farmerId : _product.farmerId,
        productName: _product.productName,
        requiredAmount: neg.totalAmount,
        token: token,
      );
      await _fetchNegotiations();
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Negotiation accepted!'),
          backgroundColor: const Color(0xFF2E7D32),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Undo',
            textColor: Colors.white,
            onPressed: () {
              if (mounted) {
                setState(() {
                  _undoneNegotiations[previousNeg.id] = previousNeg;
                });
              }
              messenger.showSnackBar(
                const SnackBar(content: Text('Negotiation acceptance undone.')),
              );
            },
          ),
        ),
      );
    } catch (e) {
      final errorMsg = e.toString().replaceFirst('Exception: ', '');
      final isInsufficientBalanceError =
          NotificationService.isInsufficientBalanceError(errorMsg);

      if (!context.mounted) return;
      if (isBuyer && isInsufficientBalanceError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: Colors.red.shade700,
            action: SnackBarAction(
              label: 'Add Funds',
              textColor: Colors.white,
              onPressed: () {
                if (!mounted) return;
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        WalletScreen(requiredAmount: neg.totalAmount),
                  ),
                );
              },
            ),
          ),
        );
      } else if (!isBuyer && isInsufficientBalanceError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              neg.buyerId.isNotEmpty
                  ? 'Buyer has insufficient wallet balance. Notification sent to buyer.'
                  : errorMsg,
            ),
            backgroundColor: Colors.orange.shade800,
          ),
        );
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DepositScreen(
              initialAmount: neg.totalAmount > 0 ? neg.totalAmount : null,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _acceptingNegotiationIds.remove(neg.id));
      }
    }
  }

  Future<void> _handleRejectNegotiation(
    BuildContext context,
    Negotiation neg,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Decline Negotiation?'),
        content: const Text('Are you sure you want to decline this offer?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dlgCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE53935),
              foregroundColor: Colors.white,
            ),
            child: const Text('Decline'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      final token = await _resolveNegotiationToken();
      if (!context.mounted) return;
      final authProvider = context.read<AuthProvider>();
      final isBuyer =
          authProvider.isAuthenticated &&
          authProvider.userRole == UserRole.buyer &&
          authProvider.currentUser?.id != _product.farmerId;
      final recipientUserId = isBuyer
          ? (neg.farmerId.isNotEmpty ? neg.farmerId : _product.farmerId)
          : neg.buyerId;
      final negProv = context.read<NegotiationProvider>();
      await negProv.rejectNegotiationDeal(
        negotiationId: neg.id,
        senderId: authProvider.currentUser?.id,
        recipientUserId: recipientUserId.isNotEmpty ? recipientUserId : null,
        actedByFarmer: !isBuyer,
        token: token,
      );
      await _fetchNegotiations();
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Negotiation declined.')));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Negotiation? _findActiveUserNegotiation(BuildContext context) {
    final currentUserId = context.watch<AuthProvider>().currentUser?.id ?? '';
    NegotiationProvider? negotiationProvider;
    try {
      negotiationProvider = context.watch<NegotiationProvider>();
    } catch (_) {
      return null;
    }
    final combined = <Negotiation>[
      ...negotiationProvider.getProductNegotiations(_product.id),
      ...negotiationProvider.negotiations.where(
        (n) => n.productId == _product.id,
      ),
    ];
    if (combined.isEmpty) return null;

    for (final n in combined) {
      final matchesUser =
          currentUserId.isEmpty ||
          n.buyerId == currentUserId ||
          n.buyerId.isEmpty;
      if (matchesUser && n.status != NegotiationStatus.rejected) {
        return n;
      }
    }
    return null;
  }

  Widget _buildBottomActionBar(
    BuildContext context,
    NumberFormat currencyFormat,
  ) {
    final activeNegotiation = _product.tradeType != TradeType.auction
        ? _findActiveUserNegotiation(context)
        : null;
    final canCounterExisting =
        activeNegotiation != null &&
        (activeNegotiation.status == NegotiationStatus.pending ||
            activeNegotiation.status == NegotiationStatus.countered);
    final isAcceptedExisting =
        activeNegotiation != null &&
        activeNegotiation.status == NegotiationStatus.accepted;

    final showNegotiationButton =
        _product.tradeType != TradeType.auction && !canCounterExisting;
    final showBidButton = _product.tradeType != TradeType.negotiation;

    if (!showNegotiationButton && !showBidButton) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Row(
        children: [
          if (showNegotiationButton)
            Expanded(
              child: isAcceptedExisting
                  ? OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => NegotiationDetailsScreen(
                              negotiationId: activeNegotiation.id,
                              initialNegotiation: activeNegotiation,
                            ),
                          ),
                        ).then((_) => _fetchNegotiations());
                      },
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('View Deal'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        foregroundColor: const Color(0xFF2E7D32),
                        side: const BorderSide(color: Color(0xFF2E7D32)),
                      ),
                    )
                  : OutlinedButton(
                      onPressed: () => _showNegotiationSheet(context),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        side: const BorderSide(color: Color(0xFF2E7D32)),
                      ),
                      child: const Text('Negotiate'),
                    ),
            ),
          if (showNegotiationButton && showBidButton) const SizedBox(width: 16),
          if (showBidButton)
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: () => _showBidSheet(context),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  backgroundColor: const Color(0xFF2E7D32),
                  foregroundColor: Colors.white,
                ),
                child: const Text(
                  'Place Bid',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showBidSheet(BuildContext context) async {
    final ok = await AuthGuard.ensureAuthenticated(
      context,
      requiredRole: UserRole.buyer,
      actionName: 'place a bid on this product',
    );
    if (!ok || !context.mounted) return;

    final demandProvider = context.read<DemandProvider>();
    final orderProvider = context.read<OrderProvider>();
    final authProvider = context.read<AuthProvider>();

    // Fetch latest authoritative wallet balance from backend
    final token = await _resolveToken();
    if (!context.mounted) return;
    orderProvider
        .fetchWalletBalance(token: token, authProvider: authProvider)
        .ignore();

    final bids = demandProvider.getProductBids(widget.product.id);
    double currentHighest = widget.product.minimumPrice;
    if (bids.isNotEmpty) {
      currentHighest = bids
          .map((b) => b.amount)
          .reduce((a, b) => a > b ? a : b);
    }
    final defaultAmount =
        widget.product.id == 'ee9ac1a6-bb66-45d0-a6de-8e390702be0e' ||
            widget.product.id == 'ea374c5d-7edf-49b4-af27-a8ebce966ed3'
        ? (currentHighest < 55.0 ? 55.0 : currentHighest + 5.0)
        : (currentHighest >= widget.product.minimumPrice
              ? currentHighest + 2.0
              : widget.product.minimumPrice);

    final controller = TextEditingController(
      text: defaultAmount.toStringAsFixed(0),
    );
    bool isSubmitting = false;
    String? localError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (bottomSheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final liveOrderProvider = context.watch<OrderProvider>();
          final liveAuthProvider = context.watch<AuthProvider>();
          final availableBalance =
              liveOrderProvider.walletBalance?.availableBalance ??
              liveAuthProvider.walletBalance;
          final bidQuantity = widget.product.quantity > 0
              ? widget.product.quantity
              : 1.0;
          const platformChargeRate = 0.01;
          final parsedPreview = double.tryParse(controller.text.trim()) ?? 0.0;
          final totalBidPreview = parsedPreview * bidQuantity;
          final platformChargePreview = totalBidPreview * platformChargeRate;
          final totalReservedPreview = totalBidPreview + platformChargePreview;
          final isInsufficient =
              totalReservedPreview > 0 &&
              availableBalance < totalReservedPreview;

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              top: 24,
              left: 20,
              right: 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Place Your Bid',
                      style: GoogleFonts.outfit(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: isSubmitting
                          ? null
                          : () => Navigator.pop(bottomSheetContext),
                    ),
                  ],
                ),
                Text(
                  'Item: ${widget.product.productName} • Base: ৳${widget.product.minimumPrice.toStringAsFixed(0)}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                // Available Wallet Balance Banner
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isInsufficient
                        ? Colors.orange.shade50
                        : Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isInsufficient
                          ? Colors.orange.shade300
                          : Colors.blue.shade200,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 18,
                        color: isInsufficient
                            ? Colors.orange.shade800
                            : Colors.blue.shade800,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Available Balance: ৳${availableBalance.toStringAsFixed(2)}',
                          style: TextStyle(
                            color: isInsufficient
                                ? Colors.orange.shade900
                                : Colors.blue.shade900,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (isInsufficient)
                        TextButton(
                          onPressed: () {
                            Navigator.pop(bottomSheetContext);
                            Navigator.push(
                              this.context,
                              MaterialPageRoute(
                                builder: (_) => WalletScreen(
                                  requiredAmount: totalReservedPreview,
                                ),
                              ),
                            );
                          },
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 28),
                          ),
                          child: const Text(
                            'Add Funds',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.gavel_rounded,
                        size: 18,
                        color: Colors.green.shade800,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Current highest bid: ৳${currentHighest.toStringAsFixed(2)}',
                        style: TextStyle(
                          color: Colors.green.shade900,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isInsufficient) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Insufficient available wallet balance for total reserved amount (৳${totalReservedPreview.toStringAsFixed(2)}). Please add funds first.',
                    style: TextStyle(
                      color: Colors.orange.shade900,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                if (localError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    localError!,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: controller,
                  onChanged: (_) => setSheetState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    prefixText: '৳ ',
                    labelText: 'Bid Amount (per ${widget.product.unit})',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(
                      label: const Text('+৳2'),
                      onPressed: () {
                        final val =
                            double.tryParse(controller.text) ?? currentHighest;
                        setSheetState(
                          () => controller.text = (val + 2).toStringAsFixed(0),
                        );
                      },
                    ),
                    ActionChip(
                      label: const Text('+৳5'),
                      onPressed: () {
                        final val =
                            double.tryParse(controller.text) ?? currentHighest;
                        setSheetState(
                          () => controller.text = (val + 5).toStringAsFixed(0),
                        );
                      },
                    ),
                    ActionChip(
                      label: const Text('+৳10'),
                      onPressed: () {
                        final val =
                            double.tryParse(controller.text) ?? currentHighest;
                        setSheetState(
                          () => controller.text = (val + 10).toStringAsFixed(0),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isInsufficient
                        ? Colors.orange.shade50
                        : const Color(0xFFF1F8E9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isInsufficient
                          ? Colors.orange.shade300
                          : Colors.green.shade200,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Bid Total (${_formatQuantity(bidQuantity)} ${widget.product.unit} × ৳${parsedPreview.toStringAsFixed(2)})',
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            '৳${totalBidPreview.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Platform Charge (1%)',
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            '৳${platformChargePreview.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total Reserved Amount',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isInsufficient
                                  ? Colors.orange.shade900
                                  : Colors.green.shade900,
                            ),
                          ),
                          Text(
                            '৳${totalReservedPreview.toStringAsFixed(2)}',
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: isInsufficient
                                  ? Colors.orange.shade900
                                  : const Color(0xFF2E7D32),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            final parsedAmount = double.tryParse(
                              controller.text.trim(),
                            );
                            if (parsedAmount == null || parsedAmount <= 0) {
                              setSheetState(
                                () => localError =
                                    'Please enter a valid bid amount.',
                              );
                              return;
                            }
                            final totalBidAmount = parsedAmount * bidQuantity;
                            final platformCharge =
                                totalBidAmount * platformChargeRate;
                            final totalReservedAmount =
                                totalBidAmount + platformCharge;
                            if (availableBalance < totalReservedAmount) {
                              setSheetState(
                                () => localError =
                                    'Insufficient wallet balance. Required: ৳${totalReservedAmount.toStringAsFixed(2)}, Available: ৳${availableBalance.toStringAsFixed(2)}.',
                              );
                              return;
                            }

                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (dlgCtx) => AlertDialog(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                title: Text(
                                  'Confirm Bid & Reservation',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                content: Text(
                                  'Confirm placing a bid of ৳${parsedAmount.toStringAsFixed(2)} / ${widget.product.unit} (${_formatQuantity(bidQuantity)} ${widget.product.unit})?\n\n'
                                  'Bid Total: ৳${totalBidAmount.toStringAsFixed(2)}\n'
                                  'Platform Charge (1%): ৳${platformCharge.toStringAsFixed(2)}\n'
                                  'Total Reserved: ৳${totalReservedAmount.toStringAsFixed(2)} will be reserved from your wallet.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dlgCtx, false),
                                    child: const Text('Cancel'),
                                  ),
                                  ElevatedButton(
                                    onPressed: () =>
                                        Navigator.pop(dlgCtx, true),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF2E7D32),
                                      foregroundColor: Colors.white,
                                    ),
                                    child: const Text('Confirm Bid'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed != true ||
                                !bottomSheetContext.mounted) {
                              return;
                            }

                            setSheetState(() {
                              isSubmitting = true;
                              localError = null;
                            });

                            try {
                              final auth = this.context.read<AuthProvider>();
                              final reqToken = await _resolveToken();
                              final placedBid = await demandProvider.placeBid(
                                productId: widget.product.id,
                                amount: parsedAmount,
                                reservedAmount: totalReservedAmount,
                                farmerId: widget.product.farmerId,
                                productName: widget.product.productName,
                                buyerName: auth.currentUser?.name,
                                token: reqToken,
                              );

                              // Optimistically reserve total bid amount + 1% platform charge, then refresh from backend
                              liveOrderProvider.reserveBidAmount(
                                amount: totalReservedAmount,
                                authProvider: auth,
                              );
                              _fetchBids(force: true);
                              liveOrderProvider
                                  .fetchWalletBalance(
                                    token: reqToken,
                                    authProvider: auth,
                                  )
                                  .ignore();

                              if (!bottomSheetContext.mounted) return;
                              Navigator.pop(bottomSheetContext);
                              if (!this.context.mounted) return;
                              _showBidSuccessDialog(
                                this.context,
                                bid: placedBid,
                                enteredAmount: parsedAmount,
                                totalAmount: totalBidAmount,
                                platformCharge: platformCharge,
                                totalReservedAmount: totalReservedAmount,
                              );
                            } catch (e) {
                              final errMsg = e.toString().replaceFirst(
                                'Exception: ',
                                '',
                              );
                              setSheetState(() {
                                isSubmitting = false;
                                localError = errMsg;
                              });
                              if (NotificationService.isInsufficientBalanceError(
                                    errMsg,
                                  ) &&
                                  mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(errMsg),
                                    backgroundColor: Colors.red.shade700,
                                    action: SnackBarAction(
                                      label: 'Add Funds',
                                      textColor: Colors.white,
                                      onPressed: () {
                                        if (!mounted) return;
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => WalletScreen(
                                              requiredAmount:
                                                  totalReservedAmount,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Confirm Bid',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showBidSuccessDialog(
    BuildContext context, {
    required Bid bid,
    required double enteredAmount,
    required double totalAmount,
    required double platformCharge,
    required double totalReservedAmount,
  }) {
    final reservedAmt =
        (bid.reservedAmount != null &&
            bid.reservedAmount! >= totalReservedAmount)
        ? bid.reservedAmount!
        : totalReservedAmount;
    final bidStatus = (bid.status ?? 'active').toUpperCase();
    final reservationStatus = (bid.reservationStatus ?? 'RESERVED')
        .toUpperCase();
    showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Bid Placed Successfully',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your bid has been placed successfully. The required amount has been reserved from your wallet.',
              style: TextStyle(fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 14),
            _bidSummaryRow(
              'Bid Amount',
              '৳${bid.amount.toStringAsFixed(2)} / ${widget.product.unit}',
            ),
            _bidSummaryRow(
              'Total Bid Amount',
              '৳${totalAmount.toStringAsFixed(2)}',
            ),
            _bidSummaryRow(
              'Platform Charge (1%)',
              '৳${platformCharge.toStringAsFixed(2)}',
            ),
            _bidSummaryRow(
              'Reserved Amount',
              '৳${reservedAmt.toStringAsFixed(2)}',
            ),
            _bidSummaryRow('Bid Status', bidStatus),
            _bidSummaryRow('Reservation Status', reservationStatus),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(dlgCtx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
            ),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Widget _bidSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  String _formatQuantity(double qty) {
    return qty % 1 == 0 ? qty.toStringAsFixed(0) : qty.toStringAsFixed(2);
  }

  Future<void> _showNegotiationSheet(BuildContext context) async {
    final ok = await AuthGuard.ensureAuthenticated(
      context,
      requiredRole: UserRole.buyer,
      actionName: 'negotiate on this product',
    );
    if (!ok || !context.mounted) return;

    final product = _product;
    final defaultPrice = product.minimumPrice > 0
        ? _formatQuantity(product.minimumPrice)
        : '';
    final defaultQty = product.quantity > 0
        ? _formatQuantity(product.quantity)
        : '';

    await _showOfferModalSheet(
      context: context,
      title: 'Direct Negotiation',
      subtitle:
          '${product.productName} • Farmer asking: ৳${product.minimumPrice.toStringAsFixed(0)} / ${product.unit}',
      amountLabel: 'Your Offer (per ${product.unit})',
      initialAmountText: defaultPrice,
      initialQuantityText: defaultQty,
      noteHint:
          'e.g., Interested in buying in bulk for ${defaultPrice.isNotEmpty ? defaultPrice : '42'} taka/${product.unit.toLowerCase()}.',
      submitLabel: 'Send Offer',
      requireQuantity: product.quantity > 0,
      onSubmit: (parsedAmount, parsedQuantity, note) async {
        // Note: Do not reserve or lock any wallet amount while negotiation is ongoing.
        final authProvider = context.read<AuthProvider>();
        final negotiationProvider = context.read<NegotiationProvider>();
        final token = await _resolveToken();

        final request = CreateNegotiationRequestModel(
          productId: product.id,
          farmerId: product.farmerId,
          buyerId: authProvider.currentUser?.id,
          amount: parsedAmount,
          quantity: parsedQuantity,
          note: note,
        );

        final created = await negotiationProvider.createNegotiation(
          request: request,
          productName: product.productName,
          buyerName: authProvider.currentUser?.name,
          token: token,
        );

        _fetchNegotiations();
        if (!context.mounted) return true;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Negotiation started at ৳${parsedAmount.toStringAsFixed(parsedAmount % 1 == 0 ? 0 : 2)}!',
            ),
            backgroundColor: Colors.green.shade800,
            action: SnackBarAction(
              label: 'View',
              textColor: Colors.white,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => NegotiationDetailsScreen(
                      negotiationId: created.id,
                      initialNegotiation: created,
                    ),
                  ),
                );
              },
            ),
          ),
        );
        return true;
      },
    );
  }

  Future<void> _showCounterOfferSheet(
    BuildContext context,
    Negotiation neg,
  ) async {
    final ok = await AuthGuard.ensureAuthenticated(
      context,
      requiredRole: UserRole.buyer,
      actionName: 'submit a counter offer',
    );
    if (!ok || !context.mounted) return;

    final product = _product;
    final latestOffer =
        neg.latestOffer ?? (neg.offers.isNotEmpty ? neg.offers.last : null);
    final seedAmount =
        latestOffer?.amount ??
        neg.counterPrice ??
        neg.offerPrice ??
        neg.initialAmount ??
        product.minimumPrice;
    final seedQty =
        latestOffer?.quantity ??
        neg.quantity ??
        (product.quantity > 0 ? product.quantity : null);

    await _showOfferModalSheet(
      context: context,
      title: 'Submit Counter Offer',
      subtitle:
          '${product.productName} • Current offer: ৳${seedAmount.toStringAsFixed(seedAmount % 1 == 0 ? 0 : 2)} / ${product.unit}',
      amountLabel: 'Counter Offer (per ${product.unit})',
      initialAmountText: seedAmount > 0 ? _formatQuantity(seedAmount) : '',
      initialQuantityText: (seedQty != null && seedQty > 0)
          ? _formatQuantity(seedQty)
          : '',
      noteHint: 'e.g., Best price I can do is 44.50 BDT.',
      submitLabel: 'Submit Offer',
      requireQuantity: false,
      onSubmit: (parsedAmount, parsedQuantity, note) async {
        final negotiationProvider = context.read<NegotiationProvider>();
        final authProvider = context.read<AuthProvider>();
        final currentUserId = authProvider.currentUser?.id;
        final isBuyer = currentUserId != _product.farmerId;
        final recipientUserId = isBuyer
            ? (neg.farmerId.isNotEmpty ? neg.farmerId : _product.farmerId)
            : neg.buyerId;
        final token = await _resolveToken();

        await negotiationProvider.submitOffer(
          negotiationId: neg.id,
          amount: parsedAmount,
          quantity: parsedQuantity,
          note: note,
          senderId: currentUserId,
          recipientUserId: recipientUserId.isNotEmpty ? recipientUserId : null,
          token: token,
        );

        _fetchNegotiations();
        if (!context.mounted) return true;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Counter offer of ৳${parsedAmount.toStringAsFixed(parsedAmount % 1 == 0 ? 0 : 2)} submitted!',
            ),
            backgroundColor: Colors.green.shade800,
          ),
        );
        return true;
      },
    );
  }

  Future<void> _showOfferModalSheet({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String amountLabel,
    required String initialAmountText,
    required String initialQuantityText,
    required String noteHint,
    required String submitLabel,
    required bool requireQuantity,
    required Future<bool> Function(double amount, double? quantity, String note)
    onSubmit,
  }) async {
    final product = _product;
    final amountController = TextEditingController(text: initialAmountText);
    final quantityController = TextEditingController(text: initialQuantityText);
    final noteController = TextEditingController();
    bool isSubmitting = false;
    String? localError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (bottomSheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final liveAmount = double.tryParse(amountController.text.trim());
          final liveQty = double.tryParse(quantityController.text.trim());
          final showEstimate =
              liveAmount != null &&
              liveAmount > 0 &&
              liveQty != null &&
              liveQty > 0;

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
              top: 24,
              left: 20,
              right: 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.outfit(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(sheetContext).colorScheme.onSurface,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: isSubmitting
                          ? null
                          : () => Navigator.pop(bottomSheetContext),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                if (localError != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Text(
                      localError!,
                      style: TextStyle(
                        color: Colors.red.shade800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: amountController,
                  enabled: !isSubmitting,
                  onChanged: (_) => setSheetState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    prefixText: '৳ ',
                    labelText: amountLabel,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: quantityController,
                  enabled: !isSubmitting,
                  onChanged: (_) => setSheetState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Quantity (${product.unit})',
                    hintText: product.quantity > 0
                        ? 'Available: ${_formatQuantity(product.quantity)} ${product.unit}'
                        : 'e.g., 10',
                    suffixText: product.unit,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                if (showEstimate) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Estimated Total: ৳${NumberFormat('#,##0.##').format(liveAmount * liveQty)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2E7D32),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: noteController,
                  enabled: !isSubmitting,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Note (Optional)',
                    hintText: noteHint,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            final parsedAmount = double.tryParse(
                              amountController.text.trim(),
                            );
                            if (parsedAmount == null || parsedAmount <= 0) {
                              setSheetState(
                                () => localError =
                                    'Please enter a valid offer amount.',
                              );
                              return;
                            }

                            final qtyText = quantityController.text.trim();
                            double? parsedQuantity;
                            if (qtyText.isNotEmpty || requireQuantity) {
                              parsedQuantity = double.tryParse(qtyText);
                              if (parsedQuantity == null ||
                                  parsedQuantity <= 0) {
                                setSheetState(
                                  () => localError =
                                      'Please enter a valid quantity.',
                                );
                                return;
                              }
                              if (product.quantity > 0 &&
                                  parsedQuantity > product.quantity) {
                                setSheetState(
                                  () => localError =
                                      'Quantity cannot exceed available ${_formatQuantity(product.quantity)} ${product.unit}.',
                                );
                                return;
                              }
                            }

                            setSheetState(() {
                              isSubmitting = true;
                              localError = null;
                            });

                            try {
                              final submitted = await onSubmit(
                                parsedAmount,
                                parsedQuantity,
                                noteController.text.trim(),
                              );

                              if (!bottomSheetContext.mounted) return;
                              if (submitted) {
                                Navigator.pop(bottomSheetContext);
                              } else {
                                setSheetState(() {
                                  isSubmitting = false;
                                });
                              }
                            } catch (e) {
                              if (!bottomSheetContext.mounted) return;
                              setSheetState(() {
                                isSubmitting = false;
                                localError = e.toString().replaceFirst(
                                  'Exception: ',
                                  '',
                                );
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            submitLabel,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );
  }

  String _formatBuyerLabel(String buyerId) {
    if (buyerId.isEmpty) return 'Buyer';
    if (buyerId.length > 8) {
      return 'Buyer #${buyerId.substring(0, 8)}';
    }
    return 'Buyer #$buyerId';
  }

  String _formatBidTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return DateFormat('hh:mm a').format(dt);
    return DateFormat('dd MMM, hh:mm a').format(dt);
  }
}

class _BuyerThreadComment {
  final String authorName;
  final String? avatarUrl;
  final bool isFarmer;
  final double amount;
  final double? quantity;
  final String? note;
  final DateTime createdAt;

  const _BuyerThreadComment({
    required this.authorName,
    this.avatarUrl,
    required this.isFarmer,
    required this.amount,
    this.quantity,
    this.note,
    required this.createdAt,
  });
}
