import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/presentation/widgets/transaction_card.dart';
import '../../../../core/utils/bangla_text_renderer.dart';
import '../../../account/presentation/state/app_state_provider.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../wallet/presentation/state/order_provider.dart';
import '../../data/models/admin_wallet_model.dart';
import '../providers/admin_dashboard_provider.dart';
import '../providers/admin_wallet_provider.dart';

class AdminWalletScreen extends StatefulWidget {
  const AdminWalletScreen({super.key});

  @override
  State<AdminWalletScreen> createState() => _AdminWalletScreenState();
}

class _AdminWalletScreenState extends State<AdminWalletScreen> {
  int _activeTabIndex = 0; // 0: Wallets, 1: Requests, 2: Platform Ledger
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  static const Color _brandGreen = Color(0xFF2E7D32);
  static const Color _inkDark = Color(0xFF0F172A);
  static const Color _bgSurface = Color(0xFFF8F9FA);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialData();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    final token = context.read<AuthProvider>().token;
    final dashboardProvider = context.read<AdminDashboardProvider>();
    final walletProvider = context.read<AdminWalletProvider>();

    await Future.wait([
      dashboardProvider.fetchDashboardData(token: token),
      walletProvider.fetchWallets(token: token),
      walletProvider.fetchWalletRequests(token: token),
    ]);
  }

  Future<void> _refreshAll() async {
    final token = context.read<AuthProvider>().token;
    final dashboardProvider = context.read<AdminDashboardProvider>();
    final walletProvider = context.read<AdminWalletProvider>();

    await Future.wait([
      dashboardProvider.fetchDashboardData(token: token, isRefresh: true),
      walletProvider.refreshAll(token: token),
    ]);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 420), () {
      if (!mounted) return;
      final token = context.read<AuthProvider>().token;
      context.read<AdminWalletProvider>().setRequestSearch(value, token: token);
    });
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$label copied to clipboard',
                style: GoogleFonts.outfit(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: _brandGreen,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _openUserRequests(AdminUserWalletModel wallet) {
    final token = context.read<AuthProvider>().token;
    final walletProvider = context.read<AdminWalletProvider>();
    setState(() {
      _activeTabIndex = 1;
    });
    walletProvider.setRequestUserId(wallet.userId, token: token);
  }

  Future<void> _openRequestDetails(AdminWalletRequestModel request) async {
    final token = context.read<AuthProvider>().token;
    final walletProvider = context.read<AdminWalletProvider>();
    walletProvider.fetchRequestDetails(
      request.id,
      initialRequest: request,
      token: token,
    );

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => _RequestDetailsDialog(
        onCopy: _copyToClipboard,
        onVerifyTap: (detailedRequest, initialDecision) {
          Navigator.of(dialogCtx).pop();
          _openVerifyDialog(detailedRequest, initialDecision: initialDecision);
        },
      ),
    );
  }

  Future<void> _openVerifyDialog(
    AdminWalletRequestModel request, {
    String initialDecision = 'approved',
  }) async {
    final bool? verified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _VerifyWalletRequestDialog(
        request: request,
        initialDecision: initialDecision,
      ),
    );

    if (verified == true && mounted) {
      final token = context.read<AuthProvider>().token;
      context.read<AdminDashboardProvider>().fetchDashboardData(
        token: token,
        isRefresh: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = context.watch<AppStateProvider>().appLocale == 'bn';
    final dashboardProvider = context.watch<AdminDashboardProvider>();
    final walletProvider = context.watch<AdminWalletProvider>();
    final orderTransactions = context.watch<OrderProvider>().transactions;
    final adminBalance = context.watch<AuthProvider>().walletBalance;
    final currencyFmt = NumberFormat.currency(symbol: '৳', decimalDigits: 0);

    final isRefreshing =
        dashboardProvider.isLoading ||
        walletProvider.isLoadingWallets ||
        walletProvider.isLoadingRequests;

    return Scaffold(
      backgroundColor: _bgSurface,
      body: RefreshIndicator(
        color: _brandGreen,
        backgroundColor: Colors.white,
        onRefresh: _refreshAll,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(
                    isBangla: isBangla,
                    lastUpdated: walletProvider.lastUpdated,
                    isRefreshing: isRefreshing,
                  ),
                  const SizedBox(height: 24),
                  _buildKpiStrip(
                    isBangla: isBangla,
                    currencyFmt: currencyFmt,
                    dashboardData: dashboardProvider.dashboardData,
                    walletProvider: walletProvider,
                    adminBalance: adminBalance,
                  ),
                  const SizedBox(height: 28),
                  _buildTabSwitcher(
                    isBangla: isBangla,
                    walletsCount: walletProvider.walletsTotal,
                    pendingCount: walletProvider.pendingRequestsCount,
                    ledgerCount: orderTransactions.length,
                  ),
                  const SizedBox(height: 20),
                  if (_activeTabIndex == 0)
                    _buildWalletsTab(
                      isBangla: isBangla,
                      currencyFmt: currencyFmt,
                      provider: walletProvider,
                    )
                  else if (_activeTabIndex == 1)
                    _buildRequestsTab(
                      isBangla: isBangla,
                      currencyFmt: currencyFmt,
                      provider: walletProvider,
                    )
                  else
                    _buildPlatformLedgerTab(
                      isBangla: isBangla,
                      currencyFmt: currencyFmt,
                      transactions: orderTransactions,
                    ),
                  const SizedBox(height: 40),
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
                  isBangla ? 'ট্রেজারি ও ওয়ালেট নিয়ন্ত্রণ' : 'Treasury & Wallet Control',
                  style: GoogleFonts.outfit(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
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
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF81C784)),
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
                        isBangla ? 'লাইভ ট্রেজারি' : 'Live Treasury',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: _brandGreen,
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
                  ? 'সকল ব্যবহারকারীর ওয়ালেট ব্যালেন্স, জমা ও উত্তোলনের অনুরোধ যাচাই এবং এস্ক্রো ফ্লোট পর্যবেক্ষণ করুন'
                  : 'Monitor user wallet balances, escrow locks, and verify deposit or withdrawal requests',
              style: GoogleFonts.outfit(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isRefreshing)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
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
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              )
            else
              OutlinedButton.icon(
                onPressed: _refreshAll,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  timeStr != null
                      ? (isBangla
                            ? 'আপডেট: ${BanglaTextRenderer.toBanglaNumber(timeStr)}'
                            : 'Updated $timeStr')
                      : (isBangla ? 'রিফ্রেশ' : 'Refresh'),
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _brandGreen,
                  side: BorderSide(color: Colors.grey.shade300),
                  backgroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  // ─── Top KPI Cards ──────────────────────────────────────────────────────────

  Widget _buildKpiStrip({
    required bool isBangla,
    required NumberFormat currencyFmt,
    required dynamic dashboardData,
    required AdminWalletProvider walletProvider,
    required double adminBalance,
  }) {
    final activeEscrow =
        (dashboardData?.activeEscrow as double?) ??
        walletProvider.walletsSummary.totalLockedBalance;
    final totalRevenue = (dashboardData?.totalRevenue as double?) ?? 0.0;
    final userFloat = walletProvider.walletsSummary.totalBalance > 0
        ? walletProvider.walletsSummary.totalBalance
        : adminBalance;
    final pendingCount = walletProvider.pendingRequestsCount;

    final cards = [
      _KpiCardData(
        title: isBangla ? 'সক্রিয় এস্ক্রো ফ্লোট' : 'Active Escrow Float',
        value: currencyFmt.format(activeEscrow),
        subtitle: isBangla
            ? 'অর্ডারে সংরক্ষিত তহবিল'
            : 'Locked in active orders',
        badge: isBangla ? 'সুরক্ষিত' : 'Protected',
        icon: Icons.lock_clock_rounded,
        accent: const Color(0xFF2563EB),
        softBg: const Color(0xFFEFF6FF),
      ),
      _KpiCardData(
        title: isBangla ? 'মোট প্ল্যাটফর্ম আয়' : 'Total Revenue',
        value: currencyFmt.format(totalRevenue),
        subtitle: isBangla
            ? 'কমিশন ও পরিষেবা ফি'
            : 'Commissions & platform fees',
        badge: isBangla ? 'আয়' : 'Revenue',
        icon: Icons.trending_up_rounded,
        accent: const Color(0xFF16A34A),
        softBg: const Color(0xFFECFDF5),
      ),
      _KpiCardData(
        title: isBangla ? 'ব্যবহারকারী ওয়ালেট ফ্লোট' : 'User Wallets Float',
        value: currencyFmt.format(userFloat),
        subtitle: isBangla
            ? '${walletProvider.walletsSummary.activeCount} সক্রিয় • ${walletProvider.walletsSummary.frozenCount} ফ্রোজেন'
            : '${walletProvider.walletsSummary.activeCount} active • ${walletProvider.walletsSummary.frozenCount} frozen',
        badge: '${walletProvider.walletsTotal} wallets',
        icon: Icons.account_balance_wallet_rounded,
        accent: const Color(0xFF0D9488),
        softBg: const Color(0xFFF0FDFA),
      ),
      _KpiCardData(
        title: isBangla ? 'অপেক্ষমান অনুরোধ' : 'Pending Requests',
        value: pendingCount.toString(),
        subtitle: isBangla
            ? 'যাচাইয়ের জন্য অপেক্ষমান'
            : 'Deposit & withdrawal review',
        badge: pendingCount > 0
            ? (isBangla ? 'মনোযোগ প্রয়োজন' : 'Action Needed')
            : (isBangla ? 'সব নিষ্পন্ন' : 'All Clear'),
        icon: Icons.pending_actions_rounded,
        accent: pendingCount > 0
            ? const Color(0xFFD97706)
            : const Color(0xFF64748B),
        softBg: pendingCount > 0
            ? const Color(0xFFFFFBEB)
            : const Color(0xFFF1F5F9),
        onTap: () {
          final token = context.read<AuthProvider>().token;
          setState(() => _activeTabIndex = 1);
          walletProvider.setRequestStatus('pending', token: token);
        },
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1020) {
          return Row(
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                Expanded(child: _buildKpiCard(cards[i])),
                if (i < cards.length - 1) const SizedBox(width: 16),
              ],
            ],
          );
        }
        if (constraints.maxWidth >= 600) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: _buildKpiCard(cards[0])),
                  const SizedBox(width: 16),
                  Expanded(child: _buildKpiCard(cards[1])),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _buildKpiCard(cards[2])),
                  const SizedBox(width: 16),
                  Expanded(child: _buildKpiCard(cards[3])),
                ],
              ),
            ],
          );
        }
        return Column(
          children: [
            for (int i = 0; i < cards.length; i++) ...[
              _buildKpiCard(cards[i]),
              if (i < cards.length - 1) const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }

  Widget _buildKpiCard(_KpiCardData data) {
    final card = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: data.accent.withValues(alpha: 0.05),
            blurRadius: 12,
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
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: data.softBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(data.icon, color: data.accent, size: 22),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: data.softBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  data.badge,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: data.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            data.title,
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            data.value,
            style: GoogleFonts.outfit(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: _inkDark,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            data.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 12,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );

    if (data.onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: data.onTap,
        borderRadius: BorderRadius.circular(18),
        child: card,
      ),
    );
  }

  // ─── Segmented Tab Switcher ─────────────────────────────────────────────────

  Widget _buildTabSwitcher({
    required bool isBangla,
    required int walletsCount,
    required int pendingCount,
    required int ledgerCount,
  }) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildTabPill(
              index: 0,
              icon: Icons.account_balance_wallet_outlined,
              label: isBangla ? 'ব্যবহারকারী ওয়ালেট' : 'User Wallets',
              badgeCount: walletsCount,
              badgeColor: const Color(0xFF0D9488),
            ),
            const SizedBox(width: 6),
            _buildTabPill(
              index: 1,
              icon: Icons.swap_horiz_rounded,
              label: isBangla ? 'জমা ও উত্তোলন অনুরোধ' : 'Wallet Requests',
              badgeCount: pendingCount,
              badgeColor: pendingCount > 0
                  ? const Color(0xFFD97706)
                  : Colors.grey.shade500,
            ),
            const SizedBox(width: 6),
            _buildTabPill(
              index: 2,
              icon: Icons.receipt_long_outlined,
              label: isBangla ? 'প্ল্যাটফর্ম লেজার' : 'Platform Ledger',
              badgeCount: ledgerCount,
              badgeColor: Colors.grey.shade500,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabPill({
    required int index,
    required IconData icon,
    required String label,
    required int badgeCount,
    required Color badgeColor,
  }) {
    final selected = _activeTabIndex == index;
    return InkWell(
      onTap: () => setState(() => _activeTabIndex = index),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? _brandGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? Colors.white : Colors.grey.shade700,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : Colors.grey.shade800,
              ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.22)
                      : badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  badgeCount.toString(),
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: selected ? Colors.white : badgeColor,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ─── Tab 1: All User Wallets ────────────────────────────────────────────────

  Widget _buildWalletsTab({
    required bool isBangla,
    required NumberFormat currencyFmt,
    required AdminWalletProvider provider,
  }) {
    final summary = provider.walletsSummary;
    final token = context.read<AuthProvider>().token;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Toolbar
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  runAlignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isBangla ? 'সকল ব্যবহারকারীর ওয়ালেট' : 'All User Wallets',
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: _inkDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isBangla
                              ? 'ব্যবহারকারীদের উপলব্ধ ও এস্ক্রো ব্যালেন্সের তালিকা'
                              : 'Available, locked escrow, and total balances across user accounts',
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildFilterChip(
                          label: isBangla ? 'সক্রিয়' : 'Active',
                          selected: provider.walletStatus == 'active',
                          onTap: () => provider.setWalletStatus(
                            'active',
                            token: token,
                          ),
                        ),
                        _buildFilterChip(
                          label: isBangla ? 'ফ্রোজেন' : 'Frozen',
                          selected: provider.walletStatus == 'frozen',
                          selectedColor: Colors.red.shade700,
                          onTap: () => provider.setWalletStatus(
                            'frozen',
                            token: token,
                          ),
                        ),
                        _buildFilterChip(
                          label: isBangla ? 'সকল' : 'All',
                          selected: provider.walletStatus == 'all',
                          onTap: () => provider.setWalletStatus(
                            'all',
                            token: token,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Totals Summary Strip
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: _bgSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Wrap(
                    spacing: 24,
                    runSpacing: 8,
                    children: [
                      _buildMiniSummaryItem(
                        label: isBangla ? 'মোট উপলব্ধ' : 'Total Available',
                        value: currencyFmt.format(summary.totalAvailableBalance),
                        color: const Color(0xFF16A34A),
                      ),
                      _buildMiniSummaryItem(
                        label: isBangla ? 'এস্ক্রোতে লক' : 'Total Locked',
                        value: currencyFmt.format(summary.totalLockedBalance),
                        color: const Color(0xFF2563EB),
                      ),
                      _buildMiniSummaryItem(
                        label: isBangla ? 'সর্বমোট ব্যালেন্স' : 'Combined Total',
                        value: currencyFmt.format(summary.totalBalance),
                        color: _inkDark,
                      ),
                      _buildMiniSummaryItem(
                        label: isBangla ? 'মোট ওয়ালেট' : 'Total Wallets',
                        value: provider.walletsTotal.toString(),
                        color: Colors.grey.shade700,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          if (provider.walletsError != null)
            Padding(
              padding: const EdgeInsets.all(20),
              child: _buildErrorBanner(
                message: provider.walletsError!,
                onRetry: () => provider.fetchWallets(token: token),
                isBangla: isBangla,
              ),
            ),

          if (provider.isLoadingWallets && provider.wallets.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 64),
              child: Center(
                child: CircularProgressIndicator(color: _brandGreen),
              ),
            )
          else if (provider.wallets.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: EmptyStateWidget(
                icon: Icons.account_balance_wallet_outlined,
                title: isBangla ? 'কোনো ওয়ালেট পাওয়া যায়নি' : 'No Wallets Found',
                subtitle: isBangla
                    ? 'নির্বাচিত ফিল্টারে কোনো ব্যবহারকারীর ওয়ালেট নেই।'
                    : 'No user wallets matched the selected status filter.',
              ),
            )
          else ...[
            if (provider.isLoadingWallets)
              const LinearProgressIndicator(
                minHeight: 2,
                color: _brandGreen,
              ),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 820) {
                  return _buildWalletsTable(
                    wallets: provider.wallets,
                    currencyFmt: currencyFmt,
                    isBangla: isBangla,
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: provider.wallets.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) => _buildWalletMobileCard(
                    wallet: provider.wallets[index],
                    currencyFmt: currencyFmt,
                    isBangla: isBangla,
                  ),
                );
              },
            ),
            const Divider(height: 1),
            _buildPaginationBar(
              page: provider.walletsPage,
              totalPages: provider.walletsTotalPages,
              totalItems: provider.walletsTotal,
              onPageChanged: (p) => provider.setWalletsPage(p, token: token),
              isBangla: isBangla,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWalletsTable({
    required List<AdminUserWalletModel> wallets,
    required NumberFormat currencyFmt,
    required bool isBangla,
  }) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          color: const Color(0xFFF8FAFC),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  isBangla ? 'ব্যবহারকারী' : 'USER & ACCOUNT',
                  style: _tableHeaderStyle,
                ),
              ),
              Expanded(
                flex: 1,
                child: Text(
                  isBangla ? 'অবস্থা' : 'STATUS',
                  style: _tableHeaderStyle,
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  isBangla ? 'উপলব্ধ ব্যালেন্স' : 'AVAILABLE',
                  style: _tableHeaderStyle,
                  textAlign: TextAlign.right,
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  isBangla ? 'এস্ক্রো লক' : 'LOCKED',
                  style: _tableHeaderStyle,
                  textAlign: TextAlign.right,
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  isBangla ? 'মোট ব্যালেন্স' : 'TOTAL',
                  style: _tableHeaderStyle,
                  textAlign: TextAlign.right,
                ),
              ),
              const SizedBox(width: 16),
              SizedBox(
                width: 120,
                child: Text(
                  isBangla ? 'অ্যাকশন' : 'ACTIONS',
                  style: _tableHeaderStyle,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: wallets.length,
          separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade100),
          itemBuilder: (context, index) {
            final wallet = wallets[index];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Row(
                      children: [
                        _buildUserAvatar(wallet.userName, wallet.userAvatarUrl),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      wallet.userName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                        color: _inkDark,
                                      ),
                                    ),
                                  ),
                                  if (wallet.isUserVerified) ...[
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.verified_rounded,
                                      size: 15,
                                      color: _brandGreen,
                                    ),
                                  ],
                                  const SizedBox(width: 6),
                                  _buildRoleBadge(wallet.userRole),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                wallet.userPhone.isNotEmpty
                                    ? wallet.userPhone
                                    : wallet.userId,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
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
                  Expanded(
                    flex: 1,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _buildStatusBadge(
                        label: wallet.status.toUpperCase(),
                        color: wallet.isFrozen
                            ? Colors.red.shade700
                            : _brandGreen,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      currencyFmt.format(wallet.availableBalance),
                      textAlign: TextAlign.right,
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: const Color(0xFF16A34A),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      currencyFmt.format(wallet.lockedBalance),
                      textAlign: TextAlign.right,
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: wallet.lockedBalance > 0
                            ? const Color(0xFF2563EB)
                            : Colors.grey.shade500,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      currencyFmt.format(wallet.totalBalance),
                      textAlign: TextAlign.right,
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: _inkDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 120,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton(
                        onPressed: wallet.userId.isEmpty
                            ? null
                            : () => _openUserRequests(wallet),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _brandGreen,
                          side: BorderSide(color: Colors.grey.shade300),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          isBangla ? 'অনুরোধ' : 'Requests',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildWalletMobileCard({
    required AdminUserWalletModel wallet,
    required NumberFormat currencyFmt,
    required bool isBangla,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildUserAvatar(wallet.userName, wallet.userAvatarUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            wallet.userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: _inkDark,
                            ),
                          ),
                        ),
                        if (wallet.isUserVerified) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified_rounded,
                            size: 15,
                            color: _brandGreen,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      wallet.userPhone.isNotEmpty
                          ? '${wallet.userPhone} • ${wallet.userRole.toUpperCase()}'
                          : wallet.userRole.toUpperCase(),
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              _buildStatusBadge(
                label: wallet.status.toUpperCase(),
                color: wallet.isFrozen ? Colors.red.shade700 : _brandGreen,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildMiniSummaryItem(
                    label: isBangla ? 'উপলব্ধ' : 'Available',
                    value: currencyFmt.format(wallet.availableBalance),
                    color: const Color(0xFF16A34A),
                  ),
                ),
                Expanded(
                  child: _buildMiniSummaryItem(
                    label: isBangla ? 'এস্ক্রো' : 'Locked',
                    value: currencyFmt.format(wallet.lockedBalance),
                    color: const Color(0xFF2563EB),
                  ),
                ),
                Expanded(
                  child: _buildMiniSummaryItem(
                    label: isBangla ? 'মোট' : 'Total',
                    value: currencyFmt.format(wallet.totalBalance),
                    color: _inkDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (wallet.userId.isNotEmpty)
                InkWell(
                  onTap: () => _copyToClipboard(wallet.userId, 'User ID'),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.copy_rounded,
                          size: 14,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'ID: ${_shortenId(wallet.userId)}',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                const SizedBox.shrink(),
              OutlinedButton.icon(
                onPressed: wallet.userId.isEmpty
                    ? null
                    : () => _openUserRequests(wallet),
                icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                label: Text(
                  isBangla ? 'অনুরোধ দেখুন' : 'View Requests',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _brandGreen,
                  side: BorderSide(color: Colors.grey.shade300),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── Tab 2: Wallet Requests (Deposit & Withdrawal) ─────────────────────────

  Widget _buildRequestsTab({
    required bool isBangla,
    required NumberFormat currencyFmt,
    required AdminWalletProvider provider,
  }) {
    final token = context.read<AuthProvider>().token;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  runAlignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isBangla
                              ? 'জমা ও উত্তোলন অনুরোধ'
                              : 'Deposit & Withdrawal Requests',
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: _inkDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isBangla
                              ? 'লেনদেন আইডি পরীক্ষা করে অনুমোদন বা বাতিল করুন'
                              : 'Inspect transaction references and approve or reject wallet requests',
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    if (provider.hasActiveRequestFilters)
                      TextButton.icon(
                        onPressed: () {
                          _searchController.clear();
                          provider.resetRequestFilters(token: token);
                        },
                        icon: const Icon(Icons.filter_alt_off_rounded, size: 17),
                        label: Text(
                          isBangla ? 'ফিল্টার রিসেট' : 'Reset Filters',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red.shade700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // Search bar + Type & Status Filters
                LayoutBuilder(
                  builder: (context, constraints) {
                    final searchField = TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      onSubmitted: (val) =>
                          provider.setRequestSearch(val, token: token),
                      decoration: InputDecoration(
                        hintText: isBangla
                            ? 'ট্রানজেকশন আইডি বা অ্যাকাউন্ট নম্বর দিয়ে খুঁজুন...'
                            : 'Search by Transaction ID or Account Number...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  provider.setRequestSearch('', token: token);
                                  setState(() {});
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: _bgSurface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                    );

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        searchField,
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 20,
                          runSpacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            // Type filters
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  isBangla ? 'ধরন:' : 'Type:',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                _buildFilterChip(
                                  label: isBangla ? 'সকল' : 'All',
                                  selected: provider.requestType == 'all',
                                  onTap: () => provider.setRequestType(
                                    'all',
                                    token: token,
                                  ),
                                ),
                                _buildFilterChip(
                                  label: isBangla ? 'জমা' : 'Deposit',
                                  selected: provider.requestType == 'deposit',
                                  selectedColor: const Color(0xFF16A34A),
                                  onTap: () => provider.setRequestType(
                                    'deposit',
                                    token: token,
                                  ),
                                ),
                                _buildFilterChip(
                                  label: isBangla ? 'উত্তোলন' : 'Withdrawal',
                                  selected: provider.requestType == 'withdrawal',
                                  selectedColor: const Color(0xFFD97706),
                                  onTap: () => provider.setRequestType(
                                    'withdrawal',
                                    token: token,
                                  ),
                                ),
                              ],
                            ),
                            // Status filters
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  isBangla ? 'অবস্থা:' : 'Status:',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                _buildFilterChip(
                                  label: isBangla ? 'সকল' : 'All',
                                  selected: provider.requestStatus == 'all',
                                  onTap: () => provider.setRequestStatus(
                                    'all',
                                    token: token,
                                  ),
                                ),
                                _buildFilterChip(
                                  label: isBangla ? 'অপেক্ষমান' : 'Pending',
                                  selected: provider.requestStatus == 'pending',
                                  selectedColor: const Color(0xFFD97706),
                                  onTap: () => provider.setRequestStatus(
                                    'pending',
                                    token: token,
                                  ),
                                ),
                                _buildFilterChip(
                                  label: isBangla ? 'অনুমোদিত' : 'Approved',
                                  selected: provider.requestStatus == 'approved',
                                  selectedColor: _brandGreen,
                                  onTap: () => provider.setRequestStatus(
                                    'approved',
                                    token: token,
                                  ),
                                ),
                                _buildFilterChip(
                                  label: isBangla ? 'বাতিল' : 'Rejected',
                                  selected: provider.requestStatus == 'rejected',
                                  selectedColor: Colors.red.shade700,
                                  onTap: () => provider.setRequestStatus(
                                    'rejected',
                                    token: token,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (provider.requestUserId.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          InputChip(
                            avatar: const Icon(
                              Icons.person_outline_rounded,
                              size: 16,
                            ),
                            label: Text(
                              'User: ${_shortenId(provider.requestUserId)}',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onDeleted: () =>
                                provider.setRequestUserId(null, token: token),
                            backgroundColor: const Color(0xFFE8F5E9),
                            deleteIconColor: _brandGreen,
                            side: const BorderSide(color: Color(0xFF81C784)),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          if (provider.requestsError != null)
            Padding(
              padding: const EdgeInsets.all(20),
              child: _buildErrorBanner(
                message: provider.requestsError!,
                onRetry: () => provider.fetchWalletRequests(token: token),
                isBangla: isBangla,
              ),
            ),

          if (provider.isLoadingRequests && provider.requests.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 64),
              child: Center(
                child: CircularProgressIndicator(color: _brandGreen),
              ),
            )
          else if (provider.requests.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: EmptyStateWidget(
                icon: Icons.receipt_long_outlined,
                title: isBangla
                    ? 'কোনো অনুরোধ পাওয়া যায়নি'
                    : 'No Wallet Requests Found',
                subtitle: isBangla
                    ? 'ফিল্টার পরিবর্তন করে আবার চেষ্টা করুন।'
                    : 'No deposit or withdrawal requests matched your filters.',
              ),
            )
          else ...[
            if (provider.isLoadingRequests)
              const LinearProgressIndicator(
                minHeight: 2,
                color: _brandGreen,
              ),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              itemCount: provider.requests.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _buildRequestCard(
                request: provider.requests[index],
                currencyFmt: currencyFmt,
                isBangla: isBangla,
              ),
            ),
            const Divider(height: 1),
            _buildPaginationBar(
              page: provider.requestsPage,
              totalPages: provider.requestsTotalPages,
              totalItems: provider.requestsTotal,
              onPageChanged: (p) => provider.setRequestsPage(p, token: token),
              isBangla: isBangla,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRequestCard({
    required AdminWalletRequestModel request,
    required NumberFormat currencyFmt,
    required bool isBangla,
  }) {
    final isDeposit = request.isDeposit;
    final typeColor = isDeposit
        ? const Color(0xFF16A34A)
        : const Color(0xFFD97706);
    final statusColor = request.isApproved
        ? _brandGreen
        : request.isRejected
            ? Colors.red.shade700
            : const Color(0xFFD97706);
    final dateStr = request.createdAt != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(request.createdAt!)
        : '—';

    return InkWell(
      onTap: () => _openRequestDetails(request),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _bgSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: request.isPending
                ? const Color(0xFFFCD34D)
                : Colors.grey.shade200,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 700;

            final leftSection = Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: typeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isDeposit
                        ? Icons.south_west_rounded
                        : Icons.north_east_rounded,
                    color: typeColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            currencyFmt.format(request.amount),
                            style: GoogleFonts.outfit(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: _inkDark,
                            ),
                          ),
                          _buildStatusBadge(
                            label: request.type.toUpperCase(),
                            color: typeColor,
                          ),
                          _buildStatusBadge(
                            label: request.status.toUpperCase(),
                            color: statusColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${request.userName}${request.userPhone.isNotEmpty ? ' • ${request.userPhone}' : ''}',
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          _buildMetaTag(
                            Icons.account_balance_rounded,
                            request.paymentMethod,
                          ),
                          if (request.accountNumber != null)
                            _buildMetaTag(
                              Icons.phone_android_rounded,
                              request.accountNumber!,
                            ),
                          if (request.transactionId != null)
                            InkWell(
                              onTap: () => _copyToClipboard(
                                request.transactionId!,
                                'Transaction ID',
                              ),
                              child: _buildMetaTag(
                                Icons.receipt_rounded,
                                'Tx: ${request.transactionId!}',
                                highlight: true,
                              ),
                            ),
                          _buildMetaTag(Icons.schedule_rounded, dateStr),
                        ],
                      ),
                      if (request.adminNote != null &&
                          request.adminNote!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          '${isBangla ? 'নোট' : 'Note'}: ${request.adminNote!}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );

            final actionButtons = Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openRequestDetails(request),
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: Text(
                    isBangla ? 'বিস্তারিত' : 'Details',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _inkDark,
                    backgroundColor: Colors.white,
                    side: BorderSide(color: Colors.grey.shade300),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                if (request.isPending)
                  ElevatedButton.icon(
                    onPressed: () => _openVerifyDialog(request),
                    icon: const Icon(Icons.verified_outlined, size: 16),
                    label: Text(
                      isBangla ? 'যাচাই করুন' : 'Verify',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brandGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
              ],
            );

            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: leftSection),
                  const SizedBox(width: 16),
                  actionButtons,
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                leftSection,
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerRight, child: actionButtons),
              ],
            );
          },
        ),
      ),
    );
  }

  // ─── Tab 3: Platform Transaction Ledger ─────────────────────────────────────

  Widget _buildPlatformLedgerTab({
    required bool isBangla,
    required NumberFormat currencyFmt,
    required List<Transaction> transactions,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isBangla ? 'প্ল্যাটফর্ম লেনদেন লেজার' : 'Platform Transaction Ledger',
            style: GoogleFonts.outfit(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _inkDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isBangla
                ? 'অর্ডার কমিশন ও সিস্টেম লেনদেনের রেকর্ড'
                : 'Recent order commission and wallet ledger entries',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 16),
          if (transactions.isEmpty)
            EmptyStateWidget(
              icon: Icons.receipt_long_outlined,
              title: isBangla ? 'কোনো লেনদেন নেই' : 'No Transactions Yet',
              subtitle: isBangla
                  ? 'সার্ভার থেকে প্ল্যাটফর্ম ওয়ালেট লেনদেন এখানে প্রদর্শিত হবে।'
                  : 'Platform wallet transactions from the server will appear here.',
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: transactions.length,
              itemBuilder: (context, index) {
                final tx = transactions[index];
                return TransactionCard(
                  transaction: tx,
                  description: tx.type == TransactionType.deposit
                      ? 'Commission Collected'
                      : 'Wallet Transaction',
                  currencyFormat: currencyFmt,
                );
              },
            ),
        ],
      ),
    );
  }

  // ─── Shared UI Helpers ──────────────────────────────────────────────────────

  TextStyle get _tableHeaderStyle => GoogleFonts.outfit(
    fontSize: 11,
    fontWeight: FontWeight.bold,
    color: Colors.grey.shade600,
    letterSpacing: 0.6,
  );

  Widget _buildUserAvatar(String name, String? avatarUrl) {
    final initial = name.trim().isNotEmpty
        ? name.trim()[0].toUpperCase()
        : 'U';
    return CircleAvatar(
      radius: 20,
      backgroundColor: const Color(0xFFE8F5E9),
      backgroundImage: avatarUrl != null && avatarUrl.isNotEmpty
          ? NetworkImage(avatarUrl)
          : null,
      child: avatarUrl == null || avatarUrl.isEmpty
          ? Text(
              initial,
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                color: _brandGreen,
              ),
            )
          : null,
    );
  }

  Widget _buildRoleBadge(String role) {
    final color = role == 'farmer'
        ? const Color(0xFF15803D)
        : role == 'buyer'
            ? const Color(0xFF0369A1)
            : Colors.grey.shade700;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        role.toUpperCase(),
        style: GoogleFonts.outfit(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _buildStatusBadge({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: GoogleFonts.outfit(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    Color selectedColor = _brandGreen,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? selectedColor : _bgSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? selectedColor : Colors.grey.shade300,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : Colors.grey.shade700,
          ),
        ),
      ),
    );
  }

  Widget _buildMiniSummaryItem({
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildMetaTag(
    IconData icon,
    String text, {
    bool highlight = false,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 13,
          color: highlight ? _brandGreen : Colors.grey.shade600,
        ),
        const SizedBox(width: 4),
        Text(
          text,
          style: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: highlight ? FontWeight.w600 : FontWeight.normal,
            color: highlight ? _brandGreen : Colors.grey.shade700,
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBanner({
    required String message,
    required VoidCallback onRetry,
    required bool isBangla,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: Colors.amber.shade900,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.amber.shade900,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(
              isBangla ? 'পুনরায় চেষ্টা' : 'Retry',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                color: Colors.amber.shade900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationBar({
    required int page,
    required int totalPages,
    required int totalItems,
    required ValueChanged<int> onPageChanged,
    required bool isBangla,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        runAlignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Text(
            isBangla
                ? 'পৃষ্ঠা $page / $totalPages (মোট $totalItems)'
                : 'Page $page of $totalPages • $totalItems total',
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade600,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: page > 1 ? () => onPageChanged(page - 1) : null,
                icon: const Icon(Icons.chevron_left_rounded, size: 18),
                label: Text(
                  isBangla ? 'পূর্ববর্তী' : 'Prev',
                  style: GoogleFonts.outfit(fontSize: 12),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed:
                    page < totalPages ? () => onPageChanged(page + 1) : null,
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                label: Text(
                  isBangla ? 'পরবর্তী' : 'Next',
                  style: GoogleFonts.outfit(fontSize: 12),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _shortenId(String id) {
    if (id.length <= 12) return id;
    return '${id.substring(0, 8)}...${id.substring(id.length - 4)}';
  }
}

class _KpiCardData {
  final String title;
  final String value;
  final String subtitle;
  final String badge;
  final IconData icon;
  final Color accent;
  final Color softBg;
  final VoidCallback? onTap;

  const _KpiCardData({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.accent,
    required this.softBg,
    this.onTap,
  });
}

// ─── Request Details Dialog (GET /api/v1/admin/wallet/requests/{id}) ────────

class _RequestDetailsDialog extends StatelessWidget {
  final void Function(String text, String label) onCopy;
  final void Function(AdminWalletRequestModel request, String initialDecision)
      onVerifyTap;

  const _RequestDetailsDialog({
    required this.onCopy,
    required this.onVerifyTap,
  });

  @override
  Widget build(BuildContext context) {
    final walletProvider = context.watch<AdminWalletProvider>();
    final request = walletProvider.selectedRequest;
    final isLoading = walletProvider.isLoadingDetails;
    final error = walletProvider.detailsError;
    final currencyFmt = NumberFormat.currency(symbol: '৳', decimalDigits: 2);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 16, 12),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5E9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              color: Color(0xFF2E7D32),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Wallet Request Details',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                if (request != null)
                  Text(
                    'Request ID: ${request.id}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(
                    minHeight: 2.5,
                    color: Color(0xFF2E7D32),
                  ),
                ),
              if (error != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: Colors.amber.shade900,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Could not refresh server details: $error',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: Colors.amber.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (request != null) ...[
                // Hero amount summary
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${request.type.toUpperCase()} AMOUNT',
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade600,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            currencyFmt.format(request.amount),
                            style: GoogleFonts.outfit(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                      _DetailStatusPill(status: request.status),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                _buildDetailSection(
                  title: 'User & Account Information',
                  children: [
                    _DetailRow(label: 'User Name', value: request.userName),
                    if (request.userPhone.isNotEmpty)
                      _DetailRow(
                        label: 'Phone',
                        value: request.userPhone,
                        onCopy: () => onCopy(request.userPhone, 'Phone'),
                      ),
                    if (request.userEmail != null)
                      _DetailRow(label: 'Email', value: request.userEmail!),
                    _DetailRow(
                      label: 'Role',
                      value: request.userRole.toUpperCase(),
                    ),
                    if (request.userId.isNotEmpty)
                      _DetailRow(
                        label: 'User ID',
                        value: request.userId,
                        onCopy: () => onCopy(request.userId, 'User ID'),
                      ),
                    if (request.walletId != null)
                      _DetailRow(
                        label: 'Wallet ID',
                        value: request.walletId!,
                        onCopy: () => onCopy(request.walletId!, 'Wallet ID'),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                _buildDetailSection(
                  title: 'Payment & Audit Trail',
                  children: [
                    _DetailRow(
                      label: 'Payment Method',
                      value: request.paymentMethod,
                    ),
                    if (request.accountNumber != null)
                      _DetailRow(
                        label: 'Account Number',
                        value: request.accountNumber!,
                        onCopy: () =>
                            onCopy(request.accountNumber!, 'Account Number'),
                      ),
                    if (request.transactionId != null)
                      _DetailRow(
                        label: 'Transaction ID',
                        value: request.transactionId!,
                        onCopy: () =>
                            onCopy(request.transactionId!, 'Transaction ID'),
                      ),
                    if (request.referenceId != null)
                      _DetailRow(
                        label: 'Reference ID',
                        value: request.referenceId!,
                        onCopy: () =>
                            onCopy(request.referenceId!, 'Reference ID'),
                      ),
                    if (request.balanceBefore != null)
                      _DetailRow(
                        label: 'Balance Before',
                        value: currencyFmt.format(request.balanceBefore),
                      ),
                    if (request.balanceAfter != null)
                      _DetailRow(
                        label: 'Balance After',
                        value: currencyFmt.format(request.balanceAfter),
                      ),
                    if (request.userNote != null)
                      _DetailRow(label: 'User Note', value: request.userNote!),
                    if (request.adminNote != null)
                      _DetailRow(
                        label: 'Admin Note',
                        value: request.adminNote!,
                      ),
                    if (request.verifiedBy != null)
                      _DetailRow(
                        label: 'Verified By',
                        value: request.verifiedBy!,
                      ),
                    if (request.verifiedAt != null)
                      _DetailRow(
                        label: 'Verified At',
                        value: DateFormat(
                          'dd MMM yyyy, hh:mm a',
                        ).format(request.verifiedAt!),
                      ),
                    if (request.createdAt != null)
                      _DetailRow(
                        label: 'Submitted At',
                        value: DateFormat(
                          'dd MMM yyyy, hh:mm a',
                        ).format(request.createdAt!),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Close',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
        ),
        if (request != null && request.isPending) ...[
          OutlinedButton.icon(
            onPressed: () => onVerifyTap(request, 'rejected'),
            icon: const Icon(Icons.close_rounded, size: 16),
            label: Text(
              'Reject',
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade700,
              side: BorderSide(color: Colors.red.shade300),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          ElevatedButton.icon(
            onPressed: () => onVerifyTap(request, 'approved'),
            icon: const Icon(Icons.check_rounded, size: 16),
            label: Text(
              'Approve',
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDetailSection({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onCopy;

  const _DetailRow({
    required this.label,
    required this.value,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF0F172A),
              ),
            ),
          ),
          if (onCopy != null)
            InkWell(
              onTap: onCopy,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  Icons.copy_rounded,
                  size: 14,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DetailStatusPill extends StatelessWidget {
  final String status;

  const _DetailStatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();
    final color = normalized == 'approved'
        ? const Color(0xFF2E7D32)
        : normalized == 'rejected'
            ? Colors.red.shade700
            : const Color(0xFFD97706);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        normalized.toUpperCase(),
        style: GoogleFonts.outfit(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

// ─── Verify Request Dialog (PATCH /api/v1/admin/wallet/requests/{id}/verify) ─

class _VerifyWalletRequestDialog extends StatefulWidget {
  final AdminWalletRequestModel request;
  final String initialDecision;

  const _VerifyWalletRequestDialog({
    required this.request,
    required this.initialDecision,
  });

  @override
  State<_VerifyWalletRequestDialog> createState() =>
      _VerifyWalletRequestDialogState();
}

class _VerifyWalletRequestDialogState
    extends State<_VerifyWalletRequestDialog> {
  late String _decision; // 'approved' | 'rejected'
  late TextEditingController _txIdController;
  late TextEditingController _adminNoteController;

  @override
  void initState() {
    super.initState();
    _decision = widget.initialDecision;
    _txIdController = TextEditingController(
      text: widget.request.transactionId ?? '',
    );
    _adminNoteController = TextEditingController(
      text: _decision == 'approved'
          ? 'Verified with ${widget.request.paymentMethod} statement.'
          : 'Unable to verify transaction reference.',
    );
  }

  @override
  void dispose() {
    _txIdController.dispose();
    _adminNoteController.dispose();
    super.dispose();
  }

  void _setDecision(String value) {
    setState(() {
      _decision = value;
      if (_adminNoteController.text.startsWith('Verified with ') ||
          _adminNoteController.text.startsWith('Unable to verify')) {
        _adminNoteController.text = value == 'approved'
            ? 'Verified with ${widget.request.paymentMethod} statement.'
            : 'Unable to verify transaction reference.';
      }
    });
  }

  Future<void> _submit() async {
    final token = context.read<AuthProvider>().token;
    final walletProvider = context.read<AdminWalletProvider>();
    final isApprove = _decision == 'approved';

    final ok = await walletProvider.verifyRequest(
      requestId: widget.request.id,
      status: _decision,
      transactionId: _txIdController.text.trim(),
      adminNote: _adminNoteController.text.trim(),
      token: token,
    );

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isApprove
                      ? 'Request approved & user wallet updated.'
                      : 'Request rejected successfully.',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          backgroundColor: isApprove
              ? const Color(0xFF2E7D32)
              : Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final walletProvider = context.watch<AdminWalletProvider>();
    final isSubmitting = walletProvider.isVerifying;
    final error = walletProvider.verifyError;
    final isApprove = _decision == 'approved';
    final currencyFmt = NumberFormat.currency(symbol: '৳', decimalDigits: 0);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      actionsPadding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isApprove ? const Color(0xFFE8F5E9) : Colors.red.shade50,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isApprove ? Icons.verified_rounded : Icons.cancel_rounded,
              color: isApprove
                  ? const Color(0xFF2E7D32)
                  : Colors.red.shade700,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Verify Wallet Request',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Request summary box
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F9FA),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${widget.request.type.toUpperCase()} • ${currencyFmt.format(widget.request.amount)}',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${widget.request.userName} • ${widget.request.paymentMethod}'
                      '${widget.request.accountNumber != null ? ' (${widget.request.accountNumber})' : ''}',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Approve / Reject Toggle
              Text(
                'Verification Decision',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _DecisionOptionButton(
                      label: 'Approve',
                      icon: Icons.check_circle_outline_rounded,
                      selected: isApprove,
                      color: const Color(0xFF2E7D32),
                      onTap: isSubmitting ? null : () => _setDecision('approved'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DecisionOptionButton(
                      label: 'Reject',
                      icon: Icons.highlight_off_rounded,
                      selected: !isApprove,
                      color: Colors.red.shade700,
                      onTap: isSubmitting ? null : () => _setDecision('rejected'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Text(
                'External Transaction / Payout ID',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _txIdController,
                enabled: !isSubmitting,
                decoration: InputDecoration(
                  hintText: 'e.g. BKASH-PAYOUT-12345',
                  filled: true,
                  fillColor: const Color(0xFFF8F9FA),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Text(
                'Admin Audit Note',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _adminNoteController,
                enabled: !isSubmitting,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'e.g. Verified with bKash statement.',
                  filled: true,
                  fillColor: const Color(0xFFF8F9FA),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
              ),

              if (error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: Colors.red.shade700,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          error,
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: Colors.red.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: isSubmitting ? null : () => Navigator.of(context).pop(false),
          child: Text(
            'Cancel',
            style: GoogleFonts.outfit(
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: isSubmitting ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: isApprove
                ? const Color(0xFF2E7D32)
                : Colors.red.shade700,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  isApprove ? 'Confirm Approval' : 'Confirm Rejection',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                ),
        ),
      ],
    );
  }
}

class _DecisionOptionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback? onTap;

  const _DecisionOptionButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.1) : const Color(0xFFF8F9FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : Colors.grey.shade300,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: selected ? color : Colors.grey.shade600),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: selected ? color : Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
