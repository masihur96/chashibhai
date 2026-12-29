import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../buyer/presentation/state/demand_provider.dart';
import '../../../buyer/presentation/state/product_provider.dart';
import '../../../group/presentation/state/group_provider.dart';
import '../../../wallet/presentation/state/order_provider.dart';
import '../providers/admin_dashboard_provider.dart';
import '../widgets/admin_dashboard_charts.dart';

enum _CategoryChartMetric { value, volume, listings }

enum _CommoditySortMode { value, volume, price }

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  static const List<Color> _palette = [
    Color(0xFF16A34A), // Emerald green
    Color(0xFF2563EB), // Royal blue
    Color(0xFFEA580C), // Vivid orange
    Color(0xFF7C3AED), // Violet
    Color(0xFF0D9488), // Teal
    Color(0xFFDB2777), // Rose
    Color(0xFFCA8A04), // Amber gold
  ];

  int _selectedBarIndex = 0;
  int? _selectedDonutIndex;
  _CategoryChartMetric _chartMetric = _CategoryChartMetric.value;
  _CommoditySortMode _commoditySort = _CommoditySortMode.value;
  bool _isRefreshing = false;
  DateTime? _lastSyncedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAnalyticsData();
    });
  }

  Future<void> _refreshAnalyticsData() async {
    if (!mounted || _isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      final token = context.read<AuthProvider>().token;
      final productProvider = context.read<ProductProvider>();
      final demandProvider = context.read<DemandProvider>();
      final groupProvider = context.read<GroupProvider>();
      final dashboardProvider = context.read<AdminDashboardProvider>();

      await Future.wait([
        productProvider
            .fetchAvailableProducts(page: 1, limit: 50, token: token)
            .catchError((_) => <Product>[]),
        demandProvider
            .fetchDemands(status: 'active', token: token)
            .catchError((_) => <DemandPost>[]),
        groupProvider
            .fetchGroups(token: token)
            .catchError((_) => <BuyingGroup>[]),
        dashboardProvider
            .fetchDashboardData(token: token, isRefresh: true)
            .catchError((_) {}),
      ]);
      if (mounted) {
        setState(() => _lastSyncedAt = DateTime.now());
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _openDrawer() {
    ScaffoldState? scaffold = Scaffold.maybeOf(context);
    if (scaffold == null || !scaffold.hasDrawer) {
      scaffold = context.findRootAncestorStateOfType<ScaffoldState>();
    }
    scaffold?.openDrawer();
  }

  String _formatCompactTaka(double value) {
    final absVal = value.abs();
    final sign = value < 0 ? '-' : '';
    if (absVal >= 10000000) {
      return '$sign৳${(absVal / 10000000).toStringAsFixed(1)}Cr';
    }
    if (absVal >= 100000) {
      return '$sign৳${(absVal / 100000).toStringAsFixed(1)}L';
    }
    if (absVal >= 1000) {
      final k = absVal / 1000;
      return '$sign৳${k >= 100 ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}k';
    }
    return '$sign৳${absVal.toStringAsFixed(0)}';
  }

  String _formatCompactNumber(double value) {
    final absVal = value.abs();
    if (absVal >= 1000000) {
      return '${(absVal / 1000000).toStringAsFixed(1)}M';
    }
    if (absVal >= 1000) {
      final k = absVal / 1000;
      return '${k >= 100 ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}k';
    }
    return absVal.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 920;
    final currencyFmt = NumberFormat.currency(symbol: '৳', decimalDigits: 0);
    final qtyFmt = NumberFormat('#,##0');

    final products = context.watch<ProductProvider>().products;
    final demands = context.watch<DemandProvider>().demands;
    final groups = context.watch<GroupProvider>().groups;
    final orders = context.watch<OrderProvider>().orders;
    final dashboardData = context.watch<AdminDashboardProvider>().dashboardData;

    final totalProductValue = products.fold<double>(
      0.0,
      (sum, p) => sum + (p.minimumPrice * p.quantity),
    );
    final totalProductVolume = products.fold<double>(
      0.0,
      (sum, p) => sum + p.quantity,
    );
    final totalDemandValue = demands.fold<double>(
      0.0,
      (sum, d) => sum + (d.callingPrice * d.quantity),
    );
    final totalDemandVolume = demands.fold<double>(
      0.0,
      (sum, d) => sum + d.quantity,
    );
    final avgSupplyPrice = totalProductVolume > 0
        ? totalProductValue / totalProductVolume
        : 0.0;
    final avgDemandPrice = totalDemandVolume > 0
        ? totalDemandValue / totalDemandVolume
        : 0.0;

    final categoryBars = _buildCategoryBars(products);
    if (categoryBars.isEmpty) {
      _selectedBarIndex = 0;
      _selectedDonutIndex = null;
    } else {
      if (_selectedBarIndex >= categoryBars.length) {
        _selectedBarIndex = 0;
      }
      if (_selectedDonutIndex != null &&
          _selectedDonutIndex! >= categoryBars.length) {
        _selectedDonutIndex = null;
      }
    }

    final totalRecords = products.length + demands.length + groups.length;
    final activeOrdersCount = dashboardData?.activeOrders ?? orders.length;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: RefreshIndicator(
        color: AppColors.primary,
        displacement: 60,
        onRefresh: _refreshAnalyticsData,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            _buildHeroAppBar(
              context,
              totalListings: totalRecords,
              totalSupplyValue: totalProductValue,
            ),
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 28 : 16,
                vertical: 20,
              ),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_isRefreshing) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: const LinearProgressIndicator(
                              minHeight: 3,
                              backgroundColor: Color(0xFFE2E8F0),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // ── 1. Key Insights Strip ────────────────────────────
                        _buildInsightsStrip(
                          currencyFmt: currencyFmt,
                          categoryBars: categoryBars,
                          totalProductValue: totalProductValue,
                          totalProductVolume: totalProductVolume,
                          totalDemandVolume: totalDemandVolume,
                          avgSupplyPrice: avgSupplyPrice,
                          avgDemandPrice: avgDemandPrice,
                          pendingKyc: dashboardData?.pendingKyc ?? 0,
                        ),
                        const SizedBox(height: 18),

                        // ── 2. Executive KPI Grid ────────────────────────────
                        _buildKpiMetricsGrid(
                          currencyFmt: currencyFmt,
                          qtyFmt: qtyFmt,
                          totalSupplyValue: totalProductValue,
                          totalSupplyVolume: totalProductVolume,
                          totalDemandValue: totalDemandValue,
                          totalDemandVolume: totalDemandVolume,
                          totalRevenue: dashboardData?.totalRevenue ?? 0,
                          activeEscrow: dashboardData?.activeEscrow ?? 0,
                          activeProductsCount:
                              dashboardData?.activeProducts ?? products.length,
                          demandsCount: demands.length,
                          activeOrdersCount: activeOrdersCount,
                          totalUsers: dashboardData?.totalUsers ?? 0,
                          totalFarmers: dashboardData?.totalFarmers ?? 0,
                          totalBuyers: dashboardData?.totalBuyers ?? 0,
                          pendingKyc: dashboardData?.pendingKyc ?? 0,
                        ),
                        const SizedBox(height: 20),

                        // ── 3. Interactive Category Bar Chart ────────────────
                        _buildInteractiveCategoryChartCard(
                          currencyFmt: currencyFmt,
                          qtyFmt: qtyFmt,
                          bars: categoryBars,
                          totalValue: totalProductValue,
                          totalVolume: totalProductVolume,
                          totalCount: products.length,
                        ),
                        const SizedBox(height: 20),

                        // ── 4. Donut Share + Supply vs Demand Charts ─────────
                        if (isDesktop)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 6,
                                child: _buildCategoryDonutCard(
                                  currencyFmt: currencyFmt,
                                  qtyFmt: qtyFmt,
                                  bars: categoryBars,
                                  totalValue: totalProductValue,
                                ),
                              ),
                              const SizedBox(width: 20),
                              Expanded(
                                flex: 5,
                                child: _buildSupplyDemandBalanceCard(
                                  currencyFmt: currencyFmt,
                                  qtyFmt: qtyFmt,
                                  supplyVolume: totalProductVolume,
                                  demandVolume: totalDemandVolume,
                                  supplyValue: totalProductValue,
                                  demandValue: totalDemandValue,
                                  avgSupplyPrice: avgSupplyPrice,
                                  avgDemandPrice: avgDemandPrice,
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _buildCategoryDonutCard(
                            currencyFmt: currencyFmt,
                            qtyFmt: qtyFmt,
                            bars: categoryBars,
                            totalValue: totalProductValue,
                          ),
                          const SizedBox(height: 18),
                          _buildSupplyDemandBalanceCard(
                            currencyFmt: currencyFmt,
                            qtyFmt: qtyFmt,
                            supplyVolume: totalProductVolume,
                            demandVolume: totalDemandVolume,
                            supplyValue: totalProductValue,
                            demandValue: totalDemandValue,
                            avgSupplyPrice: avgSupplyPrice,
                            avgDemandPrice: avgDemandPrice,
                          ),
                        ],
                        const SizedBox(height: 20),

                        // ── 5. Platform Mix & Marketplace Channels ───────────
                        if (isDesktop)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 6,
                                child: _buildPlatformMixCard(
                                  products: products,
                                  groups: groups,
                                  totalUsers: dashboardData?.totalUsers ?? 0,
                                  totalFarmers:
                                      dashboardData?.totalFarmers ?? 0,
                                  totalBuyers: dashboardData?.totalBuyers ?? 0,
                                  pendingKyc: dashboardData?.pendingKyc ?? 0,
                                  qtyFmt: qtyFmt,
                                ),
                              ),
                              const SizedBox(width: 20),
                              Expanded(
                                flex: 5,
                                child: _buildChannelBreakdownCard(
                                  products: products,
                                  demands: demands,
                                  groups: groups,
                                  orders: orders,
                                  activeOrdersCount: activeOrdersCount,
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _buildPlatformMixCard(
                            products: products,
                            groups: groups,
                            totalUsers: dashboardData?.totalUsers ?? 0,
                            totalFarmers: dashboardData?.totalFarmers ?? 0,
                            totalBuyers: dashboardData?.totalBuyers ?? 0,
                            pendingKyc: dashboardData?.pendingKyc ?? 0,
                            qtyFmt: qtyFmt,
                          ),
                          const SizedBox(height: 18),
                          _buildChannelBreakdownCard(
                            products: products,
                            demands: demands,
                            groups: groups,
                            orders: orders,
                            activeOrdersCount: activeOrdersCount,
                          ),
                        ],
                        const SizedBox(height: 20),

                        // ── 6. Ranked Top Commodities Table ──────────────────
                        _buildTopCommoditiesCard(
                          currencyFmt: currencyFmt,
                          qtyFmt: qtyFmt,
                          products: products,
                          totalSupplyValue: totalProductValue,
                        ),
                        const SizedBox(height: 36),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_CategoryMetric> _buildCategoryBars(List<Product> products) {
    final Map<String, List<Product>> grouped = {};
    for (final p in products) {
      final key = p.category.trim().isNotEmpty ? p.category.trim() : 'Other';
      grouped.putIfAbsent(key, () => []).add(p);
    }

    final list = grouped.entries.map((entry) {
      final value = entry.value.fold<double>(
        0.0,
        (s, p) => s + (p.minimumPrice * p.quantity),
      );
      final volume = entry.value.fold<double>(0.0, (s, p) => s + p.quantity);
      return _CategoryMetric(
        label: entry.key,
        value: value,
        volume: volume,
        count: entry.value.length,
      );
    }).toList();

    list.sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  // ─── Hero SliverAppBar ──────────────────────────────────────────────────────

  Widget _buildHeroAppBar(
    BuildContext context, {
    required int totalListings,
    required double totalSupplyValue,
  }) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final syncedLabel = _lastSyncedAt != null
        ? 'Updated ${DateFormat('hh:mm a').format(_lastSyncedAt!)}'
        : 'Live server metrics';

    return SliverAppBar(
      key: const ValueKey('analytics-hero-appbar'),
      pinned: true,
      expandedHeight: 168,
      collapsedHeight: kToolbarHeight,
      backgroundColor: const Color(0xFF14532D),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 2,
      shadowColor: Colors.black38,
      leading: canPop
          ? const BackButton(color: Colors.white)
          : IconButton(
              icon: const Icon(
                Icons.menu_rounded,
                color: Colors.white,
                size: 24,
              ),
              tooltip: 'Menu',
              onPressed: _openDrawer,
            ),
      title: Text(
        'Analytics & Insights',
        style: GoogleFonts.outfit(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 18,
          letterSpacing: 0.2,
        ),
      ),
      actions: [
        IconButton(
          icon: _isRefreshing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(
                  Icons.refresh_rounded,
                  color: Colors.white,
                  size: 22,
                ),
          tooltip: 'Refresh Analytics',
          onPressed: _isRefreshing ? null : _refreshAnalyticsData,
        ),
        const SizedBox(width: 6),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0F3D21),
                Color(0xFF1B5E20),
                Color(0xFF2E7D32),
              ],
            ),
          ),
          alignment: Alignment.bottomLeft,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: SafeArea(
            top: false,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                  child: const Icon(
                    Icons.insights_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: Color(0xFF4ADE80),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              syncedLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Marketplace Intelligence',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        'Supply, demand, pricing & user trends at a glance',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$totalListings records',
                        style: GoogleFonts.outfit(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 10.5,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        _formatCompactTaka(totalSupplyValue),
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── 1. Executive Insights Strip ────────────────────────────────────────────

  Widget _buildInsightsStrip({
    required NumberFormat currencyFmt,
    required List<_CategoryMetric> categoryBars,
    required double totalProductValue,
    required double totalProductVolume,
    required double totalDemandVolume,
    required double avgSupplyPrice,
    required double avgDemandPrice,
    required int pendingKyc,
  }) {
    final insights = <_InsightBadge>[];

    if (categoryBars.isNotEmpty && totalProductValue > 0) {
      final top = categoryBars.first;
      final share = ((top.value / totalProductValue) * 100).round();
      insights.add(
        _InsightBadge(
          icon: Icons.emoji_events_outlined,
          color: const Color(0xFF16A34A),
          title: 'Top Category',
          detail: '${top.label} leads with $share% of listed value',
        ),
      );
    }

    if (totalProductVolume > 0 || totalDemandVolume > 0) {
      final ratio = totalDemandVolume > 0
          ? totalProductVolume / totalDemandVolume
          : 0.0;
      final String detail;
      final Color color;
      if (totalDemandVolume == 0) {
        detail = 'No active demand volume yet';
        color = const Color(0xFF64748B);
      } else if (ratio >= 1.25) {
        detail = 'Supply surplus (${ratio.toStringAsFixed(1)}x demand)';
        color = const Color(0xFF0D9488);
      } else if (ratio <= 0.8) {
        detail =
            'High demand (${(1 / ratio.clamp(0.01, 100)).toStringAsFixed(1)}x supply)';
        color = const Color(0xFFEA580C);
      } else {
        detail = 'Balanced supply & demand';
        color = const Color(0xFF2563EB);
      }
      insights.add(
        _InsightBadge(
          icon: Icons.balance_rounded,
          color: color,
          title: 'Market Balance',
          detail: detail,
        ),
      );
    }

    if (avgSupplyPrice > 0 || avgDemandPrice > 0) {
      insights.add(
        _InsightBadge(
          icon: Icons.price_change_outlined,
          color: const Color(0xFF7C3AED),
          title: 'Avg. Price / KG',
          detail:
              'Supply ${currencyFmt.format(avgSupplyPrice)} vs Demand ${currencyFmt.format(avgDemandPrice)}',
        ),
      );
    }

    if (pendingKyc > 0) {
      insights.add(
        _InsightBadge(
          icon: Icons.verified_user_outlined,
          color: const Color(0xFFD97706),
          title: 'Action Needed',
          detail: '$pendingKyc user${pendingKyc == 1 ? '' : 's'} awaiting KYC',
        ),
      );
    }

    if (insights.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: EdgeInsets.zero,
      child: Row(
        children: [
          for (int i = 0; i < insights.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: insights[i].color.withValues(alpha: 0.22),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.025),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: insights[i].color.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      insights[i].icon,
                      size: 16,
                      color: insights[i].color,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        insights[i].title.toUpperCase(),
                        style: GoogleFonts.outfit(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: insights[i].color,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        insights[i].detail,
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── 2. KPI Metrics Grid ────────────────────────────────────────────────────

  Widget _buildKpiMetricsGrid({
    required NumberFormat currencyFmt,
    required NumberFormat qtyFmt,
    required double totalSupplyValue,
    required double totalSupplyVolume,
    required double totalDemandValue,
    required double totalDemandVolume,
    required double totalRevenue,
    required double activeEscrow,
    required int activeProductsCount,
    required int demandsCount,
    required int activeOrdersCount,
    required int totalUsers,
    required int totalFarmers,
    required int totalBuyers,
    required int pendingKyc,
  }) {
    final kpis = [
      _KpiItem(
        title: 'Listed Supply Value',
        value: _formatCompactTaka(totalSupplyValue),
        badge: '$activeProductsCount active',
        subtitle:
            '${qtyFmt.format(totalSupplyVolume)} KG • Rev ${currencyFmt.format(totalRevenue)}',
        icon: Icons.inventory_2_rounded,
        color: const Color(0xFF16A34A),
      ),
      _KpiItem(
        title: 'Active Demand Value',
        value: _formatCompactTaka(totalDemandValue),
        badge: '$demandsCount open',
        subtitle: '${qtyFmt.format(totalDemandVolume)} KG requested',
        icon: Icons.campaign_rounded,
        color: const Color(0xFFEA580C),
      ),
      _KpiItem(
        title: 'Active Orders & Escrow',
        value: '$activeOrdersCount',
        badge: 'Escrow',
        subtitle: '${currencyFmt.format(activeEscrow)} currently protected',
        icon: Icons.shield_rounded,
        color: const Color(0xFF2563EB),
      ),
      _KpiItem(
        title: 'Registered Users',
        value: '$totalUsers',
        badge: pendingKyc > 0 ? '$pendingKyc KYC pending' : 'KYC clear',
        badgeColor: pendingKyc > 0
            ? const Color(0xFFD97706)
            : const Color(0xFF16A34A),
        subtitle: '$totalFarmers farmers • $totalBuyers buyers',
        icon: Icons.people_rounded,
        color: const Color(0xFF7C3AED),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= 880 ? 4 : (width >= 480 ? 2 : 1);
        final childAspectRatio = crossAxisCount == 4
            ? 1.55
            : (crossAxisCount == 2 ? 1.85 : 2.9);

        return GridView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: childAspectRatio,
          ),
          itemCount: kpis.length,
          itemBuilder: (context, index) => _buildKpiCard(kpis[index]),
        );
      },
    );
  }

  Widget _buildKpiCard(_KpiItem item) {
    final badgeColor = item.badgeColor ?? item.color;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E9EE)),
        boxShadow: [
          BoxShadow(
            color: item.color.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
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
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(item.icon, color: item.color, size: 18),
              ),
              const Spacer(),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    item.badge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                  letterSpacing: -0.3,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 1),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: const Color(0xFF475569),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                item.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 10.5,
                  color: const Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── 3. Interactive Category Bar Chart Card ─────────────────────────────────

  Widget _buildInteractiveCategoryChartCard({
    required NumberFormat currencyFmt,
    required NumberFormat qtyFmt,
    required List<_CategoryMetric> bars,
    required double totalValue,
    required double totalVolume,
    required int totalCount,
  }) {
    return _SectionCard(
      icon: Icons.bar_chart_rounded,
      iconColor: const Color(0xFF16A34A),
      title: 'Category Performance Overview',
      subtitle: 'Tap any bar to inspect value, volume, share & average price',
      trailing: _buildMetricSegmentedToggle(),
      children: [
        if (bars.isEmpty)
          const EmptyStateWidget(
            icon: Icons.bar_chart_rounded,
            title: 'No Category Data Yet',
            subtitle:
                'Category performance bars will appear once products are loaded.',
          )
        else ...[
          _buildSelectedCategoryBanner(
            bar: bars[_selectedBarIndex],
            color: _palette[_selectedBarIndex % _palette.length],
            currencyFmt: currencyFmt,
            qtyFmt: qtyFmt,
            totalValue: totalValue,
            totalVolume: totalVolume,
            totalCount: totalCount,
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final minChartWidth = bars.length * 68.0 + 48.0;
              final chartWidth = math.max(constraints.maxWidth, minChartWidth);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: chartWidth,
                  height: 230,
                  child: _InteractiveAxisBarChart(
                    bars: bars,
                    metric: _chartMetric,
                    selectedIndex: _selectedBarIndex,
                    palette: _palette,
                    formatCompactTaka: _formatCompactTaka,
                    formatCompactNumber: _formatCompactNumber,
                    onSelect: (index) =>
                        setState(() => _selectedBarIndex = index),
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildMetricSegmentedToggle() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildToggleChip('Value', _CategoryChartMetric.value),
          _buildToggleChip('Volume', _CategoryChartMetric.volume),
          _buildToggleChip('Count', _CategoryChartMetric.listings),
        ],
      ),
    );
  }

  Widget _buildToggleChip(String label, _CategoryChartMetric mode) {
    final isSelected = _chartMetric == mode;
    return GestureDetector(
      onTap: () => setState(() => _chartMetric = mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.07),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : [],
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? AppColors.primary : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedCategoryBanner({
    required _CategoryMetric bar,
    required Color color,
    required NumberFormat currencyFmt,
    required NumberFormat qtyFmt,
    required double totalValue,
    required double totalVolume,
    required int totalCount,
  }) {
    final sharePct = switch (_chartMetric) {
      _CategoryChartMetric.value =>
        totalValue > 0 ? (bar.value / totalValue) * 100 : 0.0,
      _CategoryChartMetric.volume =>
        totalVolume > 0 ? (bar.volume / totalVolume) * 100 : 0.0,
      _CategoryChartMetric.listings =>
        totalCount > 0 ? (bar.count / totalCount) * 100 : 0.0,
    };
    final avgPrice = bar.volume > 0 ? bar.value / bar.volume : 0.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Wrap(
        spacing: 18,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                bar.label,
                style: GoogleFonts.outfit(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${sharePct.toStringAsFixed(1)}% share',
                  style: GoogleFonts.outfit(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          _InlineMetricStat(
            label: 'Value',
            value: currencyFmt.format(bar.value),
          ),
          _InlineMetricStat(
            label: 'Volume',
            value: '${qtyFmt.format(bar.volume)} KG',
          ),
          _InlineMetricStat(
            label: 'Avg/KG',
            value: currencyFmt.format(avgPrice),
          ),
          _InlineMetricStat(
            label: 'Listings',
            value: '${bar.count}',
          ),
        ],
      ),
    );
  }

  // ─── 4a. Interactive Supply Value Donut Chart Card ──────────────────────────

  Widget _buildCategoryDonutCard({
    required NumberFormat currencyFmt,
    required NumberFormat qtyFmt,
    required List<_CategoryMetric> bars,
    required double totalValue,
  }) {
    final activeIdx = (_selectedDonutIndex != null &&
            _selectedDonutIndex! < bars.length)
        ? _selectedDonutIndex
        : null;
    final centerTitle = activeIdx != null ? bars[activeIdx].label : 'Total Supply';
    final centerValue = activeIdx != null
        ? _formatCompactTaka(bars[activeIdx].value)
        : _formatCompactTaka(totalValue);
    final centerSub = activeIdx != null && totalValue > 0
        ? '${((bars[activeIdx].value / totalValue) * 100).toStringAsFixed(1)}%'
        : '${bars.length} categories';

    return _SectionCard(
      icon: Icons.donut_large_rounded,
      iconColor: const Color(0xFF2563EB),
      title: 'Supply Value Distribution',
      subtitle: 'Tap a slice or category row to focus share',
      children: [
        if (bars.isEmpty || totalValue <= 0)
          const EmptyStateWidget(
            icon: Icons.pie_chart_outline_rounded,
            title: 'No Distribution Data',
            subtitle: 'Add active product listings to view category shares.',
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final sideBySide = constraints.maxWidth >= 460;
              final donut = SizedBox(
                width: 184,
                height: 184,
                child: _InteractiveDonutChart(
                  bars: bars,
                  totalValue: totalValue,
                  palette: _palette,
                  selectedIndex: activeIdx,
                  centerTitle: centerTitle,
                  centerValue: centerValue,
                  centerSubtitle: centerSub,
                  onSelect: (index) {
                    setState(() {
                      _selectedDonutIndex =
                          _selectedDonutIndex == index ? null : index;
                    });
                  },
                ),
              );

              final legend = Column(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(bars.length, (i) {
                  final c = bars[i];
                  final color = _palette[i % _palette.length];
                  final sharePct = totalValue > 0
                      ? (c.value / totalValue) * 100
                      : 0.0;
                  final selected = activeIdx == i;

                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedDonutIndex =
                            _selectedDonutIndex == i ? null : i;
                      });
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? color.withValues(alpha: 0.09)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? color.withValues(alpha: 0.35)
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontSize: 12.5,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                                Text(
                                  '${qtyFmt.format(c.volume)} KG • ${c.count} items',
                                  style: GoogleFonts.outfit(
                                    fontSize: 10.5,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                currencyFmt.format(c.value),
                                style: GoogleFonts.outfit(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0F172A),
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              Text(
                                '${sharePct.toStringAsFixed(1)}%',
                                style: GoogleFonts.outfit(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: color,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              );

              if (sideBySide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    donut,
                    const SizedBox(width: 22),
                    Expanded(child: legend),
                  ],
                );
              }
              return Column(
                children: [
                  Center(child: donut),
                  const SizedBox(height: 18),
                  legend,
                ],
              );
            },
          ),
      ],
    );
  }

  // ─── 4b. Supply vs Demand Balance Comparison Card ───────────────────────────

  Widget _buildSupplyDemandBalanceCard({
    required NumberFormat currencyFmt,
    required NumberFormat qtyFmt,
    required double supplyVolume,
    required double demandVolume,
    required double supplyValue,
    required double demandValue,
    required double avgSupplyPrice,
    required double avgDemandPrice,
  }) {
    final ratio = demandVolume > 0 ? supplyVolume / demandVolume : 0.0;
    final String statusText;
    final Color statusColor;
    if (supplyVolume == 0 && demandVolume == 0) {
      statusText = 'No Data';
      statusColor = const Color(0xFF64748B);
    } else if (demandVolume == 0) {
      statusText = 'Supply Only';
      statusColor = const Color(0xFF16A34A);
    } else if (ratio >= 1.25) {
      statusText = 'Surplus';
      statusColor = const Color(0xFF0D9488);
    } else if (ratio <= 0.8) {
      statusText = 'High Demand';
      statusColor = const Color(0xFFEA580C);
    } else {
      statusText = 'Balanced';
      statusColor = const Color(0xFF2563EB);
    }

    return _SectionCard(
      icon: Icons.compare_arrows_rounded,
      iconColor: const Color(0xFFEA580C),
      title: 'Supply vs Demand',
      subtitle: 'Live comparison of active market volume & value',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: statusColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          statusText,
          style: GoogleFonts.outfit(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: statusColor,
          ),
        ),
      ),
      children: [
        // Grouped Bar Visual
        _ComparisonBarGroup(
          label: 'Total Market Volume (KG)',
          primaryLabel: 'Supply',
          primaryValue: supplyVolume,
          primaryText: '${qtyFmt.format(supplyVolume)} KG',
          primaryColor: const Color(0xFF16A34A),
          secondaryLabel: 'Demand',
          secondaryValue: demandVolume,
          secondaryText: '${qtyFmt.format(demandVolume)} KG',
          secondaryColor: const Color(0xFFEA580C),
        ),
        const SizedBox(height: 18),
        _ComparisonBarGroup(
          label: 'Estimated Market Value (৳)',
          primaryLabel: 'Supply',
          primaryValue: supplyValue,
          primaryText: _formatCompactTaka(supplyValue),
          primaryColor: const Color(0xFF16A34A),
          secondaryLabel: 'Demand',
          secondaryValue: demandValue,
          secondaryText: _formatCompactTaka(demandValue),
          secondaryColor: const Color(0xFFEA580C),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Avg. Supply Price',
                      style: GoogleFonts.outfit(
                        fontSize: 10.5,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${currencyFmt.format(avgSupplyPrice)} / KG',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF16A34A),
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 30, color: const Color(0xFFE2E8F0)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Avg. Demand Price',
                      style: GoogleFonts.outfit(
                        fontSize: 10.5,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${currencyFmt.format(avgDemandPrice)} / KG',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFEA580C),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── 5a. Platform Mix (Trade Types, Users, Buying Groups Fill) ─────────────

  Widget _buildPlatformMixCard({
    required List<Product> products,
    required List<BuyingGroup> groups,
    required int totalUsers,
    required int totalFarmers,
    required int totalBuyers,
    required int pendingKyc,
    required NumberFormat qtyFmt,
  }) {
    final auctionCount =
        products.where((p) => p.tradeType == TradeType.auction).length;
    final negotiationCount =
        products.where((p) => p.tradeType == TradeType.negotiation).length;
    final bothCount =
        products.where((p) => p.tradeType == TradeType.both).length;
    final totalProducts = products.length;

    final otherUsers = math.max(0, totalUsers - totalFarmers - totalBuyers);
    final userDenom = math.max(1, totalUsers);

    final totalTargetQty = groups.fold<double>(
      0.0,
      (s, g) => s + g.targetQuantity,
    );
    final totalFilledQty = groups.fold<double>(
      0.0,
      (s, g) => s + g.filledQuantity,
    );
    final groupFillRatio = totalTargetQty > 0
        ? (totalFilledQty / totalTargetQty).clamp(0.0, 1.0)
        : 0.0;

    return _SectionCard(
      icon: Icons.pie_chart_rounded,
      iconColor: const Color(0xFF7C3AED),
      title: 'Platform Activity Mix',
      subtitle: 'Listing modes, user composition & group buying progress',
      children: [
        // Trade types segmented bar
        _MixSectionHeader(
          title: 'Product Trade Modes',
          trailing: '$totalProducts listings',
        ),
        const SizedBox(height: 8),
        MiniSegmentedBar(
          height: 10,
          segments: [
            MiniBarSegment(
              fraction: totalProducts > 0 ? auctionCount / totalProducts : 0,
              color: const Color(0xFFEA580C),
            ),
            MiniBarSegment(
              fraction:
                  totalProducts > 0 ? negotiationCount / totalProducts : 0,
              color: const Color(0xFF2563EB),
            ),
            MiniBarSegment(
              fraction: totalProducts > 0 ? bothCount / totalProducts : 0,
              color: const Color(0xFF0D9488),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            _LegendDot(
              color: const Color(0xFFEA580C),
              label: 'Auction ($auctionCount)',
            ),
            _LegendDot(
              color: const Color(0xFF2563EB),
              label: 'Negotiation ($negotiationCount)',
            ),
            _LegendDot(
              color: const Color(0xFF0D9488),
              label: 'Both ($bothCount)',
            ),
          ],
        ),
        const SizedBox(height: 18),

        // User mix segmented bar
        _MixSectionHeader(
          title: 'User Role Distribution',
          trailing: '$totalUsers users',
        ),
        const SizedBox(height: 8),
        MiniSegmentedBar(
          height: 10,
          segments: [
            MiniBarSegment(
              fraction: totalUsers > 0 ? totalFarmers / userDenom : 0,
              color: const Color(0xFF16A34A),
            ),
            MiniBarSegment(
              fraction: totalUsers > 0 ? totalBuyers / userDenom : 0,
              color: const Color(0xFF2563EB),
            ),
            MiniBarSegment(
              fraction: totalUsers > 0 ? otherUsers / userDenom : 0,
              color: const Color(0xFF7C3AED),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            _LegendDot(
              color: const Color(0xFF16A34A),
              label: 'Farmers ($totalFarmers)',
            ),
            _LegendDot(
              color: const Color(0xFF2563EB),
              label: 'Buyers ($totalBuyers)',
            ),
            if (otherUsers > 0)
              _LegendDot(
                color: const Color(0xFF7C3AED),
                label: 'Admin/Other ($otherUsers)',
              ),
            if (pendingKyc > 0)
              _LegendDot(
                color: const Color(0xFFD97706),
                label: '$pendingKyc Pending KYC',
              ),
          ],
        ),
        const SizedBox(height: 18),

        // Buying group fill ring gauge
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              MiniRingGauge(
                ratio: groupFillRatio,
                color: const Color(0xFF2563EB),
                trackColor: const Color(0xFFDBEAFE),
                centerLabel: '${(groupFillRatio * 100).round()}%',
                size: 56,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Buying Group Fulfillment',
                      style: GoogleFonts.outfit(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      groups.isEmpty
                          ? 'No active buying groups'
                          : '${qtyFmt.format(totalFilledQty)} / ${qtyFmt.format(totalTargetQty)} KG filled across ${groups.length} groups',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── 5b. Marketplace Channels Breakdown ─────────────────────────────────────

  Widget _buildChannelBreakdownCard({
    required List<Product> products,
    required List<DemandPost> demands,
    required List<BuyingGroup> groups,
    required List<Order> orders,
    required int activeOrdersCount,
  }) {
    final ordersCount = math.max(activeOrdersCount, orders.length);
    final total =
        products.length + demands.length + groups.length + ordersCount;
    final stages = [
      _ChannelStage(
        name: 'Product Listings',
        subtitle: 'Active farmer supplies',
        icon: Icons.storefront_rounded,
        count: products.length,
        percentage: total > 0 ? (products.length / total) * 100 : 0.0,
        color: const Color(0xFF16A34A),
      ),
      _ChannelStage(
        name: 'Active Demands',
        subtitle: 'Open buyer requests',
        icon: Icons.campaign_rounded,
        count: demands.length,
        percentage: total > 0 ? (demands.length / total) * 100 : 0.0,
        color: const Color(0xFFEA580C),
      ),
      _ChannelStage(
        name: 'Buying Groups',
        subtitle: 'Bulk pooling pools',
        icon: Icons.groups_rounded,
        count: groups.length,
        percentage: total > 0 ? (groups.length / total) * 100 : 0.0,
        color: const Color(0xFF2563EB),
      ),
      _ChannelStage(
        name: 'Active Orders',
        subtitle: 'Orders in fulfillment',
        icon: Icons.receipt_long_rounded,
        count: ordersCount,
        percentage: total > 0 ? (ordersCount / total) * 100 : 0.0,
        color: const Color(0xFF7C3AED),
      ),
    ];

    return _SectionCard(
      icon: Icons.hub_rounded,
      iconColor: const Color(0xFF0D9488),
      title: 'Marketplace Channels',
      subtitle: '$total live records distributed across core flows',
      children: [
        for (int i = 0; i < stages.length; i++) ...[
          if (i > 0) const SizedBox(height: 15),
          _ChannelProgressRow(stage: stages[i]),
        ],
      ],
    );
  }

  // ─── 6. Ranked Top Commodities Table ────────────────────────────────────────

  Widget _buildTopCommoditiesCard({
    required NumberFormat currencyFmt,
    required NumberFormat qtyFmt,
    required List<Product> products,
    required double totalSupplyValue,
  }) {
    final sorted = List<Product>.from(products)
      ..sort((a, b) {
        switch (_commoditySort) {
          case _CommoditySortMode.volume:
            return b.quantity.compareTo(a.quantity);
          case _CommoditySortMode.price:
            return b.minimumPrice.compareTo(a.minimumPrice);
          case _CommoditySortMode.value:
            return (b.minimumPrice * b.quantity).compareTo(
              a.minimumPrice * a.quantity,
            );
        }
      });
    final top = sorted.take(10).toList();

    return _SectionCard(
      icon: Icons.leaderboard_rounded,
      iconColor: const Color(0xFF16A34A),
      title: 'Top Commodities',
      subtitle: 'Top ${top.length} products ranked by selected metric',
      trailing: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSortChip('Value', _CommoditySortMode.value),
            _buildSortChip('Volume', _CommoditySortMode.volume),
            _buildSortChip('Price', _CommoditySortMode.price),
          ],
        ),
      ),
      children: [
        if (top.isEmpty)
          const EmptyStateWidget(
            icon: Icons.eco_outlined,
            title: 'No Commodities Listed',
            subtitle: 'Server products will populate this ranking automatically.',
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 22,
              horizontalMargin: 8,
              dataRowMinHeight: 50,
              dataRowMaxHeight: 58,
              headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
              headingTextStyle: GoogleFonts.outfit(
                fontWeight: FontWeight.w700,
                color: const Color(0xFF475569),
                fontSize: 11.5,
              ),
              dataTextStyle: GoogleFonts.outfit(
                fontSize: 12.5,
                color: const Color(0xFF0F172A),
              ),
              columns: const [
                DataColumn(label: Text('#')),
                DataColumn(label: Text('Product')),
                DataColumn(label: Text('Category')),
                DataColumn(label: Text('Mode')),
                DataColumn(label: Text('Quantity')),
                DataColumn(label: Text('Min Price')),
                DataColumn(label: Text('Total Value')),
                DataColumn(label: Text('Share')),
              ],
              rows: List.generate(top.length, (index) {
                final p = top[index];
                final total = p.minimumPrice * p.quantity;
                final share = totalSupplyValue > 0
                    ? (total / totalSupplyValue).clamp(0.0, 1.0)
                    : 0.0;
                final modeColor = p.tradeType == TradeType.auction
                    ? const Color(0xFFEA580C)
                    : (p.tradeType == TradeType.both
                          ? const Color(0xFF0D9488)
                          : const Color(0xFF2563EB));
                final modeText = p.tradeType == TradeType.auction
                    ? 'Auction'
                    : (p.tradeType == TradeType.both ? 'Both' : 'Negotiation');

                return DataRow(
                  cells: [
                    DataCell(_RankBadge(rank: index + 1)),
                    DataCell(
                      Text(
                        p.productName,
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          p.category,
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: modeColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          modeText,
                          style: GoogleFonts.outfit(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: modeColor,
                          ),
                        ),
                      ),
                    ),
                    DataCell(Text('${qtyFmt.format(p.quantity)} ${p.unit}')),
                    DataCell(
                      Text('${currencyFmt.format(p.minimumPrice)}/${p.unit}'),
                    ),
                    DataCell(
                      Text(
                        currencyFmt.format(total),
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF14532D),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    DataCell(
                      SizedBox(
                        width: 92,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${(share * 100).toStringAsFixed(1)}%',
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF16A34A),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 3),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: share,
                                minHeight: 5,
                                backgroundColor: const Color(0xFFE2E8F0),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFF16A34A),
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
            ),
          ),
      ],
    );
  }

  Widget _buildSortChip(String label, _CommoditySortMode mode) {
    final isSelected = _commoditySort == mode;
    return GestureDetector(
      onTap: () => setState(() => _commoditySort = mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.07),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : [],
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? AppColors.primary : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// REUSABLE SECTION CARD & VISUAL WIDGETS
// ═══════════════════════════════════════════════════════════════════════════════

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final List<Widget> children;

  const _SectionCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.trailing,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E9EE)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, size: 19, color: iconColor),
                  ),
                  const SizedBox(width: 11),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          subtitle,
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFFEEF2F6)),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _InteractiveAxisBarChart extends StatelessWidget {
  final List<_CategoryMetric> bars;
  final _CategoryChartMetric metric;
  final int selectedIndex;
  final List<Color> palette;
  final String Function(double) formatCompactTaka;
  final String Function(double) formatCompactNumber;
  final ValueChanged<int> onSelect;

  const _InteractiveAxisBarChart({
    required this.bars,
    required this.metric,
    required this.selectedIndex,
    required this.palette,
    required this.formatCompactTaka,
    required this.formatCompactNumber,
    required this.onSelect,
  });

  double _valueOf(_CategoryMetric m) => switch (metric) {
    _CategoryChartMetric.value => m.value,
    _CategoryChartMetric.volume => m.volume,
    _CategoryChartMetric.listings => m.count.toDouble(),
  };

  double _niceMax(double raw) {
    if (raw <= 0) return 10;
    final exp = (math.log(raw) / math.ln10).floor();
    final mag = math.pow(10, exp).toDouble();
    final norm = raw / mag;
    final niceNorm = norm <= 1.2
        ? 1.2
        : norm <= 1.5
        ? 1.5
        : norm <= 2
        ? 2.0
        : norm <= 3
        ? 3.0
        : norm <= 4
        ? 4.0
        : norm <= 5
        ? 5.0
        : norm <= 8
        ? 8.0
        : 10.0;
    return niceNorm * mag;
  }

  String _formatAxis(double v) => switch (metric) {
    _CategoryChartMetric.value => formatCompactTaka(v),
    _CategoryChartMetric.volume => formatCompactNumber(v),
    _CategoryChartMetric.listings => v.round().toString(),
  };

  @override
  Widget build(BuildContext context) {
    final rawMax = bars
        .map(_valueOf)
        .fold<double>(0.0, (a, b) => a > b ? a : b);
    final axisMax = _niceMax(rawMax);
    const gridSteps = 4;

    return LayoutBuilder(
      builder: (context, constraints) {
        const yAxisWidth = 52.0;
        const bottomLabelHeight = 28.0;
        const topPad = 24.0;
        final plotWidth = constraints.maxWidth - yAxisWidth;
        final plotHeight = constraints.maxHeight - bottomLabelHeight - topPad;
        final slotWidth = plotWidth / bars.length;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            final x = details.localPosition.dx - yAxisWidth;
            if (x < 0 || x > plotWidth) return;
            final idx = (x / slotWidth).floor().clamp(0, bars.length - 1);
            onSelect(idx);
          },
          child: Stack(
            children: [
              CustomPaint(
                size: Size(constraints.maxWidth, constraints.maxHeight),
                painter: _AxisBarChartPainter(
                  bars: bars,
                  values: bars.map(_valueOf).toList(),
                  axisMax: axisMax,
                  gridSteps: gridSteps,
                  selectedIndex: selectedIndex,
                  palette: palette,
                  yAxisWidth: yAxisWidth,
                  topPad: topPad,
                  plotHeight: plotHeight,
                  formatLabel: _formatAxis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AxisBarChartPainter extends CustomPainter {
  final List<_CategoryMetric> bars;
  final List<double> values;
  final double axisMax;
  final int gridSteps;
  final int selectedIndex;
  final List<Color> palette;
  final double yAxisWidth;
  final double topPad;
  final double plotHeight;
  final String Function(double) formatLabel;

  _AxisBarChartPainter({
    required this.bars,
    required this.values,
    required this.axisMax,
    required this.gridSteps,
    required this.selectedIndex,
    required this.palette,
    required this.yAxisWidth,
    required this.topPad,
    required this.plotHeight,
    required this.formatLabel,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 1;
    final baselinePaint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..strokeWidth = 1.2;

    final plotWidth = size.width - yAxisWidth;

    // 1. Horizontal gridlines & Y-axis labels
    for (int i = 0; i <= gridSteps; i++) {
      final frac = i / gridSteps;
      final y = topPad + plotHeight * (1 - frac);
      final val = axisMax * frac;

      if (i == 0) {
        canvas.drawLine(
          Offset(yAxisWidth, y),
          Offset(size.width, y),
          baselinePaint,
        );
      } else {
        _drawDashed(
          canvas,
          Offset(yAxisWidth, y),
          Offset(size.width, y),
          gridPaint,
        );
      }

      final tp = TextPainter(
        text: TextSpan(
          text: formatLabel(val),
          style: GoogleFonts.outfit(
            fontSize: 10.5,
            color: const Color(0xFF64748B),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(yAxisWidth - tp.width - 8, y - tp.height / 2));
    }

    // 2. Vertical bars + top values + X-axis labels
    final slotWidth = plotWidth / bars.length;
    final barWidth = (slotWidth * 0.56).clamp(18.0, 52.0);

    for (int i = 0; i < bars.length; i++) {
      final centerX = yAxisWidth + slotWidth * i + slotWidth / 2;
      final frac = axisMax > 0 ? (values[i] / axisMax).clamp(0.0, 1.0) : 0.0;
      final barHeight = math.max(values[i] > 0 ? 4.0 : 0.0, plotHeight * frac);
      final isSelected = i == selectedIndex;
      final baseColor = palette[i % palette.length];

      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          centerX - barWidth / 2,
          topPad + plotHeight - barHeight,
          barWidth,
          barHeight,
        ),
        topLeft: const Radius.circular(8),
        topRight: const Radius.circular(8),
      );

      // Subtle selected column backdrop
      if (isSelected) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              centerX - slotWidth * 0.44,
              topPad - 4,
              slotWidth * 0.88,
              plotHeight + 4,
            ),
            const Radius.circular(10),
          ),
          Paint()..color = baseColor.withValues(alpha: 0.07),
        );
      }

      final barPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isSelected
              ? [baseColor, baseColor.withValues(alpha: 0.78)]
              : [
                  baseColor.withValues(alpha: 0.55),
                  baseColor.withValues(alpha: 0.30),
                ],
        ).createShader(rect.outerRect);
      canvas.drawRRect(rect, barPaint);

      // Value label above bar
      final valTp = TextPainter(
        text: TextSpan(
          text: formatLabel(values[i]),
          style: GoogleFonts.outfit(
            fontSize: isSelected ? 11 : 10,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            color: isSelected ? baseColor : const Color(0xFF475569),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      valTp.paint(
        canvas,
        Offset(
          centerX - valTp.width / 2,
          (topPad + plotHeight - barHeight - valTp.height - 5).clamp(
            0.0,
            topPad + plotHeight,
          ),
        ),
      );

      // X-axis category label
      final labelTp = TextPainter(
        text: TextSpan(
          text: bars[i].label,
          style: GoogleFonts.outfit(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? const Color(0xFF0F172A)
                : const Color(0xFF64748B),
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotWidth - 6);
      labelTp.paint(
        canvas,
        Offset(centerX - labelTp.width / 2, topPad + plotHeight + 8),
      );
    }
  }

  void _drawDashed(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 4.0;
    const gap = 4.0;
    final dist = (b - a).distance;
    if (dist <= 0) return;
    final dir = (b - a) / dist;
    double cur = 0;
    while (cur < dist) {
      final end = math.min(cur + dash, dist);
      canvas.drawLine(a + dir * cur, a + dir * end, paint);
      cur += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _AxisBarChartPainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.axisMax != axisMax ||
        oldDelegate.bars != bars ||
        oldDelegate.values != values;
  }
}

class _InteractiveDonutChart extends StatelessWidget {
  final List<_CategoryMetric> bars;
  final double totalValue;
  final List<Color> palette;
  final int? selectedIndex;
  final String centerTitle;
  final String centerValue;
  final String centerSubtitle;
  final ValueChanged<int> onSelect;

  const _InteractiveDonutChart({
    required this.bars,
    required this.totalValue,
    required this.palette,
    required this.selectedIndex,
    required this.centerTitle,
    required this.centerValue,
    required this.centerSubtitle,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final center = Offset(size.width / 2, size.height / 2);

        return GestureDetector(
          onTapDown: (details) {
            final dx = details.localPosition.dx - center.dx;
            final dy = details.localPosition.dy - center.dy;
            final dist = math.sqrt(dx * dx + dy * dy);
            final outerR = math.min(size.width, size.height) / 2;
            if (dist < outerR * 0.45 || dist > outerR) return;
            var angle = math.atan2(dy, dx) + math.pi / 2;
            if (angle < 0) angle += 2 * math.pi;
            double cursor = 0;
            for (int i = 0; i < bars.length; i++) {
              final sweep = totalValue > 0
                  ? (bars[i].value / totalValue) * 2 * math.pi
                  : 0.0;
              if (angle >= cursor && angle < cursor + sweep) {
                onSelect(i);
                return;
              }
              cursor += sweep;
            }
          },
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: size,
                painter: _DonutPainter(
                  bars: bars,
                  totalValue: totalValue,
                  palette: palette,
                  selectedIndex: selectedIndex,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(34),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      centerTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 1),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        centerValue,
                        style: GoogleFonts.outfit(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0F172A),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Text(
                      centerSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: selectedIndex != null
                            ? palette[selectedIndex! % palette.length]
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<_CategoryMetric> bars;
  final double totalValue;
  final List<Color> palette;
  final int? selectedIndex;

  _DonutPainter({
    required this.bars,
    required this.totalValue,
    required this.palette,
    required this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = math.min(size.width, size.height) / 2 - 14;
    const baseStroke = 24.0;

    // Subtle track ring
    canvas.drawCircle(
      center,
      baseRadius,
      Paint()
        ..color = const Color(0xFFF1F5F9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseStroke,
    );

    if (totalValue <= 0 || bars.isEmpty) return;

    final gap = bars.length > 1 ? 0.045 : 0.0;
    double startAngle = -math.pi / 2;

    for (int i = 0; i < bars.length; i++) {
      final share = bars[i].value / totalValue;
      final fullSweep = share * 2 * math.pi;
      final drawSweep = math.max(0.0, fullSweep - gap);
      final isSelected = selectedIndex == i;
      final color = palette[i % palette.length];
      final stroke = isSelected ? baseStroke + 6 : baseStroke;

      if (drawSweep > 0.01) {
        final paint = Paint()
          ..color = (selectedIndex == null || isSelected)
              ? color
              : color.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt;

        canvas.drawArc(
          Rect.fromCircle(
            center: center,
            radius: isSelected ? baseRadius + 2 : baseRadius,
          ),
          startAngle + gap / 2,
          drawSweep,
          false,
          paint,
        );
      }
      startAngle += fullSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.totalValue != totalValue ||
        oldDelegate.bars != bars;
  }
}

class _ComparisonBarGroup extends StatelessWidget {
  final String label;
  final String primaryLabel;
  final double primaryValue;
  final String primaryText;
  final Color primaryColor;
  final String secondaryLabel;
  final double secondaryValue;
  final String secondaryText;
  final Color secondaryColor;

  const _ComparisonBarGroup({
    required this.label,
    required this.primaryLabel,
    required this.primaryValue,
    required this.primaryText,
    required this.primaryColor,
    required this.secondaryLabel,
    required this.secondaryValue,
    required this.secondaryText,
    required this.secondaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final maxVal = math.max(1.0, math.max(primaryValue, secondaryValue));
    final pFrac = (primaryValue / maxVal).clamp(0.0, 1.0);
    final sFrac = (secondaryValue / maxVal).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 10),
        _SingleComparisonBar(
          label: primaryLabel,
          valueText: primaryText,
          fraction: pFrac,
          color: primaryColor,
        ),
        const SizedBox(height: 8),
        _SingleComparisonBar(
          label: secondaryLabel,
          valueText: secondaryText,
          fraction: sFrac,
          color: secondaryColor,
        ),
      ],
    );
  }
}

class _SingleComparisonBar extends StatelessWidget {
  final String label;
  final String valueText;
  final double fraction;
  final Color color;

  const _SingleComparisonBar({
    required this.label,
    required this.valueText,
    required this.fraction,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    color: const Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            Text(
              valueText,
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0F172A),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: fraction),
            duration: const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            builder: (context, val, _) => LinearProgressIndicator(
              value: val,
              minHeight: 10,
              backgroundColor: const Color(0xFFF1F5F9),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
      ],
    );
  }
}

class _ChannelProgressRow extends StatelessWidget {
  final _ChannelStage stage;

  const _ChannelProgressRow({required this.stage});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: stage.color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(stage.icon, size: 18, color: stage.color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      stage.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  Text(
                    '${stage.count} (${stage.percentage.toStringAsFixed(0)}%)',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: stage.color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(
                    begin: 0.0,
                    end: (stage.percentage / 100).clamp(0.0, 1.0),
                  ),
                  duration: const Duration(milliseconds: 550),
                  curve: Curves.easeOutCubic,
                  builder: (context, val, _) => LinearProgressIndicator(
                    value: val,
                    minHeight: 7,
                    backgroundColor: const Color(0xFFF1F5F9),
                    valueColor: AlwaysStoppedAnimation<Color>(stage.color),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InlineMetricStat extends StatelessWidget {
  final String label;
  final String value;

  const _InlineMetricStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: GoogleFonts.outfit(
            fontSize: 11.5,
            color: const Color(0xFF64748B),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _MixSectionHeader extends StatelessWidget {
  final String title;
  final String trailing;

  const _MixSectionHeader({required this.title, required this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF334155),
          ),
        ),
        Text(
          trailing,
          style: GoogleFonts.outfit(
            fontSize: 11.5,
            color: const Color(0xFF64748B),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF475569),
          ),
        ),
      ],
    );
  }
}

class _RankBadge extends StatelessWidget {
  final int rank;

  const _RankBadge({required this.rank});

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    if (rank == 1) {
      bg = const Color(0xFFFEF3C7);
      fg = const Color(0xFFB45309);
    } else if (rank == 2) {
      bg = const Color(0xFFE2E8F0);
      fg = const Color(0xFF334155);
    } else if (rank == 3) {
      bg = const Color(0xFFFFEDD5);
      fg = const Color(0xFFC2410C);
    } else {
      bg = const Color(0xFFF8FAFC);
      fg = const Color(0xFF64748B);
    }

    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Text(
        '$rank',
        style: GoogleFonts.outfit(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

// ─── Data Models ──────────────────────────────────────────────────────────────

class _InsightBadge {
  final IconData icon;
  final Color color;
  final String title;
  final String detail;

  const _InsightBadge({
    required this.icon,
    required this.color,
    required this.title,
    required this.detail,
  });
}

class _KpiItem {
  final String title;
  final String value;
  final String badge;
  final Color? badgeColor;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _KpiItem({
    required this.title,
    required this.value,
    required this.badge,
    this.badgeColor,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}

class _CategoryMetric {
  final String label;
  final double value;
  final double volume;
  final int count;

  const _CategoryMetric({
    required this.label,
    required this.value,
    required this.volume,
    required this.count,
  });
}

class _ChannelStage {
  final String name;
  final String subtitle;
  final IconData icon;
  final int count;
  final double percentage;
  final Color color;

  const _ChannelStage({
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.count,
    required this.percentage,
    required this.color,
  });
}
