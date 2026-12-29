import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/app_shimmer.dart';
import '../../../../core/presentation/widgets/custom_search_bar.dart';
import '../../../../core/presentation/widgets/demand_card.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/auth_guard.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../advertisement/data/models/advertisement_model.dart';
import '../../../advertisement/presentation/providers/advertisement_provider.dart';
import '../../../advertisement/presentation/widgets/advertisement_banner_carousel.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../buyer/presentation/state/demand_provider.dart';
import '../../../buyer/presentation/views/my_demands_screen.dart';
import './demand_details_screen.dart';
import './widgets/submit_demand_offer_sheet.dart';

class DemandMarketplaceScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const DemandMarketplaceScreen({super.key, this.onOpenDrawer});

  @override
  State<DemandMarketplaceScreen> createState() =>
      _DemandMarketplaceScreenState();
}

class _DemandMarketplaceScreenState extends State<DemandMarketplaceScreen> {
  String _searchQuery = '';
  String _selectedCategory = 'All';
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

  static const Map<String, List<String>> _categoryKeywords = {
    'Vegetables': [
      'vegetable',
      'potato',
      'onion',
      'tomato',
      'brinjal',
      'eggplant',
      'cabbage',
      'cauliflower',
      'carrot',
      'cucumber',
      'gourd',
      'bean',
      'spinach',
      'pumpkin',
      'radish',
      'okra',
      'alu',
      'peyaj',
    ],
    'Fruits': [
      'fruit',
      'mango',
      'banana',
      'litchi',
      'lychee',
      'jackfruit',
      'guava',
      'papaya',
      'pineapple',
      'watermelon',
      'orange',
      'lemon',
      'apple',
      'am',
    ],
    'Grains': [
      'grain',
      'wheat',
      'maize',
      'corn',
      'lentil',
      'dal',
      'pulse',
      'mustard',
      'jute',
      'sesame',
      'barley',
      'gram',
    ],
    'Rice': [
      'rice',
      'paddy',
      'boro',
      'aman',
      'aus',
      'miniket',
      'nazirshail',
      'chinigura',
      'basmati',
      'dhan',
      'chal',
    ],
    'Spices': [
      'spice',
      'chili',
      'chilli',
      'garlic',
      'ginger',
      'turmeric',
      'coriander',
      'cumin',
      'pepper',
      'cardamom',
      'cinnamon',
      'morich',
      'roshun',
      'ada',
      'holud',
    ],
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshDemands();
    });
  }

  Future<void> _refreshDemands() async {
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
    await Future.wait([
      context.read<DemandProvider>().fetchDemands(
            status: 'active',
            page: 1,
            limit: 40,
            token: token,
          ),
      context.read<AdvertisementProvider>().fetchPublicAdvertisements(
            type: AdvertisementType.demand,
            page: 1,
            limit: 10,
            token: token,
          ),
    ]);
  }

  bool _matchesCategory(DemandPost demand) {
    if (_selectedCategory == 'All') return true;
    final lowerName = demand.productName.toLowerCase();
    if (lowerName.contains(_selectedCategory.toLowerCase())) return true;
    final keywords = _categoryKeywords[_selectedCategory] ?? const [];
    return keywords.any((kw) => lowerName.contains(kw));
  }

  @override
  Widget build(BuildContext context) {
    final demandProvider = context.watch<DemandProvider>();
    final adProvider = context.watch<AdvertisementProvider>();
    final authProvider = context.watch<AuthProvider>();
    final currentUser = authProvider.currentUser;
    final demandAds = adProvider.demandAds;
    final allDemands = demandProvider.demands;
    final isLoading = demandProvider.isDemandsLoading;
    final error = demandProvider.demandsError;
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 0);

    final filteredDemands = allDemands.where((d) {
      final q = _searchQuery.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          d.productName.toLowerCase().contains(q) ||
          d.deliveryLocation.toLowerCase().contains(q) ||
          (d.buyerName?.toLowerCase().contains(q) ?? false);
      final matchesCategory = _matchesCategory(d);
      final matchesTradeType = _selectedTradeType == 'All' ||
          (_selectedTradeType == 'Auction' &&
              (d.tradeType == TradeType.auction ||
                  d.tradeType == TradeType.both)) ||
          (_selectedTradeType == 'Negotiation' &&
              (d.tradeType == TradeType.negotiation ||
                  d.tradeType == TradeType.both));
      return matchesQuery && matchesCategory && matchesTradeType;
    }).toList();

    filteredDemands.sort((a, b) {
      switch (_selectedSort) {
        case 'Price High':
          return b.callingPrice.compareTo(a.callingPrice);
        case 'Price Low':
          return a.callingPrice.compareTo(b.callingPrice);
        case 'Quantity':
          return b.quantity.compareTo(a.quantity);
        case 'Expiring Soon':
          return a.expiryTime.compareTo(b.expiryTime);
        default:
          final aDate = a.createdAt ?? a.expiryTime;
          final bDate = b.createdAt ?? b.expiryTime;
          return bDate.compareTo(aDate);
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
          'Demand Marketplace',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'My Demands',
            icon: const Icon(Icons.assignment_outlined),
            onPressed: () async {
              final ok = await AuthGuard.ensureAuthenticated(
                context,
                requiredRole: UserRole.buyer,
                actionName: 'view your posted demands',
              );
              if (!ok || !context.mounted) return;
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MyDemandsScreen()),
              ).then((_) => _refreshDemands());
            },
          ),
          PopupMenuButton<String>(
            tooltip: 'Sort Demands',
            icon: const Icon(Icons.sort_rounded),
            onSelected: (value) => setState(() => _selectedSort = value),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'Newest', child: Text('Newest First')),
              PopupMenuItem(value: 'Price High', child: Text('Price: High to Low')),
              PopupMenuItem(value: 'Price Low', child: Text('Price: Low to High')),
              PopupMenuItem(value: 'Quantity', child: Text('Largest Quantity')),
              PopupMenuItem(value: 'Expiring Soon', child: Text('Expiring Soon')),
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
                      child: Semantics(
                        label: 'Search Demands',
                        child: CustomSearchBar(
                          hintText: 'Search by crop, buyer, or location...',
                          onChanged: (value) =>
                              setState(() => _searchQuery = value),
                        ),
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
                                        selectedColor: const Color(
                                          0xFFE65100,
                                        ).withValues(alpha: 0.14),
                                        backgroundColor: Colors.white,
                                        side: BorderSide(
                                          color: selected
                                              ? const Color(0xFFE65100)
                                              : Colors.grey.shade300,
                                        ),
                                        labelStyle: GoogleFonts.outfit(
                                          fontSize: 11.5,
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: selected
                                              ? const Color(0xFFE65100)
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
              onRefresh: _refreshDemands,
              child: isLoading && allDemands.isEmpty
                  ? const DemandListShimmer(itemCount: 3)
                  : error != null && allDemands.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 80),
                            EmptyStateWidget(
                              icon: Icons.cloud_off_rounded,
                              title: 'Could not load demands',
                              subtitle: error,
                              action: ElevatedButton(
                                onPressed: _refreshDemands,
                                child: const Text('Retry'),
                              ),
                            ),
                          ],
                        )
                      : filteredDemands.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: const [
                                SizedBox(height: 80),
                                EmptyStateWidget(
                                  icon: Icons.campaign_outlined,
                                  title: 'No Demands Found',
                                  subtitle:
                                      'No demands match your current search or filters.',
                                ),
                              ],
                            )
                          : ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
                              itemCount:
                                  filteredDemands.length +
                                  (demandAds.isNotEmpty ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (demandAds.isNotEmpty && index == 0) {
                                  return AdvertisementBannerCarousel(
                                    advertisements: demandAds,
                                    compact: true,
                                    padding: const EdgeInsets.only(bottom: 14),
                                    onAfterNavigate: _refreshDemands,
                                  );
                                }
                                final demandIndex =
                                    demandAds.isNotEmpty ? index - 1 : index;
                                final demand = filteredDemands[demandIndex];
                                final isOwner = currentUser != null &&
                                    currentUser.id == demand.buyerId;
                                return Semantics(
                                  label: 'Demand Card ${demandIndex + 1}',
                                  child: DemandCard(
                                    demand: demand,
                                    currencyFormat: currencyFormat,
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => DemandDetailsScreen(
                                            demand: demand,
                                          ),
                                        ),
                                      ).then((_) => _refreshDemands());
                                    },
                                    onOfferTap: !isOwner &&
                                            demand.status == DemandStatus.active
                                        ? () async {
                                            final ok = await AuthGuard
                                                .ensureAuthenticated(
                                              context,
                                              requiredRole: UserRole.farmer,
                                              actionName:
                                                  'submit an offer to supply',
                                            );
                                            if (!ok || !context.mounted) return;
                                            showModalBottomSheet(
                                              context: context,
                                              isScrollControlled: true,
                                              shape:
                                                  const RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.vertical(
                                                  top: Radius.circular(24),
                                                ),
                                              ),
                                              builder: (_) =>
                                                  SubmitDemandOfferSheet(
                                                demand: demand,
                                                onOfferSubmitted:
                                                    _refreshDemands,
                                              ),
                                            );
                                          }
                                        : null,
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
