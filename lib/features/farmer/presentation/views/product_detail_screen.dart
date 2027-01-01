import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/app_shimmer.dart';
import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/auth_guard.dart';
import '../../../../services/notification_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../buyer/presentation/state/demand_provider.dart';
import '../../../buyer/presentation/state/negotiation_provider.dart';
import '../../../buyer/presentation/state/product_provider.dart';
import '../../../buyer/presentation/views/negotiation_details_screen.dart';
import 'edit_product_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final String productId;
  final Product? initialProduct;

  const ProductDetailScreen({
    super.key,
    required this.productId,
    this.initialProduct,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen>
    with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentImageIndex = 0;
  int _selectedTradeTabIndex = 0;
  late final TabController _tradeTabController;
  final Set<String> _expandedNegotiationIds = <String>{};
  Product? _localProduct;
  TradeType? _fetchedTradeType;

  @override
  void initState() {
    super.initState();
    _localProduct = widget.initialProduct;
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
      _loadAllData();
    });
  }

  @override
  void dispose() {
    _tradeTabController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    final initial = _localProduct;
    if (initial != null) {
      await Future.wait([
        _loadProductDetails(fetchTradeAfter: false),
        _fetchTradeActivity(initial),
      ]);
      final refreshed = _localProduct;
      if (mounted &&
          refreshed != null &&
          refreshed.tradeType != _fetchedTradeType) {
        await _fetchTradeActivity(refreshed);
      }
    } else {
      await _loadProductDetails(fetchTradeAfter: true);
    }
  }

  Future<void> _loadProductDetails({bool fetchTradeAfter = true}) async {
    final token = context.read<AuthProvider>().token;
    final product = await context
        .read<ProductProvider>()
        .fetchProductById(id: widget.productId, token: token);
    if (!mounted) return;
    if (product != null) {
      setState(() {
        _localProduct = product;
      });
      if (fetchTradeAfter) {
        await _fetchTradeActivity(product);
      }
    }
  }

  /// Fetches Negotiations and/or Bids strictly according to product.tradeType.
  Future<void> _fetchTradeActivity(Product product) async {
    if (!mounted) return;
    _fetchedTradeType = product.tradeType;
    final token = context.read<AuthProvider>().token;
    final futures = <Future<void>>[];

    if (product.tradeType == TradeType.negotiation ||
        product.tradeType == TradeType.both) {
      futures.add(
        context
            .read<NegotiationProvider>()
            .fetchProductNegotiations(
              productId: product.id,
              token: token,
            )
            .then((_) {}, onError: (_) {}),
      );
    }

    if (product.tradeType == TradeType.auction ||
        product.tradeType == TradeType.both) {
      futures.add(
        context
            .read<DemandProvider>()
            .fetchProductBids(
              productId: product.id,
              token: token,
            )
            .then((_) {}, onError: (_) {}),
      );
    }

    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = context.watch<ProductProvider>();
    final isLoading = productProvider.isProductDetailLoading;
    final errorMessage = productProvider.productDetailError;
    final product = _localProduct ?? productProvider.selectedProduct;
    final currencyFmt = NumberFormat.currency(symbol: '৳', decimalDigits: 0);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: Builder(
        builder: (context) {
          if (product == null && isLoading) {
            return _buildLoadingScreen();
          }

          if (product == null && errorMessage != null) {
            return _buildErrorScreen(errorMessage);
          }

          if (product == null) {
            return _buildNotFoundScreen();
          }

          final canEditListing = !_hasStartedAuctionOrNegotiation(
            context,
            product,
          );

          return Stack(
            children: [
              RefreshIndicator(
                onRefresh: _loadAllData,
                color: AppColors.primary,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    _buildSliverAppBar(product, canEditListing: canEditListing),
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isLoading)
                            const LinearProgressIndicator(
                              minHeight: 2.5,
                              backgroundColor: Colors.transparent,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppColors.primary,
                              ),
                            ),
                          _buildMainContent(product, currencyFmt),
                          SizedBox(height: canEditListing ? 100 : 24),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (canEditListing) _buildBottomActionBar(product),
            ],
          );
        },
      ),
    );
  }

  // ─── Sliver App Bar with Image Carousel ────────────────────────────────────

  bool _hasStartedAuctionOrNegotiation(BuildContext context, Product product) {
    final hasBids =
        context.watch<DemandProvider>().getProductBids(product.id).isNotEmpty;
    final hasNegotiations = context
        .watch<NegotiationProvider>()
        .getProductNegotiations(product.id)
        .isNotEmpty;
    return hasBids || hasNegotiations;
  }

  Widget _buildSliverAppBar(
    Product product, {
    required bool canEditListing,
  }) {
    final images = product.imageUrls.isNotEmpty
        ? product.imageUrls
        : (product.imageUrl.isNotEmpty ? [product.imageUrl] : <String>[]);

    return SliverAppBar(
      expandedHeight: 330,
      pinned: true,
      elevation: 0,
      backgroundColor: const Color(0xFF1B5E20),
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: _buildCircularButton(
          icon: Icons.arrow_back_rounded,
          tooltip: 'Back',
          onTap: () => Navigator.of(context).pop(),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
          child: _buildCircularButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onTap: _loadAllData,
          ),
        ),
        if (canEditListing)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
            child: _buildCircularButton(
              icon: Icons.edit_outlined,
              tooltip: 'Edit Listing',
              onTap: () => _navigateToEdit(product),
            ),
          ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (images.isNotEmpty)
              PageView.builder(
                controller: _pageController,
                itemCount: images.length,
                onPageChanged: (idx) {
                  setState(() => _currentImageIndex = idx);
                },
                itemBuilder: (context, index) {
                  return ProductImageView(
                    imageUrl: images[index],
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit.cover,
                  );
                },
              )
            else
              Container(
                color: Colors.grey.shade200,
                child: Center(
                  child: Icon(
                    Icons.inventory_2_outlined,
                    size: 64,
                    color: Colors.grey.shade400,
                  ),
                ),
              ),

            // Top gradient overlay for action icon contrast
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 100,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.55),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

            // Bottom gradient overlay for transition into body
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 70,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      const Color(0xFFF4F6F9),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

            // Image indicator pill
            if (images.length > 1)
              Positioned(
                bottom: 18,
                right: 18,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.photo_library_outlined,
                          color: Colors.white, size: 12),
                      const SizedBox(width: 4),
                      Text(
                        '${_currentImageIndex + 1}/${images.length}',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Carousel dots
            if (images.length > 1)
              Positioned(
                bottom: 18,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(images.length, (i) {
                    final isSel = i == _currentImageIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: isSel ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: isSel ? AppColors.primary : Colors.white70,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCircularButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.4),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }

  // ─── Main Content ────────────────────────────────────────────────────────────

  Widget _buildMainContent(Product product, NumberFormat currencyFmt) {
    final tradeInfo = _getTradeMeta(product.tradeType);
    final daysRemaining = product.endTime.difference(DateTime.now()).inDays;
    final isActive = product.status.toLowerCase() == 'active';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header Card ──────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top badges row
                Row(
                  children: [
                    _buildStatusPill(
                      label: isActive ? 'Active Listing' : product.status.toUpperCase(),
                      isActive: isActive,
                    ),
                    const SizedBox(width: 8),
                    _buildBadge(
                      label: tradeInfo.label,
                      bg: tradeInfo.bg,
                      fg: tradeInfo.fg,
                      icon: tradeInfo.icon,
                    ),
                    const Spacer(),
                    if (product.grade != null &&
                        product.grade!.trim().isNotEmpty) ...[
                      _buildBadge(
                        label: 'Grade ${product.grade!.trim()}',
                        bg: const Color(0xFFE8F5E9),
                        fg: AppColors.primaryDark,
                        icon: Icons.verified_outlined,
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (product.category.isNotEmpty)
                      _buildCategoryChip(product.category),
                  ],
                ),
                const SizedBox(height: 14),

                // Product Name
                Text(
                  product.productName,
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(height: 1, color: Color(0xFFEEEEEE)),
                const SizedBox(height: 14),

                // Price Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Minimum Starting Price',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              currencyFmt.format(product.minimumPrice),
                              style: GoogleFonts.outfit(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '/ ${product.unit}',
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    _buildTotalValueCard(product, currencyFmt),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── 4 Quick Stats Grid ───────────────────────────────────────────
          _buildQuickStats(product),
          const SizedBox(height: 16),

          if ((product.grade != null && product.grade!.trim().isNotEmpty) ||
              (product.gradeDescription != null &&
                  product.gradeDescription!.trim().isNotEmpty)) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Quality & Grade',
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (product.grade != null &&
                          product.grade!.trim().isNotEmpty) ...[
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Grade ${product.grade!.trim()}',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (product.gradeDescription != null &&
                      product.gradeDescription!.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      product.gradeDescription!.trim(),
                      style: GoogleFonts.outfit(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ── Timeline & Validity Card ─────────────────────────────────────
          _buildTimelineCard(product, daysRemaining),
          const SizedBox(height: 16),

          // ── Trade Terms & Mode Card ──────────────────────────────────────
          _buildTradeDetailsCard(product, tradeInfo),
          const SizedBox(height: 16),

          // ── Dual Mode: Tabbed Auction Bids & Negotiations ────────────────
          if (product.tradeType == TradeType.both) ...[
            _buildBothTradeModeSection(product, currencyFmt),
            const SizedBox(height: 16),
          ] else ...[
            // ── Negotiations (Comments & Replies Style) ────────────────────
            if (product.tradeType == TradeType.negotiation) ...[
              _buildNegotiationsCommentsSection(product, currencyFmt),
              const SizedBox(height: 16),
            ],

            // ── Bids / Auctions (Comments & Replies Style) ─────────────────
            if (product.tradeType == TradeType.auction) ...[
              _buildBidsCommentsSection(product, currencyFmt),
              const SizedBox(height: 16),
            ],
          ],

          // ── Gallery Strip (if multiple photos) ───────────────────────────
          if (product.imageUrls.length > 1) ...[
            _buildGalleryStrip(product.imageUrls),
            const SizedBox(height: 16),
          ],

          // ── Product Meta & ID Card ───────────────────────────────────────
          // _buildMetaInfoCard(product),
        ],
      ),
    );
  }

  // ─── Sub-Widgets ─────────────────────────────────────────────────────────────

  Widget _buildTotalValueCard(Product product, NumberFormat currencyFmt) {
    final total = product.minimumPrice * product.quantity;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            'Est. Total Value',
            style: GoogleFonts.outfit(
              fontSize: 10,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            currencyFmt.format(total),
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStats(Product product) {
    return Row(
      children: [
        Expanded(
          child: _buildMetricTile(
            icon: Icons.scale_rounded,
            color: const Color(0xFF2E7D32),
            label: 'Total Stock',
            value: '${product.quantity} ${product.unit}',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildMetricTile(
            icon: Icons.category_outlined,
            color: const Color(0xFFF57C00),
            label: 'Category',
            value: product.category.isNotEmpty ? product.category : 'General',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildMetricTile(
            icon: Icons.gavel_rounded,
            color: const Color(0xFF1565C0),
            label: 'Trade Type',
            value: _getTradeMeta(product.tradeType).label,
          ),
        ),
      ],
    );
  }

  Widget _buildMetricTile({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 10,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineCard(Product product, int daysRemaining) {
    final dateFmt = DateFormat('dd MMM yyyy, hh:mm a');
    final isExpired = daysRemaining < 0;
    final isEndingSoon = daysRemaining >= 0 && daysRemaining <= 2;

    final Color statusColor = isExpired
        ? AppColors.error
        : (isEndingSoon ? const Color(0xFFE65100) : AppColors.success);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.schedule_rounded, color: statusColor, size: 18),
              ),
              const SizedBox(width: 10),
              Text(
                'Listing Timeline',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isExpired
                      ? 'Expired'
                      : (daysRemaining == 0
                          ? 'Ends today'
                          : '$daysRemaining days left'),
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          _buildTimelineRow(
            label: 'Start Time',
            dateTimeStr: dateFmt.format(product.startTime),
            icon: Icons.play_circle_outline_rounded,
            color: Colors.blueGrey,
          ),
          const SizedBox(height: 12),
          _buildTimelineRow(
            label: 'End / Expiry Time',
            dateTimeStr: dateFmt.format(product.endTime),
            icon: Icons.stop_circle_outlined,
            color: statusColor,
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineRow({
    required String label,
    required String dateTimeStr,
    required IconData icon,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const Spacer(),
        Text(
          dateTimeStr,
          style: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildTradeDetailsCard(Product product, _TradeMeta tradeInfo) {
    String description;
    switch (product.tradeType) {
      case TradeType.auction:
        description =
            'Buyers place competitive bids on your stock. You can monitor bids in real-time and finalize with the highest eligible bidder.';
        break;
      case TradeType.negotiation:
        description =
            'Buyers can submit private price offers. You have full discretion to accept, counter, or decline each offer individually.';
        break;
      case TradeType.both:
        description =
            'Hybrid mode: Open for public competitive bidding and direct private counter-offers simultaneously to maximize deal value.';
        break;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: tradeInfo.fg.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(tradeInfo.icon, color: tradeInfo.fg, size: 18),
              ),
              const SizedBox(width: 10),
              Text(
                'Trading Terms & Conditions',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            description,
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: Colors.grey.shade700,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  // ─── Dual-Mode TabBar (Auction Bids & Negotiations) ────────────────────────

  Widget _buildBothTradeModeSection(
    Product product,
    NumberFormat currencyFmt,
  ) {
    final bidsCount = context
        .watch<DemandProvider>()
        .getProductBids(product.id)
        .length;
    final negotiationsCount = context
        .watch<NegotiationProvider>()
        .getProductNegotiations(product.id)
        .length;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.swap_horiz_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trading Activity',
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      Text(
                        'Track live auction bids and direct buyer negotiations',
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
                              ? const Color(0xFFE65100)
                              : Colors.grey.shade600,
                        ),
                        const SizedBox(width: 6),
                        const Flexible(
                          child: Text(
                            'Auction Bids',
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
                                ? const Color(0xFFFFF3E0)
                                : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$bidsCount',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _selectedTradeTabIndex == 0
                                  ? const Color(0xFFE65100)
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
                              ? const Color(0xFF0D47A1)
                              : Colors.grey.shade600,
                        ),
                        const SizedBox(width: 6),
                        const Flexible(
                          child: Text(
                            'Negotiations',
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
                            '$negotiationsCount',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _selectedTradeTabIndex == 1
                                  ? const Color(0xFF0D47A1)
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
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _selectedTradeTabIndex == 0
                  ? KeyedSubtree(
                      key: const ValueKey('farmer_trade_tab_bids'),
                      child: _buildBidsCommentsSection(product, currencyFmt),
                    )
                  : KeyedSubtree(
                      key: const ValueKey('farmer_trade_tab_negotiations'),
                      child: _buildNegotiationsCommentsSection(
                        product,
                        currencyFmt,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Comments & Reply Sections (Negotiations & Bids) ─────────────────────────

  Widget _buildNegotiationsCommentsSection(
    Product product,
    NumberFormat currencyFmt,
  ) {
    final negotiationProvider = context.watch<NegotiationProvider>();
    final negotiations = negotiationProvider.getProductNegotiations(product.id);
    final isLoading = negotiationProvider.isProductNegotiationsLoading;
    final error = negotiationProvider.productNegotiationsError;

    return _buildSectionCard(
      icon: Icons.forum_outlined,
      iconColor: const Color(0xFF0D47A1),
      title: 'Negotiation Comments',
      countLabel:
          '${negotiations.length} ${negotiations.length == 1 ? 'thread' : 'threads'}',
      isLoading: isLoading,
      onRefresh: () => negotiationProvider.fetchProductNegotiations(
        productId: product.id,
        token: context.read<AuthProvider>().token,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (error != null && negotiations.isEmpty)
            _buildSectionError(
              message: error,
              onRetry: () => negotiationProvider.fetchProductNegotiations(
                productId: product.id,
                token: context.read<AuthProvider>().token,
              ),
            )
          else if (isLoading && negotiations.isEmpty)
            _buildSectionLoading('Loading negotiation comments...')
          else if (negotiations.isEmpty)
            _buildSectionEmpty(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'No negotiations yet',
              subtitle:
                  'Buyer offers and counter-offer replies will appear here as a comment thread.',
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: negotiations.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (context, index) => _buildNegotiationCommentThread(
                product: product,
                negotiation: negotiations[index],
                currencyFmt: currencyFmt,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNegotiationCommentThread({
    required Product product,
    required Negotiation negotiation,
    required NumberFormat currencyFmt,
  }) {
    final entries = _resolveNegotiationEntries(product, negotiation);
    final root = entries.first;
    final replies =
        entries.length > 1 ? entries.sublist(1) : const <_ThreadComment>[];
    final isExpanded = _expandedNegotiationIds.contains(negotiation.id);
    final isAccepted = negotiation.status == NegotiationStatus.accepted;
    final canRespond = negotiation.status == NegotiationStatus.pending ||
        negotiation.status == NegotiationStatus.countered;
    final statusMeta = _getNegotiationStatusMeta(negotiation.status);
    final authProvider = context.watch<AuthProvider>();
    final isViewerFarmer = authProvider.userRole == UserRole.farmer ||
        (authProvider.currentUser?.id != null &&
            authProvider.currentUser!.id == product.farmerId);

    void toggleExpanded() {
      if (replies.isEmpty) return;
      setState(() {
        if (isExpanded) {
          _expandedNegotiationIds.remove(negotiation.id);
        } else {
          _expandedNegotiationIds.add(negotiation.id);
        }
      });
    }

    void openNegotiationDetails() {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => NegotiationDetailsScreen(
            negotiationId: negotiation.id,
            initialNegotiation: negotiation,
          ),
        ),
      ).then((_) {
        if (!mounted) return;
        context.read<NegotiationProvider>().fetchProductNegotiations(
              productId: product.id,
              token: context.read<AuthProvider>().token,
            );
      });
    }

    String? formatQty(_ThreadComment item) {
      if (item.quantity == null || item.quantity! <= 0) return null;
      return '${_formatQuantity(item.quantity!)} ${product.unit}';
    }

    String? formatTotal(_ThreadComment item) {
      if (item.quantity == null || item.quantity! <= 0) return null;
      return currencyFmt.format(item.amount * item.quantity!);
    }

    Widget? buildAcceptedSummary() {
      if (!isAccepted) return null;
      final acceptedEntry = entries.last;
      final acceptedQty =
          (acceptedEntry.quantity != null && acceptedEntry.quantity! > 0)
              ? acceptedEntry.quantity!
              : (negotiation.quantity != null && negotiation.quantity! > 0)
                  ? negotiation.quantity!
                  : (product.quantity > 0 ? product.quantity : 0.0);
      final acceptedPrice = acceptedEntry.amount;
      final acceptedTotal = acceptedQty > 0 ? acceptedPrice * acceptedQty : acceptedPrice;

      return Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF3),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.verified_rounded,
                  size: 14,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 5),
                Text(
                  'Accepted Deal',
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _buildOfferMetricItem(
                    label: 'Accepted Price',
                    value: '${currencyFmt.format(acceptedPrice)} / ${product.unit}',
                    valueColor: AppColors.primaryDark,
                  ),
                ),
                if (acceptedQty > 0) ...[
                  Container(
                    width: 1,
                    height: 26,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: AppColors.primary.withValues(alpha: 0.22),
                  ),
                  Expanded(
                    child: _buildOfferMetricItem(
                      label: 'Accepted Qty',
                      value: '${_formatQuantity(acceptedQty)} ${product.unit}',
                      valueColor: const Color(0xFF0F172A),
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 26,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: AppColors.primary.withValues(alpha: 0.22),
                  ),
                  Expanded(
                    child: _buildOfferMetricItem(
                      label: 'Total Amount',
                      value: currencyFmt.format(acceptedTotal),
                      valueColor: AppColors.primaryDark,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    }

    Widget? buildItemActions(_ThreadComment comment) {
      if (!canRespond) return null;
      final showForSeller = isViewerFarmer && !comment.isFarmer;
      final showForBuyer = !isViewerFarmer && comment.isFarmer;
      if (!showForSeller && !showForBuyer) return null;

      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _buildCommentActionChip(
              icon: Icons.check_circle_outline_rounded,
              label: 'Accept',
              color: AppColors.primary,
              onTap: () => _handleAcceptNegotiation(product, negotiation),
            ),
            _buildCommentActionChip(
              icon: Icons.close_rounded,
              label: 'Decline',
              color: AppColors.error,
              onTap: () => _handleRejectNegotiation(product, negotiation),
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
        border: Border.all(
          color: isAccepted
              ? AppColors.primary.withValues(alpha: 0.4)
              : const Color(0xFFE2E8F0),
        ),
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
          // Root Comment (tap conversation to expand/collapse replies)
          InkWell(
            onTap: replies.isNotEmpty ? toggleExpanded : openNegotiationDetails,
            borderRadius: BorderRadius.circular(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCommentAvatar(
                  avatarUrl: root.avatarUrl,
                  name: root.authorName,
                  accentColor: root.isFarmer
                      ? AppColors.primary
                      : const Color(0xFF1565C0),
                  radius: 19,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildCommentBubble(
                    authorName: root.authorName,
                    roleLabel: root.isFarmer ? 'Farmer' : 'Buyer',
                    roleIcon: root.isFarmer
                        ? Icons.agriculture_rounded
                        : Icons.shopping_bag_outlined,
                    roleColor: root.isFarmer
                        ? AppColors.primary
                        : const Color(0xFF1565C0),
                    statusLabel: statusMeta.label,
                    statusColor: statusMeta.color,
                    timestamp: root.createdAt,
                    priceText:
                        '${currencyFmt.format(root.amount)} / ${product.unit}',
                    quantityText: formatQty(root),
                    totalAmountText: formatTotal(root),
                    note: root.note,
                    isRoot: true,
                    bubbleColor: const Color(0xFFF8FAFC),
                    extraContent: buildAcceptedSummary(),
                    footer: replies.isEmpty ? buildItemActions(root) : null,
                  ),
                ),
              ],
            ),
          ),

          // Expand / Collapse Thread Replies Trigger
          if (replies.isNotEmpty) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: toggleExpanded,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: const Color(0xFF1565C0),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isExpanded
                          ? 'Hide ${replies.length} ${replies.length == 1 ? 'reply' : 'replies'}'
                          : 'View ${replies.length} ${replies.length == 1 ? 'reply' : 'replies'}',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1565C0),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          // Nested Replies with left thread rail (expanded when thread is tapped)
          if (replies.isNotEmpty && isExpanded) ...[
            const SizedBox(height: 10),
            Container(
              margin: const EdgeInsets.only(left: 18),
              padding: const EdgeInsets.only(left: 12),
              decoration: const BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: Color(0xFFD0D9E3),
                    width: 2,
                  ),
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
                        _buildCommentAvatar(
                          avatarUrl: reply.avatarUrl,
                          name: reply.authorName,
                          accentColor: reply.isFarmer
                              ? AppColors.primary
                              : const Color(0xFF1565C0),
                          radius: 14,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildCommentBubble(
                            authorName: reply.authorName,
                            roleLabel: reply.isFarmer ? 'Farmer' : 'Buyer',
                            roleIcon: reply.isFarmer
                                ? Icons.agriculture_rounded
                                : Icons.shopping_bag_outlined,
                            roleColor: reply.isFarmer
                                ? AppColors.primary
                                : const Color(0xFF1565C0),
                            timestamp: reply.createdAt,
                            priceText:
                                '${currencyFmt.format(reply.amount)} / ${product.unit}',
                            quantityText: formatQty(reply),
                            totalAmountText: formatTotal(reply),
                            note: reply.note,
                            isRoot: false,
                            bubbleColor: reply.isFarmer
                                ? const Color(0xFFF2F8F3)
                                : const Color(0xFFF1F6FD),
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

          const SizedBox(height: 12),
          // Comment-style action row: Reply & View Negotiation Details
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (canRespond)
                      _buildCommentActionChip(
                        icon: Icons.reply_rounded,
                        label: 'Reply',
                        color: const Color(0xFF1565C0),
                        onTap: () => _openNegotiationReplySheet(
                          product,
                          negotiation,
                        ),
                      ),
                    _buildCommentActionChip(
                      icon: Icons.open_in_new_rounded,
                      label: 'View Details',
                      color: const Color(0xFF334155),
                      onTap: openNegotiationDetails,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<_ThreadComment> _resolveNegotiationEntries(
    Product product,
    Negotiation negotiation,
  ) {
    final buyerName = negotiation.buyerName?.isNotEmpty == true
        ? negotiation.buyerName!
        : 'Buyer';
    final farmerName = negotiation.farmerName?.isNotEmpty == true
        ? negotiation.farmerName!
        : (product.farmerName?.isNotEmpty == true
            ? product.farmerName!
            : 'Farmer');
    final fallbackQty = (negotiation.quantity != null &&
            negotiation.quantity! > 0)
        ? negotiation.quantity
        : (product.quantity > 0 ? product.quantity : null);

    if (negotiation.offers.isNotEmpty) {
      final sorted = List<NegotiationOffer>.from(negotiation.offers)
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

      return sorted.map((offer) {
        final isFarmer = (negotiation.farmerId.isNotEmpty &&
                offer.senderId == negotiation.farmerId) ||
            offer.senderRole?.toLowerCase() == 'farmer';
        return _ThreadComment(
          authorName: offer.senderName?.isNotEmpty == true
              ? offer.senderName!
              : (isFarmer ? farmerName : buyerName),
          avatarUrl: offer.senderAvatar?.isNotEmpty == true
              ? offer.senderAvatar
              : (isFarmer
                  ? (negotiation.farmerAvatarUrl ?? product.farmerAvatarUrl)
                  : negotiation.buyerAvatarUrl),
          isFarmer: isFarmer,
          amount: offer.amount,
          quantity: (offer.quantity != null && offer.quantity! > 0)
              ? offer.quantity
              : fallbackQty,
          note: offer.note,
          createdAt: offer.createdAt,
        );
      }).toList();
    }

    final initialAmount =
        negotiation.initialAmount ?? negotiation.offerPrice ?? product.minimumPrice;
    final list = <_ThreadComment>[
      _ThreadComment(
        authorName: buyerName,
        avatarUrl: negotiation.buyerAvatarUrl,
        isFarmer: false,
        amount: initialAmount,
        quantity: fallbackQty,
        note: negotiation.message,
        createdAt: negotiation.createdAt ?? DateTime.now(),
      ),
    ];

    if (negotiation.counterPrice != null &&
        negotiation.counterPrice != initialAmount) {
      list.add(
        _ThreadComment(
          authorName: farmerName,
          avatarUrl: negotiation.farmerAvatarUrl ?? product.farmerAvatarUrl,
          isFarmer: true,
          amount: negotiation.counterPrice!,
          quantity: fallbackQty,
          note: negotiation.latestOffer?.note,
          createdAt: negotiation.updatedAt ??
              negotiation.createdAt ??
              DateTime.now(),
        ),
      );
    }

    return list;
  }

  Widget _buildBidsCommentsSection(
    Product product,
    NumberFormat currencyFmt,
  ) {
    final demandProvider = context.watch<DemandProvider>();
    final bids = demandProvider.getProductBids(product.id);
    final isLoading = demandProvider.isProductBidsLoading;
    final error = demandProvider.productBidsError;
    final highestBid = bids.isNotEmpty ? bids.first : null;

    return _buildSectionCard(
      icon: Icons.gavel_rounded,
      iconColor: const Color(0xFFE65100),
      title: 'Auction Bids & Comments',
      countLabel: '${bids.length} ${bids.length == 1 ? 'bid' : 'bids'}',
      isLoading: isLoading,
      onRefresh: () => demandProvider.fetchProductBids(
        productId: product.id,
        token: context.read<AuthProvider>().token,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (bids.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFFFFB300).withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'HIGHEST BID',
                        style: GoogleFonts.outfit(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFE65100),
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${currencyFmt.format(highestBid!.amount)} / ${product.unit}',
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'EST. TOTAL',
                        style: GoogleFonts.outfit(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textSecondary,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currencyFmt.format(highestBid.amount * product.quantity),
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF2E7D32),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (error != null && bids.isEmpty)
            _buildSectionError(
              message: error,
              onRetry: () => demandProvider.fetchProductBids(
                productId: product.id,
                token: context.read<AuthProvider>().token,
              ),
            )
          else if (isLoading && bids.isEmpty)
            _buildSectionLoading('Loading auction bids...')
          else if (bids.isEmpty)
            _buildSectionEmpty(
              icon: Icons.gavel_rounded,
              title: 'No bids placed yet',
              subtitle:
                  'Buyer bids on this auction will appear here as live bid comments.',
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: bids.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _buildBidCommentItem(
                product: product,
                bid: bids[index],
                rank: index + 1,
                currencyFmt: currencyFmt,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBidCommentItem({
    required Product product,
    required Bid bid,
    required int rank,
    required NumberFormat currencyFmt,
  }) {
    final isTop = rank == 1 || bid.isWinning == true;
    final bidderName = bid.bidderName?.isNotEmpty == true
        ? bid.bidderName!
        : (bid.buyerId.isNotEmpty
            ? 'Buyer ${bid.buyerId.length > 6 ? bid.buyerId.substring(0, 6) : bid.buyerId}'
            : 'Bidder');
    final totalAmount = bid.amount * product.quantity;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCommentAvatar(
          avatarUrl: bid.bidderAvatarUrl,
          name: bidderName,
          accentColor: isTop ? const Color(0xFFE65100) : Colors.blueGrey,
          radius: 18,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildCommentBubble(
            authorName: bidderName,
            roleLabel: isTop ? 'Leading Bid' : 'Bidder #$rank',
            roleIcon: Icons.gavel_rounded,
            roleColor: isTop ? const Color(0xFFE65100) : Colors.blueGrey,
            statusLabel: (bid.status ?? 'active').toUpperCase(),
            statusColor: isTop ? AppColors.success : Colors.grey.shade600,
            timestamp: bid.createdAt,
            priceText: '${currencyFmt.format(bid.amount)} / ${product.unit}',
            note:
                'Placed an auction bid of ${currencyFmt.format(bid.amount)}/${product.unit} (Est. total ${currencyFmt.format(totalAmount)})',
            isRoot: true,
            highlight: isTop,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String countLabel,
    required bool isLoading,
    required VoidCallback onRefresh,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  countLabel,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: iconColor,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              if (isLoading)
                const Padding(
                  padding: EdgeInsets.all(8.0),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  ),
                )
              else
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 19),
                  color: AppColors.textSecondary,
                  tooltip: 'Refresh',
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                  onPressed: onRefresh,
                ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _buildCommentAvatar({
    required String? avatarUrl,
    required String name,
    required Color accentColor,
    required double radius,
  }) {
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      return Container(
        width: radius * 2,
        height: radius * 2,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: accentColor.withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        child: ClipOval(
          child: ProductImageView(
            imageUrl: avatarUrl,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            fallbackIcon: Icons.person_outline_rounded,
          ),
        ),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: accentColor.withValues(alpha: 0.14),
      child: Text(
        initial,
        style: GoogleFonts.outfit(
          fontSize: radius * 0.78,
          fontWeight: FontWeight.bold,
          color: accentColor,
        ),
      ),
    );
  }

  Widget _buildCommentBubble({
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
    bool highlight = false,
    Color? bubbleColor,
    Widget? extraContent,
    Widget? footer,
  }) {
    final bgColor = highlight
        ? const Color(0xFFFFFBF2)
        : (bubbleColor ??
            (isRoot ? const Color(0xFFF6F8FA) : const Color(0xFFF9FBFD)));

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isRoot ? 13 : 11,
        vertical: isRoot ? 11 : 9,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlight
              ? const Color(0xFFFFB300).withValues(alpha: 0.45)
              : const Color(0xFFE3E8EF),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Full Author Name (wraps cleanly, never truncated) + Timestamp
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  authorName,
                  style: GoogleFonts.outfit(
                    fontSize: isRoot ? 14.5 : 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                    height: 1.25,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  _formatRelativeTime(timestamp),
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Row 2: Role badge (always 100% visible) + Status badge + Offer price pill
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: roleColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: roleColor.withValues(alpha: 0.25)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(roleIcon, size: 11.5, color: roleColor),
                    const SizedBox(width: 4),
                    Text(
                      roleLabel,
                      style: GoogleFonts.outfit(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: roleColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (statusLabel != null && statusColor != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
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
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
              if (quantityText == null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.22),
                    ),
                  ),
                  child: Text(
                    priceText,
                    style: GoogleFonts.outfit(
                      fontSize: isRoot ? 12.5 : 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
            ],
          ),

          if (quantityText != null) ...[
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
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],

          if (extraContent != null) extraContent,

          if (note != null && note.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              note.trim(),
              style: GoogleFonts.outfit(
                fontSize: isRoot ? 13.5 : 13,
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
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  String _formatQuantity(double qty) {
    return qty % 1 == 0 ? qty.toStringAsFixed(0) : qty.toStringAsFixed(2);
  }

  Widget _buildCommentActionChip({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionLoading(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: Column(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionError({
    required String message,
    required VoidCallback onRetry,
  }) {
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
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: Colors.red.shade900,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionEmpty({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Icon(icon, size: 30, color: Colors.grey.shade400),
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openNegotiationReplySheet(
    Product product,
    Negotiation negotiation,
  ) async {
    final ok = await AuthGuard.ensureAuthenticated(
      context,
      actionName: 'reply to this negotiation',
    );
    if (!ok || !mounted) return;

    final initialVal = negotiation.latestOffer?.amount ??
        negotiation.counterPrice ??
        negotiation.offerPrice ??
        product.minimumPrice;
    final amountController = TextEditingController(
      text: initialVal % 1 == 0
          ? initialVal.toStringAsFixed(0)
          : initialVal.toStringAsFixed(2),
    );
    final initialQty = negotiation.quantity ??
        negotiation.latestOffer?.quantity ??
        (product.quantity > 0 ? product.quantity : null);
    final quantityController = TextEditingController(
      text: (initialQty != null && initialQty > 0)
          ? (initialQty % 1 == 0
              ? initialQty.toStringAsFixed(0)
              : initialQty.toStringAsFixed(2))
          : '',
    );
    final noteController = TextEditingController();
    bool submitting = false;
    String? localError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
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
                    'Reply with Counter Offer',
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed:
                        submitting ? null : () => Navigator.pop(sheetCtx),
                  ),
                ],
              ),
              if (localError != null) ...[
                const SizedBox(height: 6),
                Text(
                  localError!,
                  style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: amountController,
                enabled: !submitting,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  prefixText: '৳ ',
                  suffixText: '/ ${product.unit}',
                  labelText: 'Counter Offer Price',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: quantityController,
                enabled: !submitting,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  suffixText: product.unit,
                  labelText: 'Quantity (Optional)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                enabled: !submitting,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Reply Comment',
                  hintText: 'Write a note for the buyer...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          final parsed =
                              double.tryParse(amountController.text.trim());
                          if (parsed == null || parsed <= 0) {
                            setSheetState(
                              () => localError =
                                  'Please enter a valid counter price.',
                            );
                            return;
                          }
                          final qtyText = quantityController.text.trim();
                          double? parsedQty;
                          if (qtyText.isNotEmpty) {
                            parsedQty = double.tryParse(qtyText);
                            if (parsedQty == null || parsedQty <= 0) {
                              setSheetState(
                                () => localError =
                                    'Please enter a valid quantity.',
                              );
                              return;
                            }
                          }
                          setSheetState(() {
                            submitting = true;
                            localError = null;
                          });
                          try {
                            final authProv = context.read<AuthProvider>();
                            final token = authProv.token;
                            final currentUserId =
                                authProv.currentUser?.id ?? product.farmerId;
                            final negProv = context.read<NegotiationProvider>();
                            await negProv.submitOffer(
                              negotiationId: negotiation.id,
                              amount: parsed,
                              quantity: parsedQty,
                              note: noteController.text.trim(),
                              senderId: currentUserId,
                              recipientUserId: negotiation.buyerId.isNotEmpty
                                  ? negotiation.buyerId
                                  : null,
                              token: token,
                            );
                            await negProv.fetchProductNegotiations(
                              productId: product.id,
                              token: token,
                            );
                            if (!sheetCtx.mounted) return;
                            Navigator.pop(sheetCtx);
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Reply sent!'),
                                backgroundColor: AppColors.primary,
                              ),
                            );
                          } catch (e) {
                            if (!sheetCtx.mounted) return;
                            setSheetState(() {
                              submitting = false;
                              localError = e
                                  .toString()
                                  .replaceFirst('Exception: ', '');
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Send Reply',
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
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

  Future<void> _handleAcceptNegotiation(
    Product product,
    Negotiation negotiation,
  ) async {
    final ok = await AuthGuard.ensureAuthenticated(
      context,
      actionName: 'accept this negotiation',
    );
    if (!ok || !mounted) return;
    try {
      final authProv = context.read<AuthProvider>();
      final token = authProv.token;
      final currentUserId = authProv.currentUser?.id ?? product.farmerId;
      final negProv = context.read<NegotiationProvider>();
      await negProv.acceptNegotiationDeal(
        negotiationId: negotiation.id,
        senderId: currentUserId,
        recipientUserId:
            negotiation.buyerId.isNotEmpty ? negotiation.buyerId : null,
        actedByFarmer: true,
        buyerId: negotiation.buyerId,
        farmerId: product.farmerId,
        productName: product.productName,
        requiredAmount: negotiation.totalAmount,
        token: token,
      );
      await negProv.fetchProductNegotiations(
        productId: product.id,
        token: token,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Negotiation accepted!'),
          backgroundColor: AppColors.primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final errorMsg = e.toString().replaceFirst('Exception: ', '');
      final isInsufficient =
          NotificationService.isInsufficientBalanceError(errorMsg);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isInsufficient && negotiation.buyerId.isNotEmpty
                ? 'Buyer has insufficient wallet balance. Notification sent to buyer.'
                : errorMsg,
          ),
          backgroundColor:
              isInsufficient ? Colors.orange.shade800 : Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _handleRejectNegotiation(
    Product product,
    Negotiation negotiation,
  ) async {
    final ok = await AuthGuard.ensureAuthenticated(
      context,
      actionName: 'decline this negotiation',
    );
    if (!ok || !mounted) return;
    try {
      final authProv = context.read<AuthProvider>();
      final token = authProv.token;
      final currentUserId = authProv.currentUser?.id ?? product.farmerId;
      final negProv = context.read<NegotiationProvider>();
      await negProv.rejectNegotiationDeal(
        negotiationId: negotiation.id,
        senderId: currentUserId,
        recipientUserId:
            negotiation.buyerId.isNotEmpty ? negotiation.buyerId : null,
        actedByFarmer: true,
        token: token,
      );
      await negProv.fetchProductNegotiations(
        productId: product.id,
        token: token,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Negotiation declined.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  String _formatRelativeTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    final diff = DateTime.now().difference(local);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('dd MMM, hh:mm a').format(local);
  }

  ({String label, Color color}) _getNegotiationStatusMeta(
    NegotiationStatus status,
  ) {
    switch (status) {
      case NegotiationStatus.pending:
        return (label: 'PENDING', color: const Color(0xFFFFA000));
      case NegotiationStatus.countered:
        return (label: 'COUNTERED', color: const Color(0xFF1976D2));
      case NegotiationStatus.accepted:
        return (label: 'ACCEPTED', color: AppColors.success);
      case NegotiationStatus.rejected:
        return (label: 'DECLINED', color: AppColors.error);
    }
  }

  Widget _buildGalleryStrip(List<String> images) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'All Product Images (${images.length})',
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 74,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final isSelected = index == _currentImageIndex;
                return GestureDetector(
                  onTap: () {
                    _pageController.animateToPage(
                      index,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    );
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? AppColors.primary : Colors.grey.shade300,
                        width: isSelected ? 2.5 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: ProductImageView(
                        imageUrl: images[index],
                        width: 70,
                        height: 70,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }



  // ─── Bottom Action Bar ───────────────────────────────────────────────────────

  Widget _buildBottomActionBar(Product product) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _navigateToEdit(product),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(
                    'Edit Listing',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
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

  Future<void> _navigateToEdit(Product product) async {
    final ok = await AuthGuard.ensureAuthenticated(
      context,
      requiredRole: UserRole.farmer,
      actionName: 'edit this product listing',
    );
    if (!ok || !mounted) return;

    final currentUser = context.read<AuthProvider>().currentUser;
    if (currentUser != null &&
        product.farmerId.isNotEmpty &&
        currentUser.id != product.farmerId &&
        currentUser.role != UserRole.admin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You can only edit your own product listings.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditProductScreen(product: product),
      ),
    ).then((result) {
      if (result == 'deleted' && mounted) {
        Navigator.of(context).pop();
      } else {
        _loadProductDetails();
      }
    });
  }

  // ─── Badges & Meta Helpers ───────────────────────────────────────────────────

  Widget _buildStatusPill({required String label, required bool isActive}) {
    final color = isActive ? AppColors.success : Colors.grey.shade600;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge({
    required String label,
    required Color bg,
    required Color fg,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(String category) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text(
        category.toUpperCase(),
        style: GoogleFonts.outfit(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Colors.grey.shade800,
        ),
      ),
    );
  }

  _TradeMeta _getTradeMeta(TradeType type) {
    switch (type) {
      case TradeType.auction:
        return const _TradeMeta(
          'AUCTION',
          Color(0xFFFFF3E0),
          Color(0xFFE65100),
          Icons.gavel_rounded,
        );
      case TradeType.negotiation:
        return const _TradeMeta(
          'NEGOTIATE',
          Color(0xFFE3F2FD),
          Color(0xFF0D47A1),
          Icons.handshake_outlined,
        );
      case TradeType.both:
        return const _TradeMeta(
          'HYBRID (BOTH)',
          Color(0xFFE0F2F1),
          Color(0xFF004D40),
          Icons.all_inclusive_rounded,
        );
    }
  }

  // ─── Loading & Error Screens ─────────────────────────────────────────────────

  Widget _buildLoadingScreen() {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const BackButton(color: Colors.black87),
      ),
      body: const DetailPageShimmer(),
    );
  }

  Widget _buildErrorScreen(String error) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const BackButton(color: Colors.black87),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.error_outline_rounded,
                  size: 48,
                  color: Colors.red.shade600,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Could not load product',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                error,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _loadProductDetails,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
                icon: const Icon(Icons.refresh_rounded),
                label: Text(
                  'Try Again',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotFoundScreen() {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const BackButton(color: Colors.black87),
      ),
      body: Center(
        child: Text(
          'Product not found',
          style: GoogleFonts.outfit(
            fontSize: 16,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _TradeMeta {
  final String label;
  final Color bg;
  final Color fg;
  final IconData icon;

  const _TradeMeta(this.label, this.bg, this.fg, this.icon);
}

class _ThreadComment {
  final String authorName;
  final String? avatarUrl;
  final bool isFarmer;
  final double amount;
  final double? quantity;
  final String? note;
  final DateTime createdAt;

  const _ThreadComment({
    required this.authorName,
    this.avatarUrl,
    required this.isFarmer,
    required this.amount,
    this.quantity,
    this.note,
    required this.createdAt,
  });
}
