import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/utils/bangla_text_renderer.dart';
import '../../../account/presentation/state/app_state_provider.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../data/models/admin_dashboard_model.dart';
import '../../data/models/admin_wallet_model.dart';
import '../providers/admin_dashboard_provider.dart';
import '../providers/admin_wallet_provider.dart';
import 'admin_advertisements_screen.dart';
import 'admin_wallet_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  /// Optional callback used by [AdminShell] to switch tabs (e.g. Wallet, Users).
  final ValueChanged<int>? onNavigateToTab;

  const AdminDashboardScreen({super.key, this.onNavigateToTab});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  static const Color _brandGreen = Color(0xFF16A34A);
  static const Color _brandGreenDark = Color(0xFF15803D);
  static const Color _inkDark = Color(0xFF0F172A);
  static const Color _inkMuted = Color(0xFF64748B);
  static const Color _borderSubtle = Color(0xFFE2E8F0);
  static const Color _bgSurface = Color(0xFFF8FAFC);
  static const Color _innerSurface = Color(0xFFF1F5F9);

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDashboardData();
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboardData({bool isRefresh = false}) async {
    final token = context.read<AuthProvider>().token;
    final dashboardProvider = context.read<AdminDashboardProvider>();
    final walletProvider = context.read<AdminWalletProvider>();

    await Future.wait([
      dashboardProvider.fetchDashboardData(token: token, isRefresh: isRefresh),
      walletProvider.fetchWallets(token: token, isRefresh: isRefresh),
      walletProvider.fetchWalletRequests(token: token, isRefresh: isRefresh),
    ]);

    if (mounted) {
      _animationController.forward(from: 0.0);
    }
  }

  void _navigateToTab(int tabIndex, {Widget? fallbackScreen}) {
    if (widget.onNavigateToTab != null) {
      widget.onNavigateToTab!(tabIndex);
      return;
    }
    if (fallbackScreen != null) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => fallbackScreen),
      );
    }
  }

  String _formatAmount(double value, bool isBangla) {
    if (isBangla) {
      return BanglaTextRenderer.formatTaka(value);
    }
    return NumberFormat.currency(symbol: '৳', decimalDigits: 0).format(value);
  }

  String _formatCount(int value, bool isBangla) {
    if (isBangla) {
      return BanglaTextRenderer.toBanglaNumber(value);
    }
    return NumberFormat('#,##0').format(value);
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = context.watch<AppStateProvider>().appLocale == 'bn';
    final dashboardProvider = context.watch<AdminDashboardProvider>();
    final walletProvider = context.watch<AdminWalletProvider>();
    final authProvider = context.watch<AuthProvider>();

    final data = dashboardProvider.dashboardData;
    final isInitialLoading =
        dashboardProvider.isLoading && data == null && walletProvider.wallets.isEmpty;
    final isRefreshing =
        dashboardProvider.isLoading ||
        walletProvider.isLoadingWallets ||
        walletProvider.isLoadingRequests;
    final errorMessage = dashboardProvider.errorMessage;

    return Scaffold(
      backgroundColor: _bgSurface,
      body: RefreshIndicator(
        color: _brandGreen,
        backgroundColor: Colors.white,
        onRefresh: () => _loadDashboardData(isRefresh: true),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(
                    isBangla: isBangla,
                    lastUpdated:
                        dashboardProvider.lastUpdated ??
                        walletProvider.lastUpdated,
                    isRefreshing: isRefreshing,
                  ),
                  const SizedBox(height: 18),

                  if (errorMessage != null) ...[
                    _buildErrorBanner(errorMessage, isBangla),
                    const SizedBox(height: 18),
                  ],

                  if (isInitialLoading)
                    _buildLoadingSkeleton()
                  else
                    FadeTransition(
                      opacity: _fadeAnimation,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildActionRequiredBanner(
                            data: data,
                            walletProvider: walletProvider,
                            isBangla: isBangla,
                          ),

                          // Executive Financial & Platform Overview Hero
                          _buildExecutiveHero(
                            data: data,
                            walletProvider: walletProvider,
                            isBangla: isBangla,
                          ),
                          const SizedBox(height: 20),

                          // Quick Operations Bar
                          _buildQuickActionsStrip(isBangla: isBangla),
                          const SizedBox(height: 22),

                          // Core Operational Metrics Grid
                          _buildSectionTitle(
                            title: isBangla
                                ? 'মূল কার্যক্রম ও পরিসংখ্যান'
                                : 'Key Performance Indicators',
                            subtitle: isBangla
                                ? 'বিস্তারিত দেখতে যেকোনো কার্ডে ট্যাপ করুন'
                                : 'Tap any metric card to open its management view',
                          ),
                          const SizedBox(height: 12),
                          _buildMetricsGrid(data, isBangla),
                          const SizedBox(height: 22),

                          // Dedicated Treasury & Wallet Intelligence Section
                          _buildWalletIntelligenceSection(
                            data: data,
                            walletProvider: walletProvider,
                            adminWalletBalance: authProvider.walletBalance,
                            isBangla: isBangla,
                          ),
                          const SizedBox(height: 22),

                          // User Demographics & Operational Health
                          _buildDemographicsAndHealthSection(
                            data: data,
                            dashboardProvider: dashboardProvider,
                            walletProvider: walletProvider,
                            isBangla: isBangla,
                          ),
                          const SizedBox(height: 32),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── Header ─────────────────────────────────────────────────────────────────

  Widget _buildHeader({
    required bool isBangla,
    required DateTime? lastUpdated,
    required bool isRefreshing,
  }) {
    final timeStr = lastUpdated != null
        ? DateFormat('hh:mm a').format(lastUpdated)
        : null;
    final dateStr = DateFormat('EEE, dd MMM yyyy').format(DateTime.now());

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      runAlignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                Text(
                  isBangla ? 'প্রশাসনিক ড্যাশবোর্ড' : 'Executive Dashboard',
                  style: GoogleFonts.outfit(
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                    color: _inkDark,
                    letterSpacing: -0.5,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: _brandGreen,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isBangla ? 'লাইভ' : 'Live',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _brandGreenDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              isBangla
                  ? '$dateStr • প্ল্যাটফর্ম অপারেশন ও ট্রেজারি ওভারভিউ'
                  : '$dateStr • Real-time marketplace & treasury command center',
              style: GoogleFonts.outfit(
                fontSize: 13.5,
                color: _inkMuted,
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: () => _navigateToTab(
                5,
                fallbackScreen: const AdminWalletScreen(),
              ),
              icon: const Icon(Icons.account_balance_wallet_outlined, size: 17),
              label: Text(
                isBangla ? 'ওয়ালেট নিয়ন্ত্রণ' : 'Wallet Control',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _inkDark,
                side: const BorderSide(color: _borderSubtle),
                backgroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
            ),
            if (isRefreshing)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: _borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _brandGreen,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isBangla ? 'সিঙ্ক হচ্ছে...' : 'Syncing...',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _inkMuted,
                      ),
                    ),
                  ],
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: () => _loadDashboardData(isRefresh: true),
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: Text(
                  timeStr != null
                      ? (isBangla
                            ? 'আপডেট ${BanglaTextRenderer.toBanglaNumber(timeStr)}'
                            : 'Sync • $timeStr')
                      : (isBangla ? 'রিফ্রেশ' : 'Refresh'),
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _inkDark,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  // ─── Executive Hero Summary ─────────────────────────────────────────────────

  Widget _buildExecutiveHero({
    required AdminDashboardModel? data,
    required AdminWalletProvider walletProvider,
    required bool isBangla,
  }) {
    final totalRevenue = data?.totalRevenue ?? 0.0;
    final activeEscrow = (data?.activeEscrow ?? 0.0) > 0
        ? data!.activeEscrow
        : walletProvider.walletsSummary.totalLockedBalance;
    final combinedPool = walletProvider.walletsSummary.totalBalance > 0
        ? walletProvider.walletsSummary.totalBalance
        : (walletProvider.walletsSummary.totalAvailableBalance + activeEscrow);
    final pendingTotal =
        walletProvider.pendingRequestsCount + (data?.pendingKyc ?? 0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0F172A),
            Color(0xFF1E293B),
            Color(0xFF134E4A),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.14),
            blurRadius: 20,
            offset: const Offset(0, 8),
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
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.insights_rounded,
                      color: Color(0xFF4ADE80),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    isBangla
                        ? 'আর্থিক ও প্ল্যাটফর্ম সারসংক্ষেপ'
                        : 'Platform Financial Snapshot',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.92),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: pendingTotal > 0
                      ? const Color(0xFFF59E0B).withValues(alpha: 0.18)
                      : const Color(0xFF22C55E).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: pendingTotal > 0
                        ? const Color(0xFFFBBF24).withValues(alpha: 0.4)
                        : const Color(0xFF4ADE80).withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  pendingTotal > 0
                      ? (isBangla
                            ? '${_formatCount(pendingTotal, true)}টি অনুমোদন বাকি'
                            : '$pendingTotal Pending Reviews')
                      : (isBangla ? 'সব কার্যক্রম স্বাভাবিক' : 'All Queues Clear'),
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: pendingTotal > 0
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFF86EFAC),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 700;
              final items = [
                _buildHeroStat(
                  label: isBangla ? 'মোট প্ল্যাটফর্ম আয়' : 'Gross Platform Revenue',
                  value: _formatAmount(totalRevenue, isBangla),
                  sub: isBangla
                      ? 'কমিশন ও সার্ভিস চার্জ'
                      : 'Commissions & service fees',
                  accentColor: const Color(0xFF4ADE80),
                ),
                _buildHeroStat(
                  label: isBangla ? 'সক্রিয় এসক্রো তহবিল' : 'Active Escrow Pool',
                  value: _formatAmount(activeEscrow, isBangla),
                  sub: isBangla
                      ? 'চলমান অর্ডারে সুরক্ষিত'
                      : 'Protected in active orders',
                  accentColor: const Color(0xFF60A5FA),
                ),
                _buildHeroStat(
                  label: isBangla ? 'মোট ওয়ালেট পুল' : 'Total User Liquidity',
                  value: _formatAmount(combinedPool, isBangla),
                  sub: isBangla
                      ? '${_formatCount(walletProvider.walletsTotal, true)}টি ওয়ালেটে সংরক্ষিত'
                      : 'Across ${walletProvider.walletsTotal} user wallets',
                  accentColor: const Color(0xFF2DD4BF),
                ),
              ];

              if (isWide) {
                return Row(
                  children: [
                    Expanded(child: items[0]),
                    Container(
                      width: 1,
                      height: 54,
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                    Expanded(child: items[1]),
                    Container(
                      width: 1,
                      height: 54,
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                    Expanded(child: items[2]),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  items[0],
                  Divider(
                    height: 24,
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                  items[1],
                  Divider(
                    height: 24,
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                  items[2],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeroStat({
    required String label,
    required String value,
    required String sub,
    required Color accentColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: accentColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.72),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: -0.6,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          sub,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            fontSize: 11.5,
            color: Colors.white.withValues(alpha: 0.58),
          ),
        ),
      ],
    );
  }

  // ─── Quick Actions Strip ────────────────────────────────────────────────────

  Widget _buildQuickActionsStrip({required bool isBangla}) {
    final actions = [
      _QuickActionConfig(
        label: isBangla ? 'ব্যবহারকারী' : 'Users & KYC',
        icon: Icons.people_outline_rounded,
        color: const Color(0xFF4F46E5),
        onTap: () => _navigateToTab(1),
      ),
      _QuickActionConfig(
        label: isBangla ? 'অর্ডারসমূহ' : 'Orders',
        icon: Icons.local_shipping_outlined,
        color: const Color(0xFF0D9488),
        onTap: () => _navigateToTab(2),
      ),
      _QuickActionConfig(
        label: isBangla ? 'পণ্য তালিকা' : 'Products',
        icon: Icons.inventory_2_outlined,
        color: const Color(0xFFD97706),
        onTap: () => _navigateToTab(3),
      ),
      _QuickActionConfig(
        label: isBangla ? 'বিজ্ঞাপন' : 'Advertisements',
        icon: Icons.campaign_outlined,
        color: const Color(0xFFEA580C),
        onTap: () => _navigateToTab(
          10,
          fallbackScreen: const AdminAdvertisementsScreen(),
        ),
      ),
      _QuickActionConfig(
        label: isBangla ? 'এসক্রো' : 'Escrow',
        icon: Icons.shield_outlined,
        color: const Color(0xFF2563EB),
        onTap: () => _navigateToTab(6),
      ),
      _QuickActionConfig(
        label: isBangla ? 'অ্যানালিটিক্স' : 'Analytics',
        icon: Icons.analytics_outlined,
        color: const Color(0xFF9333EA),
        onTap: () => _navigateToTab(7),
      ),
      _QuickActionConfig(
        label: isBangla ? 'রিপোর্ট' : 'Reports',
        icon: Icons.summarize_outlined,
        color: const Color(0xFF059669),
        onTap: () => _navigateToTab(8),
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: actions
            .map(
              (a) => Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: a.onTap,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _borderSubtle),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(a.icon, size: 17, color: a.color),
                          const SizedBox(width: 8),
                          Text(
                            a.label,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _inkDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildSectionTitle({required String title, required String subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: _inkDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: GoogleFonts.outfit(
            fontSize: 12.5,
            color: _inkMuted,
          ),
        ),
      ],
    );
  }

  // ─── Action Required Strip ──────────────────────────────────────────────────

  Widget _buildActionRequiredBanner({
    required AdminDashboardModel? data,
    required AdminWalletProvider walletProvider,
    required bool isBangla,
  }) {
    final pendingRequests = walletProvider.pendingRequestsCount;
    final pendingKyc = data?.pendingKyc ?? 0;

    if (pendingRequests == 0 && pendingKyc == 0) {
      return const SizedBox.shrink();
    }

    final parts = <String>[];
    if (pendingRequests > 0) {
      parts.add(
        isBangla
            ? '${_formatCount(pendingRequests, true)}টি ওয়ালেট অনুরোধ'
            : '$pendingRequests wallet request${pendingRequests == 1 ? '' : 's'}',
      );
    }
    if (pendingKyc > 0) {
      parts.add(
        isBangla
            ? '${_formatCount(pendingKyc, true)}টি কেওয়াইসি যাচাই'
            : '$pendingKyc KYC review${pendingKyc == 1 ? '' : 's'}',
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFCD34D)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.notifications_active_outlined,
                  color: Color(0xFFB45309),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  isBangla
                      ? 'পর্যালোচনার জন্য অপেক্ষমাণ: ${parts.join(' এবং ')}'
                      : 'Action needed: ${parts.join(' and ')} awaiting review.',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (pendingRequests > 0)
                TextButton(
                  onPressed: () => _navigateToTab(
                    5,
                    fallbackScreen: const AdminWalletScreen(),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF92400E),
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(color: Color(0xFFFCD34D)),
                    ),
                  ),
                  child: Text(
                    isBangla ? 'ওয়ালেট দেখুন' : 'Review Requests',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (pendingKyc > 0)
                TextButton(
                  onPressed: () => _navigateToTab(1),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF92400E),
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(color: Color(0xFFFCD34D)),
                    ),
                  ),
                  child: Text(
                    isBangla ? 'কেওয়াইসি দেখুন' : 'Review KYC',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── Error Banner ───────────────────────────────────────────────────────────

  Widget _buildErrorBanner(String message, bool isBangla) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: Colors.amber.shade900,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.outfit(
                color: Colors.amber.shade900,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ),
          TextButton(
            onPressed: () => _loadDashboardData(isRefresh: true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.amber.shade900,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
            child: Text(
              isBangla ? 'পুনরায় চেষ্টা' : 'Retry',
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Core 8 Metrics Grid ────────────────────────────────────────────────────

  Widget _buildMetricsGrid(AdminDashboardModel? data, bool isBangla) {
    final totalUsers = data?.totalUsers ?? 0;
    final totalFarmers = data?.totalFarmers ?? 0;
    final totalBuyers = data?.totalBuyers ?? 0;
    final activeProducts = data?.activeProducts ?? 0;
    final activeOrders = data?.activeOrders ?? 0;
    final totalRevenue = data?.totalRevenue ?? 0.0;
    final pendingKyc = data?.pendingKyc ?? 0;
    final activeEscrow = data?.activeEscrow ?? 0.0;

    final cards = [
      _MetricConfig(
        title: isBangla ? 'মোট ব্যবহারকারী' : 'Total Users',
        value: _formatCount(totalUsers, isBangla),
        subtitle: isBangla ? 'নিবন্ধিত অ্যাকাউন্ট' : 'Registered accounts',
        badgeText: isBangla ? 'সক্রিয়' : 'Active Base',
        icon: Icons.people_alt_rounded,
        color: const Color(0xFF4F46E5),
        bgColor: const Color(0xFFEEF2FF),
        onTap: () => _navigateToTab(1),
      ),
      _MetricConfig(
        title: isBangla ? 'নিবন্ধিত কৃষক' : 'Total Farmers',
        value: _formatCount(totalFarmers, isBangla),
        subtitle: isBangla ? 'উৎপাদনকারী ও বিক্রেতা' : 'Producers & sellers',
        badgeText: totalUsers > 0
            ? '${((totalFarmers / totalUsers) * 100).toStringAsFixed(0)}%'
            : '0%',
        icon: Icons.agriculture_rounded,
        color: const Color(0xFF16A34A),
        bgColor: const Color(0xFFDCFCE7),
        onTap: () => _navigateToTab(1),
      ),
      _MetricConfig(
        title: isBangla ? 'নিবন্ধিত ক্রেতা' : 'Total Buyers',
        value: _formatCount(totalBuyers, isBangla),
        subtitle: isBangla ? 'পাইকারি ও খুচরা ক্রেতা' : 'Wholesale & retail buyers',
        badgeText: totalUsers > 0
            ? '${((totalBuyers / totalUsers) * 100).toStringAsFixed(0)}%'
            : '0%',
        icon: Icons.storefront_rounded,
        color: const Color(0xFF0284C7),
        bgColor: const Color(0xFFE0F2FE),
        onTap: () => _navigateToTab(1),
      ),
      _MetricConfig(
        title: isBangla ? 'সক্রিয় পণ্য' : 'Active Products',
        value: _formatCount(activeProducts, isBangla),
        subtitle: isBangla ? 'নিলাম ও সরাসরি ক্রয়' : 'Live marketplace listings',
        badgeText: isBangla ? 'লাইভ স্টক' : 'Tradable',
        icon: Icons.inventory_2_rounded,
        color: const Color(0xFFD97706),
        bgColor: const Color(0xFFFEF3C7),
        onTap: () => _navigateToTab(3),
      ),
      _MetricConfig(
        title: isBangla ? 'সক্রিয় অর্ডার' : 'Active Orders',
        value: _formatCount(activeOrders, isBangla),
        subtitle: isBangla ? 'ডেলিভারি চলমান' : 'In fulfillment & transit',
        badgeText: activeOrders > 0
            ? (isBangla ? 'চলমান' : 'In Transit')
            : (isBangla ? 'স্বাভাবিক' : 'Normal'),
        icon: Icons.local_shipping_rounded,
        color: const Color(0xFF0D9488),
        bgColor: const Color(0xFFCCFBF1),
        onTap: () => _navigateToTab(2),
      ),
      _MetricConfig(
        title: isBangla ? 'প্ল্যাটফর্ম আয়' : 'Total Revenue',
        value: _formatAmount(totalRevenue, isBangla),
        subtitle: isBangla ? 'কমিশন ও পরিষেবা ফি' : 'Commissions & fees',
        badgeText: isBangla ? 'আয়' : 'Earnings',
        icon: Icons.monetization_on_rounded,
        color: const Color(0xFF9333EA),
        bgColor: const Color(0xFFF3E8FF),
        onTap: () => _navigateToTab(
          5,
          fallbackScreen: const AdminWalletScreen(),
        ),
      ),
      _MetricConfig(
        title: isBangla ? 'অপেক্ষমাণ কেওয়াইসি' : 'Pending KYC',
        value: _formatCount(pendingKyc, isBangla),
        subtitle: isBangla ? 'নথি যাচাই বাকি' : 'Awaiting verification',
        badgeText: pendingKyc == 0
            ? (isBangla ? 'সম্পন্ন' : 'Clear')
            : (isBangla ? 'পর্যালোচনা' : 'Action'),
        icon: Icons.verified_user_rounded,
        color: pendingKyc > 0
            ? const Color(0xFFE11D48)
            : const Color(0xFF059669),
        bgColor: pendingKyc > 0
            ? const Color(0xFFFFE4E6)
            : const Color(0xFFD1FAE5),
        onTap: () => _navigateToTab(1),
      ),
      _MetricConfig(
        title: isBangla ? 'সক্রিয় এসক্রো তহবিল' : 'Active Escrow Pool',
        value: _formatAmount(activeEscrow, isBangla),
        subtitle: isBangla ? 'অর্ডারে সংরক্ষিত' : 'Locked in active escrow',
        badgeText: isBangla ? 'সুরক্ষিত' : 'Protected',
        icon: Icons.shield_rounded,
        color: const Color(0xFF2563EB),
        bgColor: const Color(0xFFDBEAFE),
        onTap: () => _navigateToTab(6),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final int columns = width >= 1040
            ? 4
            : width >= 560
                ? 2
                : 1;
        const double spacing = 14;
        final double itemWidth =
            (width - (columns - 1) * spacing) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards
              .map(
                (cfg) => SizedBox(
                  width: itemWidth,
                  child: _buildMetricCard(cfg),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildMetricCard(_MetricConfig config) {
    final card = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderSubtle),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.018),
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: config.bgColor,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(config.icon, color: config.color, size: 20),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: config.bgColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  config.badgeText,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: config.color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            config.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _inkMuted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            config.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 23,
              fontWeight: FontWeight.w700,
              color: _inkDark,
              letterSpacing: -0.5,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  config.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    color: Colors.grey.shade500,
                  ),
                ),
              ),
              if (config.onTap != null)
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 11,
                  color: Colors.grey.shade400,
                ),
            ],
          ),
        ],
      ),
    );

    if (config.onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: config.onTap,
        borderRadius: BorderRadius.circular(16),
        child: card,
      ),
    );
  }

  // ─── Treasury & Wallet Intelligence Section ─────────────────────────────────

  Widget _buildWalletIntelligenceSection({
    required AdminDashboardModel? data,
    required AdminWalletProvider walletProvider,
    required double adminWalletBalance,
    required bool isBangla,
  }) {
    final summary = walletProvider.walletsSummary;
    final availableFloat = summary.totalAvailableBalance;
    final lockedEscrow = (data?.activeEscrow ?? 0.0) > 0
        ? data!.activeEscrow
        : summary.totalLockedBalance;
    final totalRevenue = data?.totalRevenue ?? 0.0;
    final totalUserFloat = summary.totalBalance > 0
        ? summary.totalBalance
        : (availableFloat + lockedEscrow);
    final recentRequests = walletProvider.requests.take(4).toList();
    final pendingCount = walletProvider.pendingRequestsCount;

    final liquiditySum = availableFloat + lockedEscrow + totalRevenue;
    final double availablePct = liquiditySum > 0
        ? (availableFloat / liquiditySum)
        : 0.4;
    final double escrowPct = liquiditySum > 0
        ? (lockedEscrow / liquiditySum)
        : 0.35;
    final double revenuePct = liquiditySum > 0
        ? (totalRevenue / liquiditySum)
        : 0.25;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderSubtle),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.018),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 20,
                      color: Color(0xFF0D9488),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isBangla
                            ? 'ওয়ালেট ট্রেজারি ও লিকুইডিটি'
                            : 'Wallet Treasury & Liquidity',
                        style: GoogleFonts.outfit(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: _inkDark,
                        ),
                      ),
                      Text(
                        isBangla
                            ? '${_formatCount(walletProvider.walletsTotal, true)}টি ওয়ালেট • ${_formatCount(summary.activeCount, true)} সক্রিয় • ${_formatCount(summary.frozenCount, true)} ফ্রোজেন'
                            : '${walletProvider.walletsTotal} wallets • ${summary.activeCount} active • ${summary.frozenCount} frozen',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: _inkMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (pendingCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFFCD34D)),
                      ),
                      child: Text(
                        isBangla
                            ? '${_formatCount(pendingCount, true)}টি অপেক্ষমান অনুরোধ'
                            : '$pendingCount Pending Requests',
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFB45309),
                        ),
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () => _navigateToTab(
                      5,
                      fallbackScreen: const AdminWalletScreen(),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 15),
                    label: Text(
                      isBangla ? 'সব ওয়ালেট পরিচালনা' : 'Manage Wallets',
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: _brandGreenDark,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      backgroundColor: const Color(0xFFDCFCE7),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          if (walletProvider.walletsError != null) ...[
            const SizedBox(height: 14),
            _buildCompactNotice(
              walletProvider.walletsError!,
              isBangla: isBangla,
            ),
          ],

          const SizedBox(height: 18),

          // 4 Treasury Snapshot Boxes
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 880
                  ? 4
                  : w >= 480
                      ? 2
                      : 1;
              const gap = 12.0;
              final boxWidth = (w - (cols - 1) * gap) / cols;

              final walletBoxes = [
                _buildFinancialMetricBox(
                  title: isBangla ? 'অ্যাডমিন ওয়ালেট' : 'Admin Wallet',
                  amount: _formatAmount(adminWalletBalance, isBangla),
                  status: isBangla
                      ? 'নিজস্ব প্ল্যাটফর্ম ব্যালেন্স'
                      : 'Operator account balance',
                  icon: Icons.payments_rounded,
                  color: const Color(0xFFD97706),
                ),
                _buildFinancialMetricBox(
                  title: isBangla ? 'উপলব্ধ ইউজার ফ্লোট' : 'Available User Float',
                  amount: _formatAmount(availableFloat, isBangla),
                  status: isBangla
                      ? 'উত্তোলনযোগ্য ব্যালেন্স'
                      : 'Withdrawable user funds',
                  icon: Icons.account_balance_wallet_outlined,
                  color: const Color(0xFF16A34A),
                ),
                _buildFinancialMetricBox(
                  title: isBangla ? 'এসক্রো রিজার্ভ' : 'Escrow Reserve',
                  amount: _formatAmount(lockedEscrow, isBangla),
                  status: isBangla
                      ? 'সুরক্ষিত লক করা তহবিল'
                      : 'Locked in active trades',
                  icon: Icons.lock_rounded,
                  color: const Color(0xFF2563EB),
                ),
                _buildFinancialMetricBox(
                  title: isBangla
                      ? 'মোট ওয়ালেট লিকুইডিটি'
                      : 'Combined Wallet Pool',
                  amount: _formatAmount(totalUserFloat, isBangla),
                  status: isBangla
                      ? 'সকল ব্যবহারকারীর মোট তহবিল'
                      : 'Available + locked balances',
                  icon: Icons.savings_rounded,
                  color: const Color(0xFF0D9488),
                ),
              ];

              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: walletBoxes
                    .map((box) => SizedBox(width: boxWidth, child: box))
                    .toList(),
              );
            },
          ),

          const SizedBox(height: 18),

          // Liquidity Distribution Bar
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _innerSurface.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isBangla
                          ? 'প্ল্যাটফর্ম তহবিল বণ্টন'
                          : 'Platform Capital Allocation',
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _inkDark,
                      ),
                    ),
                    Text(
                      _formatAmount(liquiditySum, isBangla),
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _inkDark,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    height: 10,
                    child: Row(
                      children: [
                        if (availablePct > 0)
                          Expanded(
                            flex: (availablePct * 100).round().clamp(1, 100),
                            child: Container(color: const Color(0xFF16A34A)),
                          ),
                        if (escrowPct > 0)
                          Expanded(
                            flex: (escrowPct * 100).round().clamp(1, 100),
                            child: Container(color: const Color(0xFF2563EB)),
                          ),
                        if (revenuePct > 0)
                          Expanded(
                            flex: (revenuePct * 100).round().clamp(1, 100),
                            child: Container(color: const Color(0xFF9333EA)),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 18,
                  runSpacing: 8,
                  children: [
                    _buildLegendItem(
                      color: const Color(0xFF16A34A),
                      label: isBangla ? 'উপলব্ধ ফ্লোট' : 'Available Float',
                      count: _formatAmount(availableFloat, isBangla),
                      pct: '${(availablePct * 100).toStringAsFixed(0)}%',
                    ),
                    _buildLegendItem(
                      color: const Color(0xFF2563EB),
                      label: isBangla ? 'এসক্রো রিজার্ভ' : 'Escrow Reserve',
                      count: _formatAmount(lockedEscrow, isBangla),
                      pct: '${(escrowPct * 100).toStringAsFixed(0)}%',
                    ),
                    _buildLegendItem(
                      color: const Color(0xFF9333EA),
                      label: isBangla ? 'মোট রাজস্ব' : 'Gross Revenue',
                      count: _formatAmount(totalRevenue, isBangla),
                      pct: '${(revenuePct * 100).toStringAsFixed(0)}%',
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Recent Deposit & Withdrawal Requests Preview
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isBangla
                    ? 'সাম্প্রতিক জমা ও উত্তোলন অনুরোধ'
                    : 'Recent Wallet Requests',
                style: GoogleFonts.outfit(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: _inkDark,
                ),
              ),
              TextButton(
                onPressed: () => _navigateToTab(
                  5,
                  fallbackScreen: const AdminWalletScreen(),
                ),
                child: Text(
                  isBangla ? 'সব দেখুন →' : 'View all →',
                  style: GoogleFonts.outfit(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _brandGreenDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          if (walletProvider.isLoadingRequests && recentRequests.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: LinearProgressIndicator(
                minHeight: 2.5,
                color: _brandGreen,
              ),
            )
          else if (recentRequests.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _bgSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderSubtle),
              ),
              child: Text(
                walletProvider.requestsError != null
                    ? (isBangla
                          ? 'ওয়ালেট অনুরোধ লোড করা যায়নি।'
                          : 'Unable to load recent wallet requests right now.')
                    : (isBangla
                          ? 'সাম্প্রতিক কোনো জমা বা উত্তোলন অনুরোধ নেই।'
                          : 'No recent deposit or withdrawal requests found.'),
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: _inkMuted,
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recentRequests.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) => _buildRecentRequestRow(
                recentRequests[index],
                isBangla: isBangla,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRecentRequestRow(
    AdminWalletRequestModel req, {
    required bool isBangla,
  }) {
    final typeColor = req.isDeposit
        ? const Color(0xFF16A34A)
        : const Color(0xFFD97706);
    final statusColor = req.isApproved
        ? _brandGreen
        : req.isRejected
            ? Colors.red.shade700
            : const Color(0xFFD97706);
    final dateStr = req.createdAt != null
        ? DateFormat('dd MMM, hh:mm a').format(req.createdAt!)
        : '';

    return Material(
      color: _bgSurface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => _navigateToTab(
          5,
          fallbackScreen: const AdminWalletScreen(),
        ),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderSubtle),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: typeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  req.isDeposit
                      ? Icons.south_west_rounded
                      : Icons.north_east_rounded,
                  size: 18,
                  color: typeColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${req.userName} • ${req.type.toUpperCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                        color: _inkDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        req.paymentMethod,
                        if (req.accountNumber != null) req.accountNumber!,
                        if (dateStr.isNotEmpty) dateStr,
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        color: _inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatAmount(req.amount, isBangla),
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: _inkDark,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      req.status.toUpperCase(),
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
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

  // ─── Demographics & Operational Health Section ──────────────────────────────

  Widget _buildDemographicsAndHealthSection({
    required AdminDashboardModel? data,
    required AdminDashboardProvider dashboardProvider,
    required AdminWalletProvider walletProvider,
    required bool isBangla,
  }) {
    final totalUsers = data?.totalUsers ?? 0;
    final totalFarmers = data?.totalFarmers ?? 0;
    final totalBuyers = data?.totalBuyers ?? 0;
    final totalStaff = (totalUsers - (totalFarmers + totalBuyers)).clamp(
      0,
      999999,
    );

    final double farmerRatio = totalUsers > 0 ? (totalFarmers / totalUsers) : 0.5;
    final double buyerRatio = totalUsers > 0 ? (totalBuyers / totalUsers) : 0.4;
    final double staffRatio = totalUsers > 0 ? (totalStaff / totalUsers) : 0.1;

    final userDistributionCard = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderSubtle),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.018),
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
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _brandGreen.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.pie_chart_rounded,
                        size: 20,
                        color: _brandGreen,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isBangla
                            ? 'ব্যবহারকারী অনুপাত'
                            : 'User Base Demographics',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _inkDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => _navigateToTab(1),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  isBangla
                      ? 'মোট: ${_formatCount(totalUsers, true)} →'
                      : 'Total: ${_formatCount(totalUsers, false)} →',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: _brandGreenDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              height: 12,
              child: Row(
                children: [
                  if (farmerRatio > 0)
                    Expanded(
                      flex: (farmerRatio * 100).round().clamp(1, 100),
                      child: Container(color: const Color(0xFF16A34A)),
                    ),
                  if (buyerRatio > 0)
                    Expanded(
                      flex: (buyerRatio * 100).round().clamp(1, 100),
                      child: Container(color: const Color(0xFF0284C7)),
                    ),
                  if (staffRatio > 0)
                    Expanded(
                      flex: (staffRatio * 100).round().clamp(1, 100),
                      child: Container(color: const Color(0xFF4F46E5)),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 16,
            runSpacing: 10,
            children: [
              _buildLegendItem(
                color: const Color(0xFF16A34A),
                label: isBangla ? 'কৃষক' : 'Farmers',
                count: _formatCount(totalFarmers, isBangla),
                pct: '${(farmerRatio * 100).toStringAsFixed(0)}%',
              ),
              _buildLegendItem(
                color: const Color(0xFF0284C7),
                label: isBangla ? 'ক্রেতা' : 'Buyers',
                count: _formatCount(totalBuyers, isBangla),
                pct: '${(buyerRatio * 100).toStringAsFixed(0)}%',
              ),
              _buildLegendItem(
                color: const Color(0xFF4F46E5),
                label: isBangla ? 'স্টাফ / অ্যাডমিন' : 'Staff / Admin',
                count: _formatCount(totalStaff, isBangla),
                pct: '${(staffRatio * 100).toStringAsFixed(0)}%',
              ),
            ],
          ),
        ],
      ),
    );

    final isApiHealthy =
        dashboardProvider.hasData && dashboardProvider.errorMessage == null;
    final isWalletHealthy = walletProvider.walletsError == null;
    final lastSyncText = dashboardProvider.lastUpdated != null
        ? DateFormat('hh:mm:ss a').format(dashboardProvider.lastUpdated!)
        : (isBangla ? 'সিঙ্ক হয়নি' : 'Not synced yet');

    final operationalHealthCard = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderSubtle),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.018),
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
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF16A34A).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.health_and_safety_rounded,
                        size: 20,
                        color: Color(0xFF16A34A),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isBangla ? 'সিস্টেম স্বাস্থ্য' : 'System & Service Health',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _inkDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isApiHealthy
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isApiHealthy
                      ? (isBangla ? 'সচল' : 'Operational')
                      : (isBangla ? 'সতর্কতা' : 'Degraded'),
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isApiHealthy
                        ? const Color(0xFF15803D)
                        : const Color(0xFFB45309),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildHealthTile(
            icon: Icons.dns_rounded,
            title: isBangla ? 'ব্যাকএন্ড এপিআই' : 'Backend REST Gateway',
            subtitle: isApiHealthy
                ? (isBangla ? 'সংযুক্ত ও সচল' : 'Connected & responding')
                : (isBangla ? 'পুনঃসংযোগ প্রয়োজন' : 'Attention needed'),
            color: isApiHealthy
                ? const Color(0xFF16A34A)
                : const Color(0xFFD97706),
          ),
          const SizedBox(height: 10),
          _buildHealthTile(
            icon: Icons.account_balance_wallet_outlined,
            title: isBangla ? 'ওয়ালেট ট্রেজারি সিঙ্ক' : 'Wallet Treasury Feed',
            subtitle: isWalletHealthy
                ? (isBangla
                      ? 'সিঙ্ক সম্পন্ন • $lastSyncText'
                      : 'Synced • $lastSyncText')
                : (isBangla ? 'ওয়ালেট ডেটা ত্রুটি' : 'Feed warning'),
            color: isWalletHealthy
                ? const Color(0xFF2563EB)
                : const Color(0xFFD97706),
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 820) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: userDistributionCard),
              const SizedBox(width: 16),
              Expanded(child: operationalHealthCard),
            ],
          );
        }
        return Column(
          children: [
            userDistributionCard,
            const SizedBox(height: 16),
            operationalHealthCard,
          ],
        );
      },
    );
  }

  Widget _buildHealthTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: _inkDark,
                  ),
                ),
                Text(
                  subtitle,
                  style: GoogleFonts.outfit(
                    color: _inkMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem({
    required Color color,
    required String label,
    required String count,
    required String pct,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: GoogleFonts.outfit(fontSize: 12, color: _inkMuted),
        ),
        Text(
          '$count ($pct)',
          style: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: _inkDark,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildFinancialMetricBox({
    required String title,
    required String amount,
    required String status,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _inkMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            amount,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: _inkDark,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 11,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactNotice(String message, {required bool isBangla}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.amber.shade200),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: Colors.amber.shade900,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: Colors.amber.shade900,
              ),
            ),
          ),
          TextButton(
            onPressed: () => _loadDashboardData(isRefresh: true),
            child: Text(
              isBangla ? 'রিট্রাই' : 'Retry',
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.amber.shade900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Responsive Loading Skeleton ────────────────────────────────────────────

  Widget _buildLoadingSkeleton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          height: 150,
          decoration: BoxDecoration(
            color: const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width >= 1040
                ? 4
                : width >= 560
                    ? 2
                    : 1;
            const spacing = 14.0;
            final itemWidth = (width - (columns - 1) * spacing) / columns;

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: List.generate(
                8,
                (_) => Container(
                  width: itemWidth,
                  height: 132,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 90,
                            height: 12,
                            color: Colors.grey.shade100,
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: 60,
                            height: 22,
                            color: Colors.grey.shade200,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _MetricConfig {
  final String title;
  final String value;
  final String subtitle;
  final String badgeText;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final VoidCallback? onTap;

  const _MetricConfig({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.badgeText,
    required this.icon,
    required this.color,
    required this.bgColor,
    this.onTap,
  });
}

class _QuickActionConfig {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionConfig({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}
