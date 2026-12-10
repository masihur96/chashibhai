import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../features/account/presentation/state/app_state_provider.dart';
import '../../../features/account/presentation/views/profile_screen.dart';
import '../../../features/admin/presentation/views/analytics_screen.dart';
import '../../../features/auth/presentation/state/auth_provider.dart';
import '../../../features/auth/presentation/views/login_screen.dart';
import '../../../features/buyer/presentation/state/demand_provider.dart';
import '../../../features/buyer/presentation/state/product_provider.dart';
import '../../../features/buyer/presentation/views/buyer_orders_screen.dart';
import '../../../features/buyer/presentation/views/category_products_screen.dart';
import '../../../features/buyer/presentation/views/demand_offers_screen.dart';
import '../../../features/buyer/presentation/views/my_bids_screen.dart';
import '../../../features/buyer/presentation/views/my_demands_screen.dart';
import '../../../features/buyer/presentation/views/negotiations_list_screen.dart';
import '../../../features/buyer/presentation/views/post_demand_screen.dart';
import '../../../features/buyer/presentation/views/product_details.dart';
import '../../../features/farmer/presentation/views/add_product_screen.dart';
import '../../../features/farmer/presentation/views/demand_details_screen.dart';
import '../../../features/farmer/presentation/views/demand_marketplace_screen.dart';
import '../../../features/farmer/presentation/views/product_detail_screen.dart';
import '../../../features/group/presentation/state/group_provider.dart';
import '../../../features/group/presentation/views/group_detail_screen.dart';
import '../../../features/group/presentation/views/groups_list_screen.dart';
import '../../../features/notification/presentation/state/notification_provider.dart';
import '../../../features/notification/presentation/views/notification_screen.dart';
import '../../models/models.dart';
import '../../theme/app_colors.dart';
import '../../utils/auth_guard.dart';
import '../../utils/localization.dart';
import '../../utils/storage_service.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/language_toggle_button.dart';
import '../../widgets/role_mode_switcher.dart';
import '../widgets/demand_card.dart';
import '../widgets/product_image_view.dart';

enum _MarketplaceSection { all, products, demands, groups }

/// Unified single-screen Marketplace View shared by both Buyer and Farmer modes.
/// Displays all active Buyer Demands, Farmer Products, and Buying Groups
/// in one clean, professional, and informative layout.
class UnifiedMarketplaceScreen extends StatefulWidget {
  const UnifiedMarketplaceScreen({super.key});

  @override
  State<UnifiedMarketplaceScreen> createState() =>
      _UnifiedMarketplaceScreenState();
}

class _UnifiedMarketplaceScreenState extends State<UnifiedMarketplaceScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey<_MarketplaceTabState> _marketplaceKey =
      GlobalKey<_MarketplaceTabState>();

  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final languageCode = context.watch<AppStateProvider>().appLocale;
    final isSellerMode = authProvider.browseRole == UserRole.farmer;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF4F6F8),
      drawer: const AppDrawer(),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _MarketplaceTab(
            key: _marketplaceKey,
            onOpenDrawer: _openDrawer,
            onSwitchToGroupsTab: () => setState(() => _currentIndex = 3),
          ),
          const DemandMarketplaceScreen(),
          const CategoryProductsScreen(category: 'All'),
          const GroupsListScreen(),
          isSellerMode ? const AnalyticsScreen() : const BuyerOrdersScreen(),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(languageCode, isSellerMode),
      floatingActionButton: _buildTabFab(context),
    );
  }

  void _openDrawer() {
    if (_scaffoldKey.currentState?.hasDrawer ?? false) {
      _scaffoldKey.currentState?.openDrawer();
      return;
    }
    Scaffold.maybeOf(context)?.openDrawer();
  }

  Widget _buildBottomNav(String languageCode, bool isSellerMode) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return GoogleFonts.outfit(
              fontSize: 10.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            );
          }),
        ),
        child: NavigationBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          selectedIndex: _currentIndex,
          indicatorColor: AppColors.primary.withValues(alpha: 0.12),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (index) =>
              setState(() => _currentIndex = index),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.storefront_outlined, size: 22),
              selectedIcon: Icon(
                Icons.storefront_rounded,
                color: AppColors.primary,
                size: 22,
              ),
              label: 'Market',
            ),
            const NavigationDestination(
              icon: Icon(Icons.campaign_outlined, size: 22),
              selectedIcon: Icon(
                Icons.campaign_rounded,
                color: AppColors.primary,
                size: 22,
              ),
              label: 'Demands',
            ),
            const NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined, size: 22),
              selectedIcon: Icon(
                Icons.inventory_2_rounded,
                color: AppColors.primary,
                size: 22,
              ),
              label: 'Products',
            ),
            const NavigationDestination(
              icon: Icon(Icons.groups_outlined, size: 22),
              selectedIcon: Icon(
                Icons.groups_rounded,
                color: AppColors.primary,
                size: 22,
              ),
              label: 'Groups',
            ),
            NavigationDestination(
              icon: Icon(
                isSellerMode
                    ? Icons.bar_chart_outlined
                    : Icons.receipt_long_outlined,
                size: 22,
              ),
              selectedIcon: Icon(
                isSellerMode
                    ? Icons.bar_chart_rounded
                    : Icons.receipt_long_rounded,
                color: AppColors.primary,
                size: 22,
              ),
              label: isSellerMode ? 'Analytics' : 'orders'.tr(languageCode),
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded, size: 22),
              selectedIcon: const Icon(
                Icons.person_rounded,
                color: AppColors.primary,
                size: 22,
              ),
              label: 'profile'.tr(languageCode),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _buildTabFab(BuildContext context) {
    if (_currentIndex == 1) {
      return FloatingActionButton.extended(
        heroTag: null,
        elevation: 4,
        backgroundColor: const Color(0xFFE65100),
        foregroundColor: Colors.white,
        onPressed: () async {
          final ok = await AuthGuard.ensureAuthenticated(
            context,
            requiredRole: UserRole.buyer,
            actionName: 'post a new demand',
          );
          if (!ok || !context.mounted) return;
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PostDemandScreen()),
          );
          _marketplaceKey.currentState?.refreshAll();
        },
        icon: const Icon(Icons.campaign_rounded, size: 18),
        label: Text(
          'Post Demand',
          style: GoogleFonts.outfit(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    if (_currentIndex == 2) {
      return FloatingActionButton.extended(
        heroTag: null,
        elevation: 4,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () async {
          final ok = await AuthGuard.ensureAuthenticated(
            context,
            requiredRole: UserRole.farmer,
            actionName: 'add a new product listing',
          );
          if (!ok || !context.mounted) return;
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddProductScreen()),
          );
          _marketplaceKey.currentState?.refreshAll();
        },
        icon: const Icon(Icons.add_box_rounded, size: 18),
        label: Text(
          'Add Product',
          style: GoogleFonts.outfit(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return null;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// UNIFIED MARKETPLACE TAB
// ─────────────────────────────────────────────────────────────────────────────

class _MarketplaceTab extends StatefulWidget {
  final VoidCallback onOpenDrawer;
  final VoidCallback onSwitchToGroupsTab;

  const _MarketplaceTab({
    super.key,
    required this.onOpenDrawer,
    required this.onSwitchToGroupsTab,
  });

  @override
  State<_MarketplaceTab> createState() => _MarketplaceTabState();
}

class _MarketplaceTabState extends State<_MarketplaceTab> {
  final TextEditingController _searchController = TextEditingController();
  _MarketplaceSection _activeSection = _MarketplaceSection.all;
  String _selectedCategory = 'All';

  static const List<String> _categories = [
    'All',
    'Vegetables',
    'Fruits',
    'Grains',
    'Rice',
    'Spices',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      refreshAll();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<String?> _resolveToken(AuthProvider authProvider) async {
    String? token = authProvider.token;
    if (token == null || token.isEmpty) {
      try {
        token = await StorageService().getAccessToken();
      } catch (_) {}
    }
    return token;
  }

  Future<void> refreshAll() async {
    if (!mounted) return;
    final authProvider = context.read<AuthProvider>();
    final token = await _resolveToken(authProvider);
    if (!mounted) return;

    final productProvider = context.read<ProductProvider>();
    final demandProvider = context.read<DemandProvider>();
    final groupProvider = context.read<GroupProvider>();

    final futures = <Future<dynamic>>[
      productProvider.fetchAvailableProducts(
        page: 1,
        limit: 30,
        token: token,
        fallbackToMock: true,
      ),
      demandProvider.fetchDemands(
        status: 'active',
        token: token,
        fallbackToMock: true,
      ),
      groupProvider.fetchGroups(token: token),
    ];

    if (authProvider.isAuthenticated &&
        authProvider.userRole == UserRole.farmer &&
        token != null &&
        token.isNotEmpty) {
      futures.add(
        productProvider.fetchMyProducts(
          page: 1,
          limit: 20,
          status: 'active',
          token: token,
        ),
      );
    }

    if (authProvider.isAuthenticated &&
        authProvider.userRole == UserRole.buyer &&
        token != null &&
        token.isNotEmpty) {
      futures.add(
        demandProvider.fetchMyDemands(
          page: 1,
          limit: 20,
          status: 'active',
          token: token,
        ),
      );
    }

    if (authProvider.isAuthenticated && token != null && token.isNotEmpty) {
      futures.add(groupProvider.fetchMyGroups(token: token));
    }

    await Future.wait(futures.map((f) => f.catchError((_) => null)));
  }

  List<Product> _filterProducts(List<Product> source) {
    final q = _searchController.text.trim().toLowerCase();
    return source.where((p) {
      final matchesCategory =
          _selectedCategory == 'All' ||
          p.category.toLowerCase() == _selectedCategory.toLowerCase() ||
          p.productName.toLowerCase().contains(_selectedCategory.toLowerCase());
      final matchesQuery =
          q.isEmpty ||
          p.productName.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
      return matchesCategory && matchesQuery;
    }).toList();
  }

  List<DemandPost> _filterDemands(List<DemandPost> source) {
    final q = _searchController.text.trim().toLowerCase();
    return source.where((d) {
      final matchesCategory =
          _selectedCategory == 'All' ||
          d.productName.toLowerCase().contains(_selectedCategory.toLowerCase());
      final matchesQuery =
          q.isEmpty ||
          d.productName.toLowerCase().contains(q) ||
          d.deliveryLocation.toLowerCase().contains(q) ||
          (d.buyerName?.toLowerCase().contains(q) ?? false);
      return matchesCategory && matchesQuery;
    }).toList();
  }

  List<BuyingGroup> _filterGroups(List<BuyingGroup> source) {
    final q = _searchController.text.trim().toLowerCase();
    return source.where((g) {
      final matchesCategory =
          _selectedCategory == 'All' ||
          g.category.toLowerCase() == _selectedCategory.toLowerCase() ||
          g.productName.toLowerCase().contains(_selectedCategory.toLowerCase());
      final matchesQuery =
          q.isEmpty ||
          g.name.toLowerCase().contains(q) ||
          g.productName.toLowerCase().contains(q) ||
          g.deliveryLocation.toLowerCase().contains(q);
      return matchesCategory && matchesQuery;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final productProvider = context.watch<ProductProvider>();
    final demandProvider = context.watch<DemandProvider>();
    final groupProvider = context.watch<GroupProvider>();
    final languageCode = context.watch<AppStateProvider>().appLocale;
    final fmt = NumberFormat.currency(symbol: '৳', decimalDigits: 0);

    final isSellerMode = authProvider.browseRole == UserRole.farmer;
    final products = _filterProducts(productProvider.products);
    final demands = _filterDemands(demandProvider.demands);
    final groups = _filterGroups(groupProvider.groups);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: refreshAll,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          _buildSliverHeader(context, authProvider, isSellerMode),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSearchBar(languageCode),
                      const SizedBox(height: 14),
                      _buildMarketplaceOverview(
                        productsCount: products.length,
                        demandsCount: demands.length,
                        groupsCount: groups.length,
                      ),
                      const SizedBox(height: 14),
                      _buildSectionSwitcher(
                        productsCount: products.length,
                        demandsCount: demands.length,
                        groupsCount: groups.length,
                      ),
                      const SizedBox(height: 12),
                      _buildCategoryChips(),
                      const SizedBox(height: 20),

                      // ── Buying Groups Section ──────────────────────────────
                      if (_activeSection == _MarketplaceSection.all ||
                          _activeSection == _MarketplaceSection.groups) ...[
                        _buildGroupsSection(
                          context,
                          groups,
                          groupProvider,
                          fmt,
                          isFullView:
                              _activeSection == _MarketplaceSection.groups,
                        ),
                        if (_activeSection == _MarketplaceSection.all)
                          const SizedBox(height: 24),
                      ],

                      // ── Buyer Demands Section ──────────────────────────────
                      if (_activeSection == _MarketplaceSection.all ||
                          _activeSection == _MarketplaceSection.demands) ...[
                        _buildDemandsSection(
                          context,
                          demands,
                          demandProvider,
                          authProvider,
                          fmt,
                        ),
                        if (_activeSection == _MarketplaceSection.all)
                          const SizedBox(height: 24),
                      ],

                      // ── Products / Supplies Section ────────────────────────
                      if (_activeSection == _MarketplaceSection.all ||
                          _activeSection == _MarketplaceSection.products)
                        _buildProductsSection(
                          context,
                          products,
                          productProvider,
                          isSellerMode,
                          fmt,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Sliver Header ──────────────────────────────────────────────────────────

  Widget _buildSliverHeader(
    BuildContext context,
    AuthProvider authProvider,
    bool isSellerMode,
  ) {
    final user = authProvider.currentUser;
    final location = user?.district ?? 'Dhaka, BD';

    return SliverAppBar(
      pinned: true,
      expandedHeight: 152,
      collapsedHeight: kToolbarHeight,
      backgroundColor: AppColors.primaryDark,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 2,
      leading: IconButton(
        icon: const Icon(Icons.menu_rounded, color: Colors.white),
        tooltip: 'Menu',
        onPressed: widget.onOpenDrawer,
      ),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'ChaShiBhai',
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              isSellerMode ? 'Seller' : 'Buyer',
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      actions: [
        if (user == null)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: TextButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const LoginScreen(returnToCaller: true),
                  ),
                );
              },
              icon: const Icon(
                Icons.login_rounded,
                color: Colors.white,
                size: 15,
              ),
              label: const Text(
                'Login',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
              style: TextButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.18),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
        if (!isSellerMode) ...[
          IconButton(
            icon: const Icon(
              Icons.handshake_outlined,
              color: Colors.white,
              size: 21,
            ),
            tooltip: 'My Negotiations',
            onPressed: () async {
              final ok = await AuthGuard.ensureAuthenticated(
                context,
                requiredRole: UserRole.buyer,
                actionName: 'view your negotiations',
              );
              if (!ok || !context.mounted) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const NegotiationsListScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(
              Icons.gavel_outlined,
              color: Colors.white,
              size: 21,
            ),
            tooltip: 'My Bids',
            onPressed: () async {
              final ok = await AuthGuard.ensureAuthenticated(
                context,
                requiredRole: UserRole.buyer,
                actionName: 'view your bids',
              );
              if (!ok || !context.mounted) return;
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MyBidsScreen()),
              );
            },
          ),
        ],
        Consumer<NotificationProvider>(
          builder: (context, notifProvider, _) {
            final count = notifProvider.unreadCount;
            return Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.notifications_outlined,
                    color: Colors.white,
                    size: 22,
                  ),
                  tooltip: 'Notifications',
                  onPressed: () async {
                    final ok = await AuthGuard.ensureAuthenticated(
                      context,
                      actionName: 'view your notifications',
                    );
                    if (!ok || !context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NotificationScreen(),
                      ),
                    ).then((_) {
                      if (context.mounted) {
                        notifProvider.fetchUnreadCount();
                      }
                    });
                  },
                ),
                if (count > 0)
                  Positioned(
                    right: 7,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Colors.redAccent,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Text(
                        count > 99 ? '99+' : '$count',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const Padding(
          padding: EdgeInsets.only(right: 10),
          child: LanguageToggleButton(
            compact: true,
            activeColor: Colors.white,
            backgroundColor: Colors.white24,
            inactiveColor: Colors.white70,
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF388E3C)],
            ),
          ),
          alignment: Alignment.bottomCenter,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user != null
                          ? 'Welcome, ${user.name}'
                          : 'Agricultural Marketplace',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          size: 13,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '$location • Live Demands, Products & Groups',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: Colors.white.withValues(alpha: 0.82),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const RoleModeSwitcher(onDarkBackground: true),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Search Bar ─────────────────────────────────────────────────────────────

  Widget _buildSearchBar(String languageCode) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        style: GoogleFonts.outfit(fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Search products, demands, or buying groups...',
          hintStyle: GoogleFonts.outfit(
            color: Colors.grey.shade500,
            fontSize: 13.5,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.primary,
            size: 20,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 13,
          ),
        ),
      ),
    );
  }

  // ─── Marketplace Overview KPI Strip ─────────────────────────────────────────

  Widget _buildMarketplaceOverview({
    required int productsCount,
    required int demandsCount,
    required int groupsCount,
  }) {
    return Row(
      children: [
        Expanded(
          child: _KpiTile(
            label: 'Products',
            value: '$productsCount',
            subtitle: 'Available',
            icon: Icons.inventory_2_outlined,
            accent: AppColors.primary,
            selected: _activeSection == _MarketplaceSection.products,
            onTap: () => setState(() {
              _activeSection = _activeSection == _MarketplaceSection.products
                  ? _MarketplaceSection.all
                  : _MarketplaceSection.products;
            }),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _KpiTile(
            label: 'Demands',
            value: '$demandsCount',
            subtitle: 'Open Calls',
            icon: Icons.campaign_outlined,
            accent: const Color(0xFFE65100),
            selected: _activeSection == _MarketplaceSection.demands,
            onTap: () => setState(() {
              _activeSection = _activeSection == _MarketplaceSection.demands
                  ? _MarketplaceSection.all
                  : _MarketplaceSection.demands;
            }),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _KpiTile(
            label: 'Groups',
            value: '$groupsCount',
            subtitle: 'Bulk Pools',
            icon: Icons.groups_outlined,
            accent: const Color(0xFF1565C0),
            selected: _activeSection == _MarketplaceSection.groups,
            onTap: () => setState(() {
              _activeSection = _activeSection == _MarketplaceSection.groups
                  ? _MarketplaceSection.all
                  : _MarketplaceSection.groups;
            }),
          ),
        ),
      ],
    );
  }

  // ─── Section Segmented Filter ───────────────────────────────────────────────

  Widget _buildSectionSwitcher({
    required int productsCount,
    required int demandsCount,
    required int groupsCount,
  }) {
    final totalCount = productsCount + demandsCount + groupsCount;
    final items = [
      (_MarketplaceSection.all, 'All ($totalCount)'),
      (_MarketplaceSection.products, 'Products ($productsCount)'),
      (_MarketplaceSection.demands, 'Demands ($demandsCount)'),
      (_MarketplaceSection.groups, 'Groups ($groupsCount)'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: items.map((entry) {
          final section = entry.$1;
          final label = entry.$2;
          final isSelected = _activeSection == section;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(label),
              selected: isSelected,
              onSelected: (_) => setState(() => _activeSection = section),
              selectedColor: AppColors.primary,
              backgroundColor: Colors.white,
              side: BorderSide(
                color: isSelected ? AppColors.primary : Colors.grey.shade300,
              ),
              labelStyle: GoogleFonts.outfit(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? Colors.white : AppColors.textPrimary,
              ),
              showCheckmark: false,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ─── Category Filter Chips ──────────────────────────────────────────────────

  Widget _buildCategoryChips() {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final cat = _categories[index];
          final selected = _selectedCategory == cat;
          return GestureDetector(
            onTap: () => setState(() => _selectedCategory = cat),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? AppColors.primary : Colors.grey.shade300,
                ),
              ),
              child: Text(
                cat,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ─── Buying Groups Section ──────────────────────────────────────────────────

  Widget _buildGroupsSection(
    BuildContext context,
    List<BuyingGroup> groups,
    GroupProvider groupProvider,
    NumberFormat fmt, {
    required bool isFullView,
  }) {
    final isLoading = groupProvider.isLoadingGroups;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          icon: Icons.groups_rounded,
          iconColor: const Color(0xFF1565C0),
          title: 'Buying Groups',
          count: groups.length,
          actionLabel: 'View all',
          onAction: widget.onSwitchToGroupsTab,
        ),
        const SizedBox(height: 10),
        if (isLoading && groups.isEmpty)
          const _InlineLoadingCard(message: 'Loading buying groups...')
        else if (groups.isEmpty)
          _InlineEmptyCard(
            icon: Icons.groups_outlined,
            title: 'No buying groups match your filter',
            subtitle: 'Create or join a buying group to unlock bulk pricing.',
            actionLabel: 'Browse Groups',
            onAction: widget.onSwitchToGroupsTab,
          )
        else if (isFullView)
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: groups.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) => _GroupCard(
              group: groups[index],
              fmt: fmt,
              isFullWidth: true,
              onTap: () => _openGroupDetail(context, groups[index]),
            ),
          )
        else
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: groups.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) => _GroupCard(
                group: groups[index],
                fmt: fmt,
                isFullWidth: false,
                onTap: () => _openGroupDetail(context, groups[index]),
              ),
            ),
          ),
      ],
    );
  }

  void _openGroupDetail(BuildContext context, BuyingGroup group) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => GroupDetailScreen(groupId: group.id)),
    ).then((_) => refreshAll());
  }

  // ─── Buyer Demands Section ──────────────────────────────────────────────────

  Widget _buildDemandsSection(
    BuildContext context,
    List<DemandPost> demands,
    DemandProvider demandProvider,
    AuthProvider authProvider,
    NumberFormat fmt,
  ) {
    final isLoading = demandProvider.isDemandsLoading;
    final error = demandProvider.demandsError;
    final currentUserId = authProvider.currentUser?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          icon: Icons.campaign_rounded,
          iconColor: const Color(0xFFE65100),
          title: 'Buyer Demands',
          count: demands.length,
          actionLabel: 'View all',
          onAction: () {
            final isAuthBuyer =
                authProvider.isAuthenticated &&
                authProvider.userRole == UserRole.buyer;
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => isAuthBuyer
                    ? const MyDemandsScreen()
                    : const DemandMarketplaceScreen(),
              ),
            ).then((_) => refreshAll());
          },
        ),
        const SizedBox(height: 10),
        if (isLoading && demands.isEmpty)
          const _InlineLoadingCard(message: 'Loading buyer demands...')
        else if (error != null && demands.isEmpty)
          _InlineErrorCard(
            message: 'Could not load demands: $error',
            onRetry: refreshAll,
          )
        else if (demands.isEmpty)
          _InlineEmptyCard(
            icon: Icons.campaign_outlined,
            title: 'No active demands found',
            subtitle: 'Post a demand to invite offers from farmers.',
            actionLabel: 'Post Demand',
            onAction: () async {
              final ok = await AuthGuard.ensureAuthenticated(
                context,
                requiredRole: UserRole.buyer,
                actionName: 'post a demand',
              );
              if (!ok || !context.mounted) return;
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PostDemandScreen()),
              ).then((_) => refreshAll());
            },
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: demands.length,
            itemBuilder: (context, index) {
              final demand = demands[index];
              final isOwnDemand =
                  currentUserId != null && demand.buyerId == currentUserId;
              return DemandCard(
                demand: demand,
                currencyFormat: fmt,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => isOwnDemand
                          ? DemandOffersScreen(demand: demand)
                          : DemandDetailsScreen(demand: demand),
                    ),
                  ).then((_) => refreshAll());
                },
              );
            },
          ),
      ],
    );
  }

  // ─── Products / Supplies Section ────────────────────────────────────────────

  Widget _buildProductsSection(
    BuildContext context,
    List<Product> products,
    ProductProvider productProvider,
    bool isSellerMode,
    NumberFormat fmt,
  ) {
    final isLoading = productProvider.isAvailableProductsLoading;
    final error = productProvider.availableProductsError;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          icon: Icons.storefront_rounded,
          iconColor: AppColors.primary,
          title: 'Marketplace Products',
          count: products.length,
          actionLabel: 'View all',
          onAction: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    CategoryProductsScreen(category: _selectedCategory),
              ),
            ).then((_) => refreshAll());
          },
        ),
        const SizedBox(height: 10),
        if (isLoading && products.isEmpty)
          const _InlineLoadingCard(message: 'Loading marketplace products...')
        else if (error != null && products.isEmpty)
          _InlineErrorCard(
            message: 'Could not load products: $error',
            onRetry: refreshAll,
          )
        else if (products.isEmpty)
          _InlineEmptyCard(
            icon: Icons.inventory_2_outlined,
            title: 'No products found',
            subtitle: 'Try clearing your search or switching category filters.',
            actionLabel: 'Refresh',
            onAction: refreshAll,
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth >= 700 ? 3 : 2;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.72,
                ),
                itemCount: products.length,
                itemBuilder: (context, index) {
                  final product = products[index];
                  return _MarketplaceProductCard(
                    product: product,
                    fmt: fmt,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => isSellerMode
                              ? ProductDetailScreen(
                                  productId: product.id,
                                  initialProduct: product,
                                )
                              : ProductDetailsScreen(product: product),
                        ),
                      ).then((_) => refreshAll());
                    },
                  );
                },
              );
            },
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// REUSABLE CLEAN UI COMPONENTS
// ─────────────────────────────────────────────────────────────────────────────

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  const _KpiTile({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.08) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accent : Colors.grey.shade200,
            width: selected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, size: 17, color: accent),
                Text(
                  value,
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 10.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final int count;
  final String actionLabel;
  final VoidCallback onAction;

  const _SectionHeader({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.count,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 17, color: iconColor),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: GoogleFonts.outfit(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$count',
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: iconColor,
                ),
              ),
            ),
          ],
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            foregroundColor: AppColors.primary,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                actionLabel,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.arrow_forward_ios_rounded, size: 11),
            ],
          ),
        ),
      ],
    );
  }
}

class _GroupCard extends StatelessWidget {
  final BuyingGroup group;
  final NumberFormat fmt;
  final bool isFullWidth;
  final VoidCallback onTap;

  const _GroupCard({
    required this.group,
    required this.fmt,
    required this.isFullWidth,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final progress = group.targetQuantity > 0
        ? (group.filledQuantity / group.targetQuantity).clamp(0.0, 1.0)
        : 0.0;
    final pct = (progress * 100).round();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: isFullWidth ? double.infinity : 256,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1565C0).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    group.category.toUpperCase(),
                    style: GoogleFonts.outfit(
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1565C0),
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '${fmt.format(group.pricePerKg)}/kg',
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              group.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${group.productName} • ${group.deliveryLocation}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: Colors.grey.shade200,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFF1565C0),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${group.filledQuantity.toStringAsFixed(0)} / ${group.targetQuantity.toStringAsFixed(0)} KG ($pct%)',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                Row(
                  children: [
                    Icon(
                      Icons.people_outline_rounded,
                      size: 13,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '${group.members.length}',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MarketplaceProductCard extends StatelessWidget {
  final Product product;
  final NumberFormat fmt;
  final VoidCallback onTap;

  const _MarketplaceProductCard({
    required this.product,
    required this.fmt,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isAuction = product.tradeType == TradeType.auction;
    final tradeLabel = isAuction
        ? 'AUCTION'
        : product.tradeType == TradeType.both
        ? 'BID / NEGOTIATE'
        : 'NEGOTIATION';
    final tradeColor = isAuction
        ? const Color(0xFFE65100)
        : const Color(0xFF1565C0);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(15),
                    ),
                    child: ProductImageView(
                      imageUrl: product.imageUrl,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        tradeLabel,
                        style: GoogleFonts.outfit(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: tradeColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (product.category.isNotEmpty)
                    Text(
                      product.category.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                        letterSpacing: 0.4,
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    product.productName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${fmt.format(product.minimumPrice)}/${product.unit}',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                      Row(
                        children: [
                          Icon(
                            Icons.scale_outlined,
                            size: 12,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${product.quantity.toStringAsFixed(0)} ${product.unit}',
                            style: GoogleFonts.outfit(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineLoadingCard extends StatelessWidget {
  final String message;
  const _InlineLoadingCard({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
          const SizedBox(width: 12),
          Text(
            message,
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _InlineErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline_rounded,
            color: Colors.red.shade700,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                color: Colors.red.shade800,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _InlineEmptyCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  const _InlineEmptyCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Icon(icon, size: 34, color: Colors.grey.shade400),
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 14,
              fontWeight: FontWeight.w600,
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
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onAction,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              visualDensity: VisualDensity.compact,
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}
