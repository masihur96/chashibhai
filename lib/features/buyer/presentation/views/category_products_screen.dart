import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/app_shimmer.dart';
import '../../../../core/presentation/widgets/custom_search_bar.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/presentation/widgets/product_card.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/auth_guard.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../farmer/presentation/views/product_detail_screen.dart';
import '../state/product_provider.dart';
import './product_details.dart';

class CategoryProductsScreen extends StatefulWidget {
  final String category;
  final VoidCallback? onOpenDrawer;

  const CategoryProductsScreen({
    super.key,
    required this.category,
    this.onOpenDrawer,
  });

  @override
  State<CategoryProductsScreen> createState() => _CategoryProductsScreenState();
}

class _CategoryProductsScreenState extends State<CategoryProductsScreen> {
  late String _selectedCategory;
  String _searchQuery = '';
  String _selectedTradeType = 'All';
  String _selectedSort = 'Newest';
  bool _isFilterExpanded = false;

  int get _activeFilterCount =>
      (_selectedCategory != 'All' ? 1 : 0) +
      (_selectedTradeType != 'All' ? 1 : 0);

  static const List<String> _categories = [
    'All',
    'Vegetables',
    'Fruits',
    'Grains',
    'Rice',
    'Spices',
  ];

  static const List<String> _tradeTypes = [
    'All',
    'Auction',
    'Negotiation',
  ];

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.category;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshProducts();
    });
  }

  Future<void> _refreshProducts() async {
    if (!mounted) return;
    String? token;
    try {
      token = context.read<AuthProvider>().token;
    } catch (_) {}
    if (token == null || token.isEmpty) {
      try {
        token = await StorageService().getAccessToken();
      } catch (_) {}
    }
    if (!mounted) return;
    await context.read<ProductProvider>().fetchAvailableProducts(
          page: 1,
          limit: 40,
          token: token,
        );
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = context.watch<ProductProvider>();
    final currentUser = context.watch<AuthProvider>().currentUser;
    final categoryProducts =
        productProvider.getProductsByCategory(_selectedCategory);
    final isLoading = productProvider.isAvailableProductsLoading;
    final error = productProvider.availableProductsError;
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 0);

    final filteredProducts = categoryProducts.where((p) {
      final q = _searchQuery.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          p.productName.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          (p.farmerName?.toLowerCase().contains(q) ?? false);
      final matchesTradeType = _selectedTradeType == 'All' ||
          (_selectedTradeType == 'Auction' &&
              (p.tradeType == TradeType.auction ||
                  p.tradeType == TradeType.both)) ||
          (_selectedTradeType == 'Negotiation' &&
              (p.tradeType == TradeType.negotiation ||
                  p.tradeType == TradeType.both));
      return matchesQuery && matchesTradeType;
    }).toList();

    filteredProducts.sort((a, b) {
      switch (_selectedSort) {
        case 'Price Low':
          return a.minimumPrice.compareTo(b.minimumPrice);
        case 'Price High':
          return b.minimumPrice.compareTo(a.minimumPrice);
        case 'Quantity':
          return b.quantity.compareTo(a.quantity);
        default:
          return b.startTime.compareTo(a.startTime);
      }
    });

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
        title: Text(
          _selectedCategory == 'All'
              ? 'All Products'
              : '$_selectedCategory Supplies',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Sort Products',
            icon: const Icon(Icons.sort_rounded),
            onSelected: (value) => setState(() => _selectedSort = value),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'Newest', child: Text('Newest First')),
              PopupMenuItem(value: 'Price Low', child: Text('Price: Low to High')),
              PopupMenuItem(value: 'Price High', child: Text('Price: High to Low')),
              PopupMenuItem(value: 'Quantity', child: Text('Largest Quantity')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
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
                      child: CustomSearchBar(
                        hintText: 'Search products by name, farmer, or category...',
                        onChanged: (value) =>
                            setState(() => _searchQuery = value),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _buildFilterToggleButton(),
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
                              'Category',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (_activeFilterCount > 0)
                              TextButton(
                                onPressed: () => setState(() {
                                  _selectedCategory = 'All';
                                  _selectedTradeType = 'All';
                                }),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.primary,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(
                                  'Clear all',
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
                          height: 34,
                          child: ListView.separated(
                            padding: EdgeInsets.zero,
                            scrollDirection: Axis.horizontal,
                            itemCount: _categories.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, index) {
                              final cat = _categories[index];
                              final selected = _selectedCategory == cat;
                              return ChoiceChip(
                                label: Text(cat),
                                selected: selected,
                                onSelected: (_) =>
                                    setState(() => _selectedCategory = cat),
                                selectedColor: AppColors.primary,
                                backgroundColor: Colors.grey.shade100,
                                side: BorderSide(
                                  color: selected
                                      ? AppColors.primary
                                      : Colors.grey.shade300,
                                ),
                                labelStyle: GoogleFonts.outfit(
                                  fontSize: 12,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: selected
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                                showCheckmark: false,
                                visualDensity: VisualDensity.compact,
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Text(
                              'Type:',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: _tradeTypes.map((type) {
                                    final selected = _selectedTradeType == type;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: FilterChip(
                                        label: Text(type),
                                        selected: selected,
                                        onSelected: (_) => setState(
                                          () => _selectedTradeType = type,
                                        ),
                                        selectedColor:
                                            AppColors.primary.withValues(
                                          alpha: 0.14,
                                        ),
                                        backgroundColor: Colors.white,
                                        side: BorderSide(
                                          color: selected
                                              ? AppColors.primary
                                              : Colors.grey.shade300,
                                        ),
                                        labelStyle: GoogleFonts.outfit(
                                          fontSize: 11.5,
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: selected
                                              ? AppColors.primary
                                              : AppColors.textSecondary,
                                        ),
                                        showCheckmark: false,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                          ],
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
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _refreshProducts,
              child: isLoading && productProvider.products.isEmpty
                  ? const ProductGridShimmer(
                      itemCount: 6,
                      showBidButton: true,
                      padding: EdgeInsets.fromLTRB(16, 16, 16, 90),
                    )
                  : error != null && productProvider.products.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 80),
                            EmptyStateWidget(
                              icon: Icons.cloud_off_rounded,
                              title: 'Could not load products',
                              subtitle: error,
                              action: ElevatedButton(
                                onPressed: _refreshProducts,
                                child: const Text('Retry'),
                              ),
                            ),
                          ],
                        )
                      : filteredProducts.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                const SizedBox(height: 80),
                                Padding(
                                  padding: const EdgeInsets.all(24.0),
                                  child: EmptyStateWidget(
                                    icon: Icons.inventory_2_outlined,
                                    title: 'No Products Found',
                                    subtitle: _selectedCategory == 'All'
                                        ? 'No agricultural supplies match your current search or filters.'
                                        : 'No products found under "$_selectedCategory". Try another category.',
                                  ),
                                ),
                              ],
                            )
                          : CustomScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              slivers: [
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    14,
                                    16,
                                    90,
                                  ),
                                  sliver: SliverGrid(
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      childAspectRatio: 0.65,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                    ),
                                    delegate: SliverChildBuilderDelegate(
                                      (context, index) {
                                        final product = filteredProducts[index];
                                        final isOwner = currentUser != null &&
                                            currentUser.id == product.farmerId;
                                        return ProductCard(
                                          product: product,
                                          currencyFormat: currencyFormat,
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => isOwner
                                                    ? ProductDetailScreen(
                                                        productId: product.id,
                                                        initialProduct: product,
                                                      )
                                                    : ProductDetailsScreen(
                                                        product: product,
                                                      ),
                                              ),
                                            ).then((_) => _refreshProducts());
                                          },
                                          onBidTap: !isOwner &&
                                                  product.tradeType !=
                                                      TradeType.negotiation
                                              ? () async {
                                                  final ok = await AuthGuard
                                                      .ensureAuthenticated(
                                                    context,
                                                    requiredRole:
                                                        UserRole.buyer,
                                                    actionName: 'place a bid',
                                                  );
                                                  if (!ok || !context.mounted) {
                                                    return;
                                                  }
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          ProductDetailsScreen(
                                                        product: product,
                                                      ),
                                                    ),
                                                  ).then(
                                                    (_) => _refreshProducts(),
                                                  );
                                                }
                                              : null,
                                        );
                                      },
                                      childCount: filteredProducts.length,
                                    ),
                                  ),
                                ),
                              ],
                            ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterToggleButton() {
    final activeCount = _activeFilterCount;
    final highlighted = _isFilterExpanded || activeCount > 0;

    return Tooltip(
      message: _isFilterExpanded ? 'Hide Filters' : 'Show Filters',
      child: Material(
        color: highlighted ? AppColors.primary : const Color(0xFFF4F6F8),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () => setState(() => _isFilterExpanded = !_isFilterExpanded),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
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
}
