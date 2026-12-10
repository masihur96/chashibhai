import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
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

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  int _selectedBarIndex = 0;
  bool _showValueMode = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAnalyticsData();
    });
  }

  Future<void> _refreshAnalyticsData() async {
    if (!mounted) return;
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
      groupProvider.fetchGroups(token: token).catchError((_) => <BuyingGroup>[]),
      dashboardProvider
          .fetchDashboardData(token: token, isRefresh: true)
          .catchError((_) {}),
    ]);
  }

  void _openDrawer() {
    ScaffoldState? scaffold = Scaffold.maybeOf(context);
    if (scaffold == null || !scaffold.hasDrawer) {
      scaffold = context.findRootAncestorStateOfType<ScaffoldState>();
    }
    scaffold?.openDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 900;
    final currencyFmt = NumberFormat.currency(symbol: '৳', decimalDigits: 0);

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
    final totalDemandVolume = demands.fold<double>(
      0.0,
      (sum, d) => sum + d.quantity,
    );
    final totalVolume = totalProductVolume + totalDemandVolume;
    final avgPrice = totalProductVolume > 0
        ? totalProductValue / totalProductVolume
        : 0.0;

    final categoryBars = _buildCategoryBars(products);
    if (_selectedBarIndex >= categoryBars.length) {
      _selectedBarIndex = 0;
    }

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
              totalListings: products.length + demands.length + groups.length,
            ),
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 32 : 16,
                vertical: 20,
              ),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildKpiMetricsGrid(
                          currencyFmt: currencyFmt,
                          totalInventoryValue: totalProductValue,
                          totalRevenue: dashboardData?.totalRevenue ?? 0,
                          totalVolume: totalVolume,
                          activeProductsCount:
                              dashboardData?.activeProducts ?? products.length,
                          demandsCount: demands.length,
                          groupsCount: groups.length,
                          avgPrice: avgPrice,
                        ),
                        const SizedBox(height: 24),
                        _buildInteractiveCategoryChartCard(
                          currencyFmt: currencyFmt,
                          bars: categoryBars,
                        ),
                        const SizedBox(height: 24),
                        if (isDesktop)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 6,
                                child: _buildCategoryBreakdownCard(
                                  currencyFmt,
                                  categoryBars,
                                  totalProductValue,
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
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _buildCategoryBreakdownCard(
                            currencyFmt,
                            categoryBars,
                            totalProductValue,
                          ),
                          const SizedBox(height: 20),
                          _buildChannelBreakdownCard(
                            products: products,
                            demands: demands,
                            groups: groups,
                            orders: orders,
                          ),
                        ],
                        const SizedBox(height: 24),
                        _buildTopCommoditiesCard(currencyFmt, products),
                        const SizedBox(height: 32),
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

  Widget _buildHeroAppBar(BuildContext context, {required int totalListings}) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;

    return SliverAppBar(
      key: const ValueKey('analytics-hero-appbar'),
      pinned: true,
      snap: false,
      floating: false,
      expandedHeight: 180,
      collapsedHeight: kToolbarHeight,
      backgroundColor: const Color(0xFF1B5E20),
      surfaceTintColor: Colors.transparent,
      forceElevated: false,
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
        'ChaShiBhai Analytics',
        style: GoogleFonts.outfit(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 18,
          letterSpacing: 0.4,
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 22),
          tooltip: 'Refresh Analytics',
          onPressed: _refreshAnalyticsData,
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
              colors: [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF43A047)],
            ),
          ),
          alignment: Alignment.bottomLeft,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: SafeArea(
            top: false,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.4),
                      width: 2,
                    ),
                    color: Colors.white.withValues(alpha: 0.15),
                  ),
                  child: const Icon(
                    Icons.analytics_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Server Metrics',
                        style: GoogleFonts.outfit(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Business Analytics',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Computed from live server records',
                        style: GoogleFonts.outfit(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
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
                        'Server Records',
                        style: GoogleFonts.outfit(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$totalListings',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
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

  Widget _buildKpiMetricsGrid({
    required NumberFormat currencyFmt,
    required double totalInventoryValue,
    required double totalRevenue,
    required double totalVolume,
    required int activeProductsCount,
    required int demandsCount,
    required int groupsCount,
    required double avgPrice,
  }) {
    final kpis = [
      _KpiItem(
        title: 'Listed Supply Value',
        value: currencyFmt.format(totalInventoryValue),
        badge: '$activeProductsCount products',
        subtitle: 'Revenue: ${currencyFmt.format(totalRevenue)}',
        icon: Icons.monetization_on_rounded,
        color: AppColors.primary,
      ),
      _KpiItem(
        title: 'Total Market Volume',
        value: '${totalVolume.toStringAsFixed(0)} KG',
        badge: 'Supply + Demand',
        subtitle: 'Active server listings',
        icon: Icons.scale_rounded,
        color: const Color(0xFFF57C00),
      ),
      _KpiItem(
        title: 'Active Demands & Groups',
        value: '${demandsCount + groupsCount}',
        badge: '$demandsCount demands',
        subtitle: '$groupsCount buying groups',
        icon: Icons.handshake_rounded,
        color: const Color(0xFF1565C0),
      ),
      _KpiItem(
        title: 'Avg. Supply Price',
        value: '৳ ${avgPrice.toStringAsFixed(2)} / KG',
        badge: 'Weighted avg',
        subtitle: 'Across active products',
        icon: Icons.trending_up_rounded,
        color: const Color(0xFF6A1B9A),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth >= 750
            ? 4
            : (constraints.maxWidth >= 450 ? 2 : 1);
        final cardAspectRatio = crossAxisCount == 4
            ? 1.45
            : (crossAxisCount == 2 ? 1.6 : 2.5);

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: cardAspectRatio,
          ),
          itemCount: kpis.length,
          itemBuilder: (context, index) => _buildKpiCard(kpis[index]),
        );
      },
    );
  }

  Widget _buildKpiCard(_KpiItem item) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: item.color.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(item.icon, color: item.color, size: 18),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  item.badge,
                  style: GoogleFonts.outfit(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: item.color,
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
                style: GoogleFonts.outfit(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.title,
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                item.subtitle,
                style: GoogleFonts.outfit(
                  fontSize: 10,
                  color: Colors.grey.shade500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveCategoryChartCard({
    required NumberFormat currencyFmt,
    required List<_CategoryMetric> bars,
  }) {
    if (bars.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const EmptyStateWidget(
          icon: Icons.bar_chart_rounded,
          title: 'No Category Data Yet',
          subtitle:
              'Category performance bars will appear once products are loaded from the server.',
        ),
      );
    }

    final maxMetric = _showValueMode
        ? bars
              .map((e) => e.value)
              .reduce((a, b) => a > b ? a : b)
              .clamp(1.0, double.infinity)
        : bars
              .map((e) => e.volume)
              .reduce((a, b) => a > b ? a : b)
              .clamp(1.0, double.infinity);

    final selectedMetric = bars[_selectedBarIndex];

    return Container(
      padding: const EdgeInsets.all(20),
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Supply Value & Volume by Category',
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tap any category column to inspect server totals',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.all(2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildToggleBtn('Value', _showValueMode, () {
                      setState(() => _showValueMode = true);
                    }),
                    _buildToggleBtn('Volume', !_showValueMode, () {
                      setState(() => _showValueMode = false);
                    }),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.15),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.insights_rounded, color: AppColors.primary, size: 18),
                const SizedBox(width: 10),
                Text(
                  '${selectedMetric.label}:',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _showValueMode
                      ? currencyFmt.format(selectedMetric.value)
                      : '${selectedMetric.volume.toStringAsFixed(0)} KG',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
                const Spacer(),
                Text(
                  '${selectedMetric.count} listings',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: AppColors.success,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 200,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(bars.length, (index) {
                final item = bars[index];
                final value = _showValueMode ? item.value : item.volume;
                final heightFactor = (value / maxMetric).clamp(0.08, 1.0);
                final isSelected = index == _selectedBarIndex;

                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedBarIndex = index),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        AnimatedOpacity(
                          duration: const Duration(milliseconds: 200),
                          opacity: isSelected ? 1.0 : 0.6,
                          child: Text(
                            _showValueMode
                                ? '${(item.value / 1000).toStringAsFixed(1)}k'
                                : item.volume.toStringAsFixed(0),
                            style: GoogleFonts.outfit(
                              fontSize: 10,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                          height: 140 * heightFactor,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: isSelected
                                  ? [const Color(0xFF1B5E20), AppColors.primary]
                                  : [
                                      const Color(0xFFC8E6C9),
                                      const Color(0xFFA5D6A7),
                                    ],
                            ),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: isSelected
                                ? AppColors.textPrimary
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleBtn(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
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
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryBreakdownCard(
    NumberFormat currencyFmt,
    List<_CategoryMetric> bars,
    double totalValue,
  ) {
    const palette = [
      Color(0xFF2E7D32),
      Color(0xFFF57C00),
      Color(0xFFD81B60),
      Color(0xFF1565C0),
      Color(0xFF6A1B9A),
    ];

    return Container(
      padding: const EdgeInsets.all(20),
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Supply Value by Category',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              Icon(
                Icons.pie_chart_outline_rounded,
                color: AppColors.primary,
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (bars.isEmpty)
            Text(
              'No product categories returned by server.',
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            )
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 12,
                child: Row(
                  children: List.generate(bars.length, (i) {
                    final share = totalValue > 0
                        ? ((bars[i].value / totalValue) * 100).round().clamp(
                            1,
                            100,
                          )
                        : 1;
                    return Expanded(
                      flex: share,
                      child: Container(color: palette[i % palette.length]),
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Column(
              children: List.generate(bars.length, (i) {
                final c = bars[i];
                final color = palette[i % palette.length];
                final sharePct = totalValue > 0
                    ? ((c.value / totalValue) * 100).round()
                    : 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.eco_outlined, color: color, size: 16),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.label,
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '$sharePct% of listed value • ${c.volume.toStringAsFixed(0)} KG',
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        currencyFmt.format(c.value),
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChannelBreakdownCard({
    required List<Product> products,
    required List<DemandPost> demands,
    required List<BuyingGroup> groups,
    required List<Order> orders,
  }) {
    final total =
        products.length + demands.length + groups.length + orders.length;
    final stages = [
      _ChannelStage(
        name: 'Product Listings',
        count: products.length,
        percentage: total > 0 ? ((products.length / total) * 100).round() : 0,
        color: AppColors.success,
      ),
      _ChannelStage(
        name: 'Active Demands',
        count: demands.length,
        percentage: total > 0 ? ((demands.length / total) * 100).round() : 0,
        color: const Color(0xFF1565C0),
      ),
      _ChannelStage(
        name: 'Buying Groups',
        count: groups.length,
        percentage: total > 0 ? ((groups.length / total) * 100).round() : 0,
        color: const Color(0xFFF57C00),
      ),
      _ChannelStage(
        name: 'Tracked Orders',
        count: orders.length,
        percentage: total > 0 ? ((orders.length / total) * 100).round() : 0,
        color: const Color(0xFF6A1B9A),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(20),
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Marketplace Channels',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              Icon(
                Icons.inventory_rounded,
                color: AppColors.primary,
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$total live records across server channels',
            style: GoogleFonts.outfit(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          Column(
            children: stages.map((s) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s.name,
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${s.count} (${s.percentage}%)',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: s.color,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: s.percentage / 100,
                        minHeight: 8,
                        backgroundColor: Colors.grey.shade100,
                        valueColor: AlwaysStoppedAnimation<Color>(s.color),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTopCommoditiesCard(
    NumberFormat currencyFmt,
    List<Product> products,
  ) {
    final sorted = List<Product>.from(products)
      ..sort(
        (a, b) =>
            (b.minimumPrice * b.quantity).compareTo(a.minimumPrice * a.quantity),
      );
    final top = sorted.take(10).toList();

    return Container(
      padding: const EdgeInsets.all(20),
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Top Server Commodities',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Ranked by Listed Value',
                  style: GoogleFonts.outfit(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (top.isEmpty)
            const EmptyStateWidget(
              icon: Icons.eco_outlined,
              title: 'No Commodities Listed',
              subtitle: 'Server products will populate this table automatically.',
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 24,
                horizontalMargin: 8,
                headingTextStyle: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
                dataTextStyle: GoogleFonts.outfit(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
                columns: const [
                  DataColumn(label: Text('Product')),
                  DataColumn(label: Text('Category')),
                  DataColumn(label: Text('Quantity')),
                  DataColumn(label: Text('Min Price')),
                  DataColumn(label: Text('Total Value')),
                ],
                rows: top.map((p) {
                  final total = p.minimumPrice * p.quantity;
                  return DataRow(
                    cells: [
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              p.productName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      DataCell(Text(p.category)),
                      DataCell(Text('${p.quantity.toStringAsFixed(0)} KG')),
                      DataCell(Text(currencyFmt.format(p.minimumPrice))),
                      DataCell(
                        Text(
                          currencyFmt.format(total),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class _KpiItem {
  final String title;
  final String value;
  final String badge;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _KpiItem({
    required this.title,
    required this.value,
    required this.badge,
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
  final int count;
  final int percentage;
  final Color color;

  const _ChannelStage({
    required this.name,
    required this.count,
    required this.percentage,
    required this.color,
  });
}
