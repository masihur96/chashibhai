import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../features/account/presentation/state/app_state_provider.dart';
import '../../../features/account/presentation/views/profile_screen.dart';
import '../../../features/advertisement/data/models/advertisement_model.dart';
import '../../../features/advertisement/presentation/providers/advertisement_provider.dart';
import '../../../features/advertisement/presentation/widgets/advertisement_banner_carousel.dart';
import '../../../features/auth/presentation/state/auth_provider.dart';
import '../../../features/auth/presentation/widgets/auth_dialog.dart';
import '../../../features/buyer/presentation/state/demand_provider.dart';
import '../../../features/buyer/presentation/state/product_provider.dart';
import '../../../features/buyer/presentation/views/orders_screen.dart';
import '../../../features/buyer/presentation/views/category_products_screen.dart';
import '../../../features/buyer/presentation/views/directory_screen.dart';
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
import '../../../features/wallet/presentation/views/wallet_screen.dart';
import '../../../services/notification_service.dart';
import '../../models/models.dart';
import '../../theme/app_colors.dart';
import '../../utils/auth_guard.dart';
import '../../utils/localization.dart';
import '../../utils/storage_service.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/language_toggle_button.dart';
import '../widgets/app_shimmer.dart';
import '../widgets/demand_card.dart';
import '../widgets/product_image_view.dart';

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
  String? _lastSyncedUserId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      NotificationService().consumePendingNotificationTap();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final authProvider = context.watch<AuthProvider>();
    final userId = authProvider.currentUser?.id;
    if (userId != _lastSyncedUserId) {
      _lastSyncedUserId = userId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final notifProvider = context.read<NotificationProvider>();
        if (userId != null) {
          notifProvider.fetchNotifications(token: authProvider.token);
        } else {
          notifProvider.clearNotifications();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final languageCode = context.watch<AppStateProvider>().appLocale;
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF4F6F8),
      drawer: const AppDrawer(),
      extendBody: true,
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _MarketplaceTab(
            key: _marketplaceKey,
            onOpenDrawer: _openDrawer,
            onSwitchToDemandsTab: () => setState(() => _currentIndex = 1),
            onSwitchToProductsTab: () => setState(() => _currentIndex = 2),
            onOpenGroups: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const GroupsListScreen()),
              ).then((_) => _marketplaceKey.currentState?.refreshAll());
            },
          ),
          DemandMarketplaceScreen(onOpenDrawer: _openDrawer),
          CategoryProductsScreen(category: 'All', onOpenDrawer: _openDrawer),
          OrdersScreen(onOpenDrawer: _openDrawer),
        ],
      ),
      floatingActionButton: _buildCenterActionFab(context, authProvider),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: _buildBottomNav(languageCode),
    );
  }

  void _openDrawer() {
    if (_scaffoldKey.currentState?.hasDrawer ?? false) {
      _scaffoldKey.currentState?.openDrawer();
      return;
    }
    Scaffold.maybeOf(context)?.openDrawer();
  }

  Widget _buildCenterActionFab(
    BuildContext context,
    AuthProvider authProvider,
  ) {
    final user = authProvider.currentUser;
    final bool isGuest = user == null;
    final bool isBuyer = user?.role == UserRole.buyer;

    final IconData icon;
    final String tooltip;
    final List<Color> gradientColors;
    final Color shadowColor;

    if (isGuest) {
      icon = Icons.login_rounded;
      tooltip = 'Sign In / Register';
      gradientColors = const [Color(0xFF1B5E20), Color(0xFF2E7D32)];
      shadowColor = AppColors.primary;
    } else if (isBuyer) {
      icon = Icons.post_add_rounded;
      tooltip = 'Post Demand';
      gradientColors = const [Color(0xFFE65100), Color(0xFFF57C00)];
      shadowColor = const Color(0xFFE65100);
    } else {
      icon = Icons.add_box_rounded;
      tooltip = 'Add Product';
      gradientColors = const [Color(0xFF1B5E20), Color(0xFF43A047)];
      shadowColor = AppColors.primary;
    }

    return Tooltip(
      message: tooltip,
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: shadowColor.withValues(alpha: 0.38),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              if (isGuest) {
                final loggedIn = await AuthDialog.show(
                  context,
                  allowRoleSelection: true,
                );
                if (loggedIn && mounted) {
                  _marketplaceKey.currentState?.refreshAll();
                }
                return;
              }

              if (isBuyer) {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PostDemandScreen()),
                );
                _marketplaceKey.currentState?.refreshAll();
                return;
              }

              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddProductScreen()),
              );
              _marketplaceKey.currentState?.refreshAll();
            },
            child: Center(
              child: Icon(icon, color: Colors.white, size: 26),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav(String languageCode) {
    return BottomAppBar(
      shape: const CircularNotchedRectangle(),
      notchMargin: 8,
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shadowColor: Colors.black.withValues(alpha: 0.14),
      padding: EdgeInsets.zero,
      height: 64,
      child: Row(
        children: [
          Expanded(
            child: _buildNavItem(
              index: 0,
              icon: Icons.storefront_outlined,
              selectedIcon: Icons.storefront_rounded,
              label: 'Market',
            ),
          ),
          Expanded(
            child: _buildNavItem(
              index: 1,
              icon: Icons.campaign_outlined,
              selectedIcon: Icons.campaign_rounded,
              label: 'Demands',
            ),
          ),
          const SizedBox(width: 68),
          Expanded(
            child: _buildNavItem(
              index: 2,
              icon: Icons.inventory_2_outlined,
              selectedIcon: Icons.inventory_2_rounded,
              label: 'Products',
            ),
          ),
          Expanded(
            child: _buildNavItem(
              index: 3,
              icon: Icons.receipt_long_outlined,
              selectedIcon: Icons.receipt_long_rounded,
              label: 'orders'.tr(languageCode),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData selectedIcon,
    required String label,
  }) {
    final selected = _currentIndex == index;
    return InkWell(
      onTap: () => setState(() => _currentIndex = index),
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primary.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              selected ? selectedIcon : icon,
              size: 22,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 10.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// UNIFIED MARKETPLACE TAB
// ─────────────────────────────────────────────────────────────────────────────

class _MarketplaceTab extends StatefulWidget {
  final VoidCallback onOpenDrawer;
  final VoidCallback onSwitchToDemandsTab;
  final VoidCallback onSwitchToProductsTab;
  final VoidCallback onOpenGroups;

  const _MarketplaceTab({
    super.key,
    required this.onOpenDrawer,
    required this.onSwitchToDemandsTab,
    required this.onSwitchToProductsTab,
    required this.onOpenGroups,
  });

  @override
  State<_MarketplaceTab> createState() => _MarketplaceTabState();
}

class _MarketplaceTabState extends State<_MarketplaceTab> {
  final TextEditingController _searchController = TextEditingController();
  String? _lastAdAuthKey;

  AdvertisementType? _resolveTargetAdType(AuthProvider authProvider) {
    final user = authProvider.currentUser;
    if (user == null) return null; // Guest: show all active banners
    if (user.role == UserRole.farmer) return AdvertisementType.demand;
    if (user.role == UserRole.buyer) return AdvertisementType.product;
    return null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      refreshAll();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;
    final authKey = user == null ? 'guest' : '${user.role.name}:${user.id}';
    if (authKey != _lastAdAuthKey) {
      _lastAdAuthKey = authKey;
      final adType = _resolveTargetAdType(authProvider);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final token = await _resolveToken(authProvider);
        if (!mounted) return;
        await context.read<AdvertisementProvider>().fetchPublicAdvertisements(
          type: adType,
          page: 1,
          limit: 10,
          token: token,
        );
      });
    }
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
    final advertisementProvider = context.read<AdvertisementProvider>();
    final targetAdType = _resolveTargetAdType(authProvider);

    final futures = <Future<dynamic>>[
      advertisementProvider.fetchPublicAdvertisements(
        type: targetAdType,
        page: 1,
        limit: 10,
        token: token,
      ),
      productProvider.fetchAvailableProducts(
        page: 1,
        limit: 30,
        token: token,
      ),
      demandProvider.fetchDemands(
        status: 'active',
        token: token,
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
    if (q.isEmpty) return source;
    return source.where((p) {
      return p.productName.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
    }).toList();
  }

  List<DemandPost> _filterDemands(List<DemandPost> source) {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return source;
    return source.where((d) {
      return d.productName.toLowerCase().contains(q) ||
          d.deliveryLocation.toLowerCase().contains(q) ||
          (d.buyerName?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  List<BuyingGroup> _filterGroups(List<BuyingGroup> source) {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return source;
    return source.where((g) {
      return g.name.toLowerCase().contains(q) ||
          g.productName.toLowerCase().contains(q) ||
          g.deliveryLocation.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final productProvider = context.watch<ProductProvider>();
    final demandProvider = context.watch<DemandProvider>();
    final groupProvider = context.watch<GroupProvider>();
    final advertisementProvider = context.watch<AdvertisementProvider>();
    final languageCode = context.watch<AppStateProvider>().appLocale;
    final fmt = NumberFormat.currency(symbol: '৳', decimalDigits: 0);

    final effectiveRole = authProvider.currentUser?.role ?? authProvider.browseRole;
    final isSellerMode = effectiveRole == UserRole.farmer;
    final targetAdType = _resolveTargetAdType(authProvider);
    final roleAdvertisements = advertisementProvider.publicAdsForType(targetAdType);
    final products = _filterProducts(productProvider.products);
    final demands = _filterDemands(demandProvider.demands);
    final groups = _filterGroups(groupProvider.groups);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: refreshAll,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          _buildSliverHeader(
            context,
            authProvider,
            isSellerMode,
            languageCode: languageCode,
            advertisements: roleAdvertisements,
            productsCount: products.length,
            demandsCount: demands.length,
            groupsCount: groups.length,
            fmt: fmt,
          ),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Products / Supplies Section ────────────────────────
                      _buildProductsSection(
                        context,
                        products,
                        productProvider,
                        authProvider,
                        fmt,
                      ),
                      const SizedBox(height: 20),

                      // ── Buyer Demands Section ──────────────────────────────
                      _buildDemandsSection(
                        context,
                        demands,
                        demandProvider,
                        authProvider,
                        fmt,
                      ),
                      const SizedBox(height: 20),

                      // ── Buying Groups Section ──────────────────────────────
                      _buildGroupsSection(
                        context,
                        groups,
                        groupProvider,
                        fmt,
                        isFullView: false,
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
    bool isSellerMode, {
    required String languageCode,
    required List<AdvertisementModel> advertisements,
    required int productsCount,
    required int demandsCount,
    required int groupsCount,
    required NumberFormat fmt,
  }) {
    final user = authProvider.currentUser;
    final location = (user?.district != null && user!.district!.trim().isNotEmpty)
        ? user.district!.trim()
        : 'Dhaka, BD';
    final isBn = languageCode == 'bn';
    final hasBanners = advertisements.isNotEmpty;
    final topPadding = MediaQuery.paddingOf(context).top;

    return SliverAppBar(
      pinned: true,
      stretch: true,
      expandedHeight: hasBanners ? 268 : 216,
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
      title: Text(
        'চাষী মঞ্চ',
        style: GoogleFonts.outfit(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
      ),
      actions: [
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
                        notifProvider.fetchUnreadCount(
                          token: context.read<AuthProvider>().token,
                        );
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
          padding: EdgeInsets.only(right: 6),
          child: LanguageToggleButton(
            compact: true,
            activeColor: Colors.white,
            backgroundColor: Colors.white24,
            inactiveColor: Colors.white70,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Tooltip(
            message: 'Profile',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                ).then((_) => refreshAll());
              },
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.75),
                    width: 1.5,
                  ),
                ),
                child: CircleAvatar(
                  radius: 15,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  backgroundImage:
                      (user?.avatarUrl != null && user!.avatarUrl!.isNotEmpty)
                          ? NetworkImage(user.avatarUrl!)
                          : null,
                  child: (user?.avatarUrl == null || user!.avatarUrl!.isEmpty)
                      ? (user != null && user.name.isNotEmpty
                            ? Text(
                                user.name[0].toUpperCase(),
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              )
                            : const Icon(
                                Icons.person_outline_rounded,
                                color: Colors.white,
                                size: 18,
                              ))
                      : null,
                ),
              ),
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: hasBanners ? CollapseMode.parallax : CollapseMode.pin,
        stretchModes: const [StretchMode.zoomBackground],
        background: hasBanners
            ? SliverAdvertisementBanner(
                advertisements: advertisements,
                onAfterNavigate: refreshAll,
              )
            : Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF1B5E20),
                      Color(0xFF2E7D32),
                      Color(0xFF388E3C),
                    ],
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                  14,
                  topPadding + kToolbarHeight + 6,
                  14,
                  12,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      user != null
                                          ? (isBn
                                                ? 'স্বাগতম, ${user.name}'
                                                : 'Welcome, ${user.name}')
                                          : (isBn
                                                ? 'কৃষি মার্কেটপ্লেস'
                                                : 'Agricultural Marketplace'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        color: Colors.white,
                                        fontSize: 17.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (user?.isVerified == true) ...[
                                          const Icon(
                                            Icons.verified_rounded,
                                            size: 11,
                                            color: Color(0xFFBBF7D0),
                                          ),
                                          const SizedBox(width: 3),
                                        ],
                                        Text(
                                          user != null
                                              ? (user.role == UserRole.farmer
                                                    ? (isBn ? 'কৃষক' : 'FARMER')
                                                    : (isBn ? 'ক্রেতা' : 'BUYER'))
                                              : (isBn ? 'লাইভ বাজার' : 'LIVE B2B'),
                                          style: GoogleFonts.outfit(
                                            color: Colors.white,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Icon(
                                    Icons.location_on_rounded,
                                    size: 13,
                                    color: Colors.white.withValues(alpha: 0.85),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      user != null
                                          ? '$location • ${user.phone.isNotEmpty ? user.phone : (isBn ? 'যাচাইকৃত কৃষি বাজার' : 'Direct B2B Agri Trading')}'
                                          : (isBn
                                                ? '$location • সরাসরি কৃষক-ক্রেতা পাইকারি বাজার'
                                                : '$location • Direct Farm-to-Buyer Wholesale Market'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        color: Colors.white.withValues(alpha: 0.88),
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (user != null) ...[
                          const SizedBox(width: 10),
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const WalletScreen(),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.account_balance_wallet_rounded,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    fmt.format(user.walletBalance),
                                    style: GoogleFonts.outfit(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _HeaderStatChip(
                            icon: Icons.storefront_rounded,
                            value: '$productsCount',
                            label: isBn ? 'পণ্য' : 'Products',
                            onTap: widget.onSwitchToProductsTab,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _HeaderStatChip(
                            icon: Icons.campaign_rounded,
                            value: '$demandsCount',
                            label: isBn ? 'চাহিদা' : 'Demands',
                            onTap: widget.onSwitchToDemandsTab,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _HeaderStatChip(
                            icon: Icons.groups_rounded,
                            value: '$groupsCount',
                            label: isBn ? 'গ্রুপ' : 'Groups',
                            onTap: widget.onOpenGroups,
                          ),
                        ),
                      ],
                    ),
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
          onAction: widget.onOpenGroups,
        ),
        const SizedBox(height: 10),
        if (isLoading && groups.isEmpty)
          const GroupHorizontalShimmer(itemCount: 2)
        else if (groups.isEmpty)
          _InlineEmptyCard(
            icon: Icons.groups_outlined,
            title: 'No buying groups match your filter',
            subtitle: 'Create or join a buying group to unlock bulk pricing.',
            actionLabel: 'Browse Groups',
            onAction: widget.onOpenGroups,
          )
        else if (isFullView)
          ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: EdgeInsets.zero,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int index = 0; index < groups.length; index++) ...[
                  if (index > 0) const SizedBox(width: 12),
                  _GroupCard(
                    group: groups[index],
                    fmt: fmt,
                    isFullWidth: false,
                    onTap: () => _openGroupDetail(context, groups[index]),
                  ),
                ],
              ],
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          icon: Icons.campaign_rounded,
          iconColor: const Color(0xFFE65100),
          title: 'Buyer Demands',
          count: demands.length,
          actionLabel: 'View all',
          onAction: widget.onSwitchToDemandsTab,
        ),
        const SizedBox(height: 10),
        if (isLoading && demands.isEmpty)
          const DemandHorizontalShimmer(itemCount: 2)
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: EdgeInsets.zero,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int index = 0; index < demands.length; index++) ...[
                  if (index > 0) const SizedBox(width: 12),
                  SizedBox(
                    width: 304,
                    child: DemandCard(
                      demand: demands[index],
                      currencyFormat: fmt,
                      compact: true,
                      margin: EdgeInsets.zero,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                DemandDetailsScreen(demand: demands[index]),
                          ),
                        ).then((_) => refreshAll());
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildQuickHubShortcuts(
    BuildContext context,
    AuthProvider authProvider,
  ) {
    final isFarmer = authProvider.currentUser?.role == UserRole.farmer;
    final items = [
      (
        icon: Icons.assignment_outlined,
        label: 'My Demands',
        color: const Color(0xFFE65100),
        onTap: () async {
          final ok = await AuthGuard.ensureAuthenticated(
            context,
            requiredRole: UserRole.buyer,
            actionName: 'view your posted demands',
          );
          if (!ok || !context.mounted) return;
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const MyDemandsScreen()),
          ).then((_) => refreshAll());
        },
      ),
      (
        icon: Icons.gavel_rounded,
        label: 'My Bids',
        color: AppColors.primary,
        onTap: () async {
          final ok = await AuthGuard.ensureAuthenticated(
            context,
            requiredRole: UserRole.buyer,
            actionName: 'view your auction bids',
          );
          if (!ok || !context.mounted) return;
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const MyBidsScreen()),
          ).then((_) => refreshAll());
        },
      ),
      (
        icon: Icons.handshake_outlined,
        label: 'Negotiations',
        color: const Color(0xFF1565C0),
        onTap: () async {
          final ok = await AuthGuard.ensureAuthenticated(
            context,
            actionName: 'view your negotiations',
          );
          if (!ok || !context.mounted) return;
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NegotiationsListScreen()),
          ).then((_) => refreshAll());
        },
      ),
      (
        icon: Icons.groups_outlined,
        label: 'Groups',
        color: const Color(0xFF1565C0),
        onTap: widget.onOpenGroups,
      ),
      (
        icon: Icons.account_balance_wallet_outlined,
        label: 'Wallet',
        color: const Color(0xFF00695C),
        onTap: () async {
          final ok = await AuthGuard.ensureAuthenticated(
            context,
            actionName: 'access your wallet',
          );
          if (!ok || !context.mounted) return;
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const WalletScreen()),
          );
        },
      ),
      (
        icon: Icons.people_outline_rounded,
        label: isFarmer ? 'Buyers' : 'Farmers',
        color: const Color(0xFF6A1B9A),
        onTap: () async {
          final ok = await AuthGuard.ensureAuthenticated(
            context,
            actionName: isFarmer
                ? 'browse verified buyers'
                : 'browse verified farmers',
          );
          if (!ok || !context.mounted) return;
          final role = context.read<AuthProvider>().currentUser?.role;
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => DirectoryScreen(
                showBuyers: role == UserRole.farmer,
              ),
            ),
          );
        },
      ),
    ];

    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final item = items[index];
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: item.onTap,
            child: Container(
              width: 92,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: item.color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(item.icon, size: 18, color: item.color),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ─── Products / Supplies Section ────────────────────────────────────────────

  Widget _buildProductsSection(
    BuildContext context,
    List<Product> products,
    ProductProvider productProvider,
    AuthProvider authProvider,
    NumberFormat fmt,
  ) {
    final isLoading = productProvider.isAvailableProductsLoading;
    final error = productProvider.availableProductsError;
    final currentUserId = authProvider.currentUser?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          icon: Icons.storefront_rounded,
          iconColor: AppColors.primary,
          title: 'Products',
          count: products.length,
          actionLabel: 'View all',
          onAction: widget.onSwitchToProductsTab,
        ),
        const SizedBox(height: 10),
        if (isLoading && products.isEmpty)
          const ProductGridShimmer(itemCount: 4, shrinkWrap: true)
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
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.76,
                ),
                itemCount: products.length,
                itemBuilder: (context, index) {
                  final product = products[index];
                  final isOwner = currentUserId != null &&
                      currentUserId.isNotEmpty &&
                      product.farmerId == currentUserId;
                  return _MarketplaceProductCard(
                    product: product,
                    fmt: fmt,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => isOwner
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
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
          mainAxisSize: MainAxisSize.min,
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
            Row(
              children: [
                if (group.groupImage != null &&
                    group.groupImage!.trim().isNotEmpty) ...[
                  ProductImageView(
                    imageUrl: group.groupImage!.trim(),
                    width: 38,
                    height: 38,
                    fit: BoxFit.cover,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                    ],
                  ),
                ),
              ],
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
                  if (product.category.isNotEmpty ||
                      (product.grade != null &&
                          product.grade!.trim().isNotEmpty))
                    Row(
                      children: [
                        if (product.category.isNotEmpty)
                          Expanded(
                            child: Text(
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
                          )
                        else
                          const Spacer(),
                        if (product.grade != null &&
                            product.grade!.trim().isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Grade ${product.grade!.trim()}',
                              style: GoogleFonts.outfit(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                      ],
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
                  if (product.gradeDescription != null &&
                      product.gradeDescription!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      product.gradeDescription!.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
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

class _HeaderStatChip extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final VoidCallback onTap;

  const _HeaderStatChip({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 14, color: Colors.white),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
