import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/utils/bangla_text_renderer.dart';

// ─── Shared Formatting Helpers ────────────────────────────────────────────────

String _formatFullTaka(double value, bool isBangla) {
  if (isBangla) {
    return BanglaTextRenderer.formatTaka(value);
  }
  return NumberFormat.currency(symbol: '৳', decimalDigits: 0).format(value);
}

String _formatCompactTaka(double value, bool isBangla) {
  final absVal = value.abs();
  final sign = value < 0 ? '-' : '';
  String body;
  if (absVal >= 10000000) {
    body = '${(absVal / 10000000).toStringAsFixed(1)}Cr';
  } else if (absVal >= 100000) {
    body = '${(absVal / 100000).toStringAsFixed(1)}L';
  } else if (absVal >= 1000) {
    final k = absVal / 1000;
    body = '${k >= 100 ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}k';
  } else {
    body = absVal.toStringAsFixed(0);
  }
  final formatted = '$sign৳$body';
  return isBangla ? BanglaTextRenderer.toBanglaNumber(formatted) : formatted;
}

String _formatCompactCount(double value, bool isBangla) {
  final absVal = value.abs();
  String body;
  if (absVal >= 1000000) {
    body = '${(absVal / 1000000).toStringAsFixed(1)}M';
  } else if (absVal >= 1000) {
    final k = absVal / 1000;
    body = '${k >= 100 ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}k';
  } else {
    body = absVal.toStringAsFixed(0);
  }
  return isBangla ? BanglaTextRenderer.toBanglaNumber(body) : body;
}

String _formatCount(int value, bool isBangla) {
  if (isBangla) {
    return BanglaTextRenderer.toBanglaNumber(value);
  }
  return NumberFormat('#,##0').format(value);
}

String _formatPercent(double ratio, bool isBangla, {int decimals = 1}) {
  final pct = (ratio.clamp(0.0, 1.0) * 100);
  final raw = decimals == 0
      ? '${pct.round()}%'
      : '${pct.toStringAsFixed(decimals)}%';
  return isBangla ? BanglaTextRenderer.toBanglaNumber(raw) : raw;
}

/// Computes a clean, human-readable upper bound for chart Y-axes.
double _niceAxisMax(double rawMax) {
  if (rawMax <= 0) return 100;
  final exponent = (math.log(rawMax) / math.ln10).floor();
  final magnitude = math.pow(10, exponent).toDouble();
  final normalized = rawMax / magnitude;
  double niceNormalized;
  if (normalized <= 1.2) {
    niceNormalized = 1.2;
  } else if (normalized <= 1.5) {
    niceNormalized = 1.5;
  } else if (normalized <= 2) {
    niceNormalized = 2;
  } else if (normalized <= 2.5) {
    niceNormalized = 2.5;
  } else if (normalized <= 3) {
    niceNormalized = 3;
  } else if (normalized <= 4) {
    niceNormalized = 4;
  } else if (normalized <= 5) {
    niceNormalized = 5;
  } else if (normalized <= 6) {
    niceNormalized = 6;
  } else if (normalized <= 8) {
    niceNormalized = 8;
  } else {
    niceNormalized = 10;
  }
  return niceNormalized * magnitude;
}

// ═══════════════════════════════════════════════════════════════════════════════
// 1. PLATFORM FINANCIAL SNAPSHOT CARD (Interactive Donut & Bar Chart)
// ═══════════════════════════════════════════════════════════════════════════════

enum _FinancialChartMode { donut, bar }

class _FinancialSlice {
  final String label;
  final String shortLabel;
  final String subtitle;
  final double value;
  final Color color;
  final Color deepColor;
  final IconData icon;

  const _FinancialSlice({
    required this.label,
    required this.shortLabel,
    required this.subtitle,
    required this.value,
    required this.color,
    required this.deepColor,
    required this.icon,
  });
}

class PlatformFinancialSnapshotCard extends StatefulWidget {
  final double totalRevenue;
  final double activeEscrow;
  final double availableFloat;
  final double combinedPool;
  final int walletsTotal;
  final int activeWalletsCount;
  final int frozenWalletsCount;
  final int pendingTotal;
  final bool isBangla;
  final VoidCallback? onTapWallet;
  final VoidCallback? onTapEscrow;

  const PlatformFinancialSnapshotCard({
    super.key,
    required this.totalRevenue,
    required this.activeEscrow,
    required this.availableFloat,
    required this.combinedPool,
    required this.walletsTotal,
    required this.activeWalletsCount,
    required this.frozenWalletsCount,
    required this.pendingTotal,
    required this.isBangla,
    this.onTapWallet,
    this.onTapEscrow,
  });

  @override
  State<PlatformFinancialSnapshotCard> createState() =>
      _PlatformFinancialSnapshotCardState();
}

class _PlatformFinancialSnapshotCardState
    extends State<PlatformFinancialSnapshotCard> {
  _FinancialChartMode _chartMode = _FinancialChartMode.donut;
  int? _selectedIndex;

  @override
  Widget build(BuildContext context) {
    final isBangla = widget.isBangla;
    final revenue = widget.totalRevenue.clamp(0.0, double.infinity);
    final escrow = widget.activeEscrow.clamp(0.0, double.infinity);
    final available = widget.availableFloat.clamp(0.0, double.infinity);
    final userLiquidity = widget.combinedPool > 0
        ? widget.combinedPool
        : (available + escrow);
    final totalCapital = revenue + escrow + available;
    final escrowCoverage = userLiquidity > 0
        ? (escrow / userLiquidity).clamp(0.0, 1.0)
        : 0.0;

    final donutSlices = [
      _FinancialSlice(
        label: isBangla ? 'মোট প্ল্যাটফর্ম আয়' : 'Gross Platform Revenue',
        shortLabel: isBangla ? 'আয়' : 'Revenue',
        subtitle: isBangla
            ? 'কমিশন ও সার্ভিস চার্জ'
            : 'Commissions & service fees',
        value: revenue,
        color: const Color(0xFF4ADE80),
        deepColor: const Color(0xFF16A34A),
        icon: Icons.trending_up_rounded,
      ),
      _FinancialSlice(
        label: isBangla ? 'সক্রিয় এসক্রো তহবিল' : 'Active Escrow Pool',
        shortLabel: isBangla ? 'এসক্রো' : 'Escrow',
        subtitle: isBangla
            ? 'চলমান অর্ডারে সুরক্ষিত'
            : 'Protected in active orders',
        value: escrow,
        color: const Color(0xFF60A5FA),
        deepColor: const Color(0xFF2563EB),
        icon: Icons.shield_outlined,
      ),
      _FinancialSlice(
        label: isBangla ? 'উপলব্ধ ইউজার ফ্লোট' : 'Available User Float',
        shortLabel: isBangla ? 'ফ্লোট' : 'Available',
        subtitle: isBangla
            ? '${_formatCount(widget.walletsTotal, true)}টি ওয়ালেটে সংরক্ষিত'
            : 'Across ${_formatCount(widget.walletsTotal, false)} user wallets',
        value: available,
        color: const Color(0xFF2DD4BF),
        deepColor: const Color(0xFF0D9488),
        icon: Icons.account_balance_wallet_outlined,
      ),
    ];

    final barSlices = [
      ...donutSlices,
      _FinancialSlice(
        label: isBangla ? 'মোট ওয়ালেট পুল' : 'Total User Liquidity',
        shortLabel: isBangla ? 'মোট পুল' : 'User Pool',
        subtitle: isBangla
            ? 'উপলব্ধ + এসক্রো ব্যালেন্স'
            : 'Available + locked balances',
        value: userLiquidity,
        color: const Color(0xFFA78BFA),
        deepColor: const Color(0xFF7C3AED),
        icon: Icons.savings_outlined,
      ),
    ];

    // Ensure selected index is valid when switching modes
    final maxValidIndex =
        _chartMode == _FinancialChartMode.donut ? donutSlices.length : barSlices.length;
    final activeSelection =
        (_selectedIndex != null && _selectedIndex! < maxValidIndex)
            ? _selectedIndex
            : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0B1120),
            Color(0xFF17253B),
            Color(0xFF114B46),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header Row ──────────────────────────────────────────────────
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4ADE80).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: const Color(0xFF4ADE80).withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Icon(
                      Icons.insights_rounded,
                      color: Color(0xFF4ADE80),
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isBangla
                              ? 'আর্থিক ও প্ল্যাটফর্ম সারসংক্ষেপ'
                              : 'Platform Financial Snapshot',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: -0.2,
                          ),
                        ),
                        Text(
                          isBangla
                              ? 'মোট পরিচালিত মূলধন: ${_formatFullTaka(totalCapital, true)}'
                              : 'Managed capital: ${_formatFullTaka(totalCapital, false)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            color: Colors.white.withValues(alpha: 0.62),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // Chart Mode Toggle Pill
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.1),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildDarkToggleChip(
                            icon: Icons.donut_large_rounded,
                            label: isBangla ? 'বণ্টন' : 'Allocation',
                            selected: _chartMode == _FinancialChartMode.donut,
                            onTap: () => setState(() {
                              _chartMode = _FinancialChartMode.donut;
                              if (_selectedIndex != null &&
                                  _selectedIndex! >= donutSlices.length) {
                                _selectedIndex = null;
                              }
                            }),
                          ),
                          const SizedBox(width: 2),
                          _buildDarkToggleChip(
                            icon: Icons.bar_chart_rounded,
                            label: isBangla ? 'তুলনা' : 'Comparison',
                            selected: _chartMode == _FinancialChartMode.bar,
                            onTap: () => setState(() {
                              _chartMode = _FinancialChartMode.bar;
                            }),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Pending Queue Pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: widget.pendingTotal > 0
                          ? const Color(0xFFF59E0B).withValues(alpha: 0.18)
                          : const Color(0xFF22C55E).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: widget.pendingTotal > 0
                            ? const Color(0xFFFBBF24).withValues(alpha: 0.42)
                            : const Color(0xFF4ADE80).withValues(alpha: 0.42),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: widget.pendingTotal > 0
                                ? const Color(0xFFFBBF24)
                                : const Color(0xFF4ADE80),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          widget.pendingTotal > 0
                              ? (isBangla
                                    ? '${_formatCount(widget.pendingTotal, true)}টি অনুমোদন বাকি'
                                    : '${widget.pendingTotal} Pending Reviews')
                              : (isBangla
                                    ? 'সব কার্যক্রম স্বাভাবিক'
                                    : 'All Queues Clear'),
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: widget.pendingTotal > 0
                                ? const Color(0xFFFDE68A)
                                : const Color(0xFF86EFAC),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Chart + Interactive Financial Breakdown ────────────────────
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 740;

              final chartPanel = Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.045),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _chartMode == _FinancialChartMode.donut
                                ? (isBangla
                                      ? 'মূলধন বণ্টন চার্ট'
                                      : 'Capital Composition')
                                : (isBangla
                                      ? 'আর্থিক তুলনামূলক চার্ট'
                                      : 'Financial Comparison'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (activeSelection != null)
                          GestureDetector(
                            onTap: () => setState(() => _selectedIndex = null),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isBangla ? 'রিসেট' : 'Reset',
                                style: GoogleFonts.outfit(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                              ),
                            ),
                          )
                        else
                          Text(
                            isBangla ? 'ট্যাপ করে দেখুন' : 'Tap to inspect',
                            style: GoogleFonts.outfit(
                              fontSize: 10.5,
                              color: Colors.white.withValues(alpha: 0.45),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: _chartMode == _FinancialChartMode.donut
                          ? _buildDonutChart(
                              key: const ValueKey('financial-donut'),
                              slices: donutSlices,
                              totalCapital: totalCapital,
                              selectedIndex: activeSelection,
                              isBangla: isBangla,
                            )
                          : _buildFinancialBarChart(
                              key: const ValueKey('financial-bars'),
                              slices: barSlices,
                              selectedIndex: activeSelection,
                              isBangla: isBangla,
                            ),
                    ),
                  ],
                ),
              );

              final breakdownPanel = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...List.generate(donutSlices.length, (index) {
                    final slice = donutSlices[index];
                    final share = totalCapital > 0
                        ? (slice.value / totalCapital).clamp(0.0, 1.0)
                        : 0.0;
                    final isSelected = activeSelection == index;

                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: index < donutSlices.length - 1 ? 10 : 0,
                      ),
                      child: _buildFinancialLegendCard(
                        slice: slice,
                        share: share,
                        isSelected: isSelected,
                        isDimmed:
                            activeSelection != null && activeSelection != index,
                        isBangla: isBangla,
                        onTap: () {
                          setState(() {
                            _selectedIndex =
                                _selectedIndex == index ? null : index;
                          });
                        },
                      ),
                    );
                  }),
                ],
              );

              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 5, child: chartPanel),
                    const SizedBox(width: 20),
                    Expanded(flex: 6, child: breakdownPanel),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  chartPanel,
                  const SizedBox(height: 16),
                  breakdownPanel,
                ],
              );
            },
          ),

          const SizedBox(height: 18),

          // ── Bottom Treasury Micro-Metrics Strip ────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              runAlignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 10,
              children: [
                _buildFooterMetric(
                  icon: Icons.savings_outlined,
                  color: const Color(0xFFA78BFA),
                  label: isBangla ? 'মোট ওয়ালেট পুল' : 'Total User Liquidity',
                  value: _formatFullTaka(userLiquidity, isBangla),
                  onTap: widget.onTapWallet,
                ),
                _buildFooterMetric(
                  icon: Icons.lock_outline_rounded,
                  color: const Color(0xFF60A5FA),
                  label: isBangla ? 'এসক্রো অনুপাত' : 'Escrow Ratio',
                  value: _formatPercent(escrowCoverage, isBangla, decimals: 1),
                  onTap: widget.onTapEscrow,
                ),
                _buildFooterMetric(
                  icon: Icons.verified_outlined,
                  color: const Color(0xFF4ADE80),
                  label: isBangla ? 'সক্রিয় ওয়ালেট' : 'Active Wallets',
                  value:
                      '${_formatCount(widget.activeWalletsCount, isBangla)} / ${_formatCount(widget.walletsTotal, isBangla)}',
                  onTap: widget.onTapWallet,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDarkToggleChip({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected
                  ? const Color(0xFF4ADE80)
                  : Colors.white.withValues(alpha: 0.58),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDonutChart({
    required Key key,
    required List<_FinancialSlice> slices,
    required double totalCapital,
    required int? selectedIndex,
    required bool isBangla,
  }) {
    final selectedSlice =
        selectedIndex != null ? slices[selectedIndex] : null;
    final centerTitle = selectedSlice != null
        ? selectedSlice.shortLabel.toUpperCase()
        : (isBangla ? 'মোট মূলধন' : 'TOTAL CAPITAL');
    final centerAmount = selectedSlice != null
        ? _formatCompactTaka(selectedSlice.value, isBangla)
        : _formatCompactTaka(totalCapital, isBangla);
    final centerPct = selectedSlice != null && totalCapital > 0
        ? _formatPercent(selectedSlice.value / totalCapital, isBangla)
        : (totalCapital > 0
              ? _formatPercent(1.0, isBangla, decimals: 0)
              : _formatPercent(0.0, isBangla, decimals: 0));
    final accentColor = selectedSlice?.color ?? const Color(0xFF4ADE80);

    const double chartSize = 188;

    return TweenAnimationBuilder<double>(
      key: key,
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 780),
      curve: Curves.easeOutCubic,
      builder: (context, progress, _) {
        return Center(
          child: SizedBox(
            width: chartSize,
            height: chartSize,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) => _handleDonutTap(
                details.localPosition,
                chartSize,
                slices,
                totalCapital,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(chartSize, chartSize),
                    painter: _FinancialDonutPainter(
                      slices: slices,
                      total: totalCapital,
                      selectedIndex: selectedIndex,
                      progress: progress,
                    ),
                  ),
                  SizedBox(
                    width: chartSize * 0.58,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          centerTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: Colors.white.withValues(alpha: 0.62),
                          ),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            centerAmount,
                            style: GoogleFonts.outfit(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.5,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: accentColor.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            centerPct,
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: accentColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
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
        );
      },
    );
  }

  void _handleDonutTap(
    Offset localPos,
    double size,
    List<_FinancialSlice> slices,
    double total,
  ) {
    final center = Offset(size / 2, size / 2);
    final dx = localPos.dx - center.dx;
    final dy = localPos.dy - center.dy;
    final distance = math.sqrt(dx * dx + dy * dy);
    final outerRadius = size / 2;
    final innerRadius = outerRadius - 38;

    if (distance < innerRadius) {
      if (_selectedIndex != null) {
        setState(() => _selectedIndex = null);
      }
      return;
    }
    if (distance > outerRadius + 8 || total <= 0) return;

    // Angle starting at -pi/2 (12 o'clock) moving clockwise in [0, 2*pi)
    var angle = math.atan2(dy, dx) + (math.pi / 2);
    if (angle < 0) angle += 2 * math.pi;

    double currentAngle = 0;
    for (int i = 0; i < slices.length; i++) {
      final sweep = (slices[i].value / total) * 2 * math.pi;
      if (slices[i].value > 0 &&
          angle >= currentAngle &&
          angle <= currentAngle + sweep) {
        setState(() {
          _selectedIndex = _selectedIndex == i ? null : i;
        });
        return;
      }
      currentAngle += sweep;
    }
  }

  Widget _buildFinancialBarChart({
    required Key key,
    required List<_FinancialSlice> slices,
    required int? selectedIndex,
    required bool isBangla,
  }) {
    final rawMax = slices.fold<double>(
      0.0,
      (prev, s) => s.value > prev ? s.value : prev,
    );
    final axisMax = _niceAxisMax(rawMax);

    return TweenAnimationBuilder<double>(
      key: key,
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 680),
      curve: Curves.easeOutCubic,
      builder: (context, progress, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final chartWidth = constraints.maxWidth;
            const double chartHeight = 188;
            const double leftGutter = 46;
            const double rightPad = 8;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                final plotWidth = chartWidth - leftGutter - rightPad;
                if (plotWidth <= 0) return;
                final relX = details.localPosition.dx - leftGutter;
                if (relX < 0 || relX > plotWidth) {
                  setState(() => _selectedIndex = null);
                  return;
                }
                final slotWidth = plotWidth / slices.length;
                final tapped = (relX / slotWidth)
                    .floor()
                    .clamp(0, slices.length - 1);
                setState(() {
                  _selectedIndex = _selectedIndex == tapped ? null : tapped;
                });
              },
              child: CustomPaint(
                size: Size(chartWidth, chartHeight),
                painter: _FinancialBarChartPainter(
                  slices: slices,
                  axisMax: axisMax,
                  selectedIndex: selectedIndex,
                  progress: progress,
                  isBangla: isBangla,
                  leftGutter: leftGutter,
                  rightPad: rightPad,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFinancialLegendCard({
    required _FinancialSlice slice,
    required double share,
    required bool isSelected,
    required bool isDimmed,
    required bool isBangla,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: isDimmed ? 0.56 : 1.0,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? slice.color.withValues(alpha: 0.14)
                : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? slice.color.withValues(alpha: 0.65)
                  : Colors.white.withValues(alpha: 0.09),
              width: isSelected ? 1.4 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: slice.color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(slice.icon, size: 16, color: slice.color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          slice.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                        Text(
                          slice.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 10.5,
                            color: Colors.white.withValues(alpha: 0.52),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _formatFullTaka(slice.value, isBangla),
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        _formatPercent(share, isBangla),
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: slice.color,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 9),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 5,
                  child: Stack(
                    children: [
                      Container(color: Colors.white.withValues(alpha: 0.08)),
                      FractionallySizedBox(
                        widthFactor: share.clamp(0.0, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [slice.deepColor, slice.color],
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooterMetric({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 7),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$label: ',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.65),
                  ),
                ),
                TextSpan(
                  text: value,
                  style: GoogleFonts.outfit(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: content,
      ),
    );
  }
}

class _FinancialDonutPainter extends CustomPainter {
  final List<_FinancialSlice> slices;
  final double total;
  final int? selectedIndex;
  final double progress;

  const _FinancialDonutPainter({
    required this.slices,
    required this.total,
    required this.selectedIndex,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseStroke = 21.0;
    final radius = (math.min(size.width, size.height) / 2) - 16;

    // Outer subtle track
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = baseStroke
      ..color = Colors.white.withValues(alpha: 0.08);
    canvas.drawCircle(center, radius, trackPaint);

    // Subtle inner decorative hairline
    final innerHairline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = Colors.white.withValues(alpha: 0.09);
    canvas.drawCircle(center, radius - (baseStroke / 2) - 7, innerHairline);

    if (total <= 0) return;

    final nonZeroCount = slices.where((s) => s.value > 0).length;
    final gapRadians = nonZeroCount > 1 ? 0.055 : 0.0;
    double startAngle = -math.pi / 2;

    for (int i = 0; i < slices.length; i++) {
      final slice = slices[i];
      if (slice.value <= 0) continue;

      final fullSweep = (slice.value / total) * 2 * math.pi * progress;
      final drawSweep = math.max(0.015, fullSweep - gapRadians);
      final isSelected = selectedIndex == i;
      final isDimmed = selectedIndex != null && !isSelected;

      final strokeWidth = isSelected ? baseStroke + 5.0 : baseStroke;
      final arcRadius = isSelected ? radius + 2.0 : radius;
      final rect = Rect.fromCircle(center: center, radius: arcRadius);

      final capPadding = strokeWidth / (2 * arcRadius);
      final useRoundCap = drawSweep > (capPadding * 2.4);
      final effectiveStart =
          useRoundCap ? startAngle + capPadding : startAngle;
      final effectiveSweep =
          useRoundCap ? math.max(0.01, drawSweep - capPadding * 2) : drawSweep;

      // Glow layer for selected arc
      if (isSelected) {
        final glowPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth + 6
          ..strokeCap = useRoundCap ? StrokeCap.round : StrokeCap.butt
          ..color = slice.color.withValues(alpha: 0.28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
        canvas.drawArc(rect, effectiveStart, effectiveSweep, false, glowPaint);
      }

      final gradientColors = isDimmed
          ? [
              slice.deepColor.withValues(alpha: 0.36),
              slice.color.withValues(alpha: 0.36),
            ]
          : [slice.deepColor, slice.color];

      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = useRoundCap ? StrokeCap.round : StrokeCap.butt
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ).createShader(rect);

      canvas.drawArc(rect, effectiveStart, effectiveSweep, false, arcPaint);
      startAngle += fullSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _FinancialDonutPainter oldDelegate) {
    return oldDelegate.total != total ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.progress != progress ||
        oldDelegate.slices != slices;
  }
}

class _FinancialBarChartPainter extends CustomPainter {
  final List<_FinancialSlice> slices;
  final double axisMax;
  final int? selectedIndex;
  final double progress;
  final bool isBangla;
  final double leftGutter;
  final double rightPad;

  const _FinancialBarChartPainter({
    required this.slices,
    required this.axisMax,
    required this.selectedIndex,
    required this.progress,
    required this.isBangla,
    required this.leftGutter,
    required this.rightPad,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double topPad = 24;
    const double bottomPad = 28;
    final plotLeft = leftGutter;
    final plotRight = size.width - rightPad;
    final plotTop = topPad;
    final plotBottom = size.height - bottomPad;
    final plotWidth = plotRight - plotLeft;
    final plotHeight = plotBottom - plotTop;
    if (plotWidth <= 0 || plotHeight <= 0) return;

    // Horizontal dashed gridlines & Y-axis labels
    const int gridSteps = 3;
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..strokeWidth = 1;

    for (int step = 0; step <= gridSteps; step++) {
      final frac = step / gridSteps;
      final y = plotBottom - (plotHeight * frac);

      if (step == 0) {
        final basePaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.18)
          ..strokeWidth = 1.1;
        canvas.drawLine(Offset(plotLeft, y), Offset(plotRight, y), basePaint);
      } else {
        _drawDashedLine(
          canvas,
          Offset(plotLeft, y),
          Offset(plotRight, y),
          gridPaint,
        );
      }

      final tickVal = axisMax * frac;
      final tickText = _formatCompactTaka(tickVal, isBangla);
      final tp = TextPainter(
        text: TextSpan(
          text: tickText,
          style: GoogleFonts.outfit(
            fontSize: 9.5,
            color: Colors.white.withValues(alpha: 0.5),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: leftGutter - 6);
      tp.paint(canvas, Offset(plotLeft - tp.width - 6, y - tp.height / 2));
    }

    // Bars
    final slotWidth = plotWidth / slices.length;
    final barWidth = (slotWidth * 0.46).clamp(18.0, 42.0);

    for (int i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final isSelected = selectedIndex == i;
      final isDimmed = selectedIndex != null && !isSelected;

      final centerX = plotLeft + (slotWidth * i) + (slotWidth / 2);
      final ratio = axisMax > 0 ? (slice.value / axisMax).clamp(0.0, 1.0) : 0.0;
      final targetHeight = slice.value > 0
          ? math.max(8.0, plotHeight * ratio)
          : 3.0;
      final barHeight = targetHeight * progress;

      final barRect = Rect.fromLTWH(
        centerX - barWidth / 2,
        plotBottom - barHeight,
        barWidth,
        barHeight,
      );
      final rrect = RRect.fromRectAndCorners(
        barRect,
        topLeft: const Radius.circular(8),
        topRight: const Radius.circular(8),
      );

      if (isSelected) {
        final glowPaint = Paint()
          ..color = slice.color.withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
        canvas.drawRRect(rrect, glowPaint);
      }

      final barPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: isDimmed
              ? [
                  slice.deepColor.withValues(alpha: 0.32),
                  slice.color.withValues(alpha: 0.38),
                ]
              : [slice.deepColor, slice.color],
        ).createShader(barRect);
      canvas.drawRRect(rrect, barPaint);

      // Top luminous highlight rim
      if (barHeight >= 6) {
        final rimPaint = Paint()
          ..color = Colors.white.withValues(alpha: isDimmed ? 0.12 : 0.35)
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(barRect.left + 4, barRect.top + 1.5),
          Offset(barRect.right - 4, barRect.top + 1.5),
          rimPaint,
        );
      }

      // Value label above bar
      final valText = _formatCompactTaka(slice.value, isBangla);
      final valPainter = TextPainter(
        text: TextSpan(
          text: valText,
          style: GoogleFonts.outfit(
            fontSize: 10,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            color: isSelected
                ? slice.color
                : Colors.white.withValues(alpha: isDimmed ? 0.4 : 0.85),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotWidth + 8);
      valPainter.paint(
        canvas,
        Offset(
          centerX - valPainter.width / 2,
          math.max(2, barRect.top - valPainter.height - 4),
        ),
      );

      // X-axis label
      final labelPainter = TextPainter(
        text: TextSpan(
          text: slice.shortLabel,
          style: GoogleFonts.outfit(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? Colors.white
                : Colors.white.withValues(alpha: isDimmed ? 0.4 : 0.72),
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotWidth - 4);
      labelPainter.paint(
        canvas,
        Offset(centerX - labelPainter.width / 2, plotBottom + 8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FinancialBarChartPainter oldDelegate) {
    return oldDelegate.axisMax != axisMax ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.progress != progress ||
        oldDelegate.slices != slices;
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// 2. KEY PERFORMANCE INDICATORS ANALYTICS PANEL (Bar Chart + Multi-Ring Gauges)
// ═══════════════════════════════════════════════════════════════════════════════

class _KpiBarItem {
  final String label;
  final String fullTitle;
  final int value;
  final String insight;
  final Color color;
  final Color lightColor;
  final IconData icon;
  final int targetTab;

  const _KpiBarItem({
    required this.label,
    required this.fullTitle,
    required this.value,
    required this.insight,
    required this.color,
    required this.lightColor,
    required this.icon,
    required this.targetTab,
  });
}

class _KpiRingMetric {
  final String label;
  final String detail;
  final double ratio;
  final Color color;

  const _KpiRingMetric({
    required this.label,
    required this.detail,
    required this.ratio,
    required this.color,
  });
}

class KpiAnalyticsPanel extends StatefulWidget {
  final int totalUsers;
  final int totalFarmers;
  final int totalBuyers;
  final int activeProducts;
  final int activeOrders;
  final int pendingKyc;
  final double activeEscrow;
  final double combinedPool;
  final bool isBangla;
  final ValueChanged<int>? onNavigateToTab;

  const KpiAnalyticsPanel({
    super.key,
    required this.totalUsers,
    required this.totalFarmers,
    required this.totalBuyers,
    required this.activeProducts,
    required this.activeOrders,
    required this.pendingKyc,
    required this.activeEscrow,
    required this.combinedPool,
    required this.isBangla,
    this.onNavigateToTab,
  });

  @override
  State<KpiAnalyticsPanel> createState() => _KpiAnalyticsPanelState();
}

class _KpiAnalyticsPanelState extends State<KpiAnalyticsPanel> {
  static const Color _inkDark = Color(0xFF0F172A);
  static const Color _inkMuted = Color(0xFF64748B);
  static const Color _borderSubtle = Color(0xFFE2E8F0);
  static const Color _bgSurface = Color(0xFFF8FAFC);

  int _selectedBarIndex = 0;
  bool _useBalancedScale = false;
  int? _selectedRingIndex;

  @override
  Widget build(BuildContext context) {
    final isBangla = widget.isBangla;
    final users = widget.totalUsers;
    final farmers = widget.totalFarmers;
    final buyers = widget.totalBuyers;
    final products = widget.activeProducts;
    final orders = widget.activeOrders;
    final pendingKyc = widget.pendingKyc;

    final farmerShare = users > 0 ? (farmers / users).clamp(0.0, 1.0) : 0.0;
    final buyerShare = users > 0 ? (buyers / users).clamp(0.0, 1.0) : 0.0;
    final kycClearance = users > 0
        ? ((users - pendingKyc) / users).clamp(0.0, 1.0)
        : (pendingKyc == 0 ? 1.0 : 0.0);
    final escrowRatio = widget.combinedPool > 0
        ? (widget.activeEscrow / widget.combinedPool).clamp(0.0, 1.0)
        : 0.0;
    final listingsPerFarmer = farmers > 0 ? products / farmers : 0.0;
    final farmerBuyerRatio = buyers > 0 ? farmers / buyers : farmers.toDouble();

    final barItems = [
      _KpiBarItem(
        label: isBangla ? 'ব্যবহারকারী' : 'Users',
        fullTitle: isBangla ? 'মোট ব্যবহারকারী' : 'Total Users',
        value: users,
        insight: isBangla
            ? 'প্ল্যাটফর্মে নিবন্ধিত মোট অ্যাকাউন্ট'
            : 'Total registered marketplace accounts',
        color: const Color(0xFF4F46E5),
        lightColor: const Color(0xFF818CF8),
        icon: Icons.people_alt_rounded,
        targetTab: 1,
      ),
      _KpiBarItem(
        label: isBangla ? 'কৃষক' : 'Farmers',
        fullTitle: isBangla ? 'নিবন্ধিত কৃষক' : 'Total Farmers',
        value: farmers,
        insight: isBangla
            ? 'মোট ব্যবহারকারীর ${_formatPercent(farmerShare, true)}'
            : '${_formatPercent(farmerShare, false)} of total user base',
        color: const Color(0xFF16A34A),
        lightColor: const Color(0xFF4ADE80),
        icon: Icons.agriculture_rounded,
        targetTab: 1,
      ),
      _KpiBarItem(
        label: isBangla ? 'ক্রেতা' : 'Buyers',
        fullTitle: isBangla ? 'নিবন্ধিত ক্রেতা' : 'Total Buyers',
        value: buyers,
        insight: isBangla
            ? 'মোট ব্যবহারকারীর ${_formatPercent(buyerShare, true)}'
            : '${_formatPercent(buyerShare, false)} of total user base',
        color: const Color(0xFF0284C7),
        lightColor: const Color(0xFF38BDF8),
        icon: Icons.storefront_rounded,
        targetTab: 1,
      ),
      _KpiBarItem(
        label: isBangla ? 'পণ্য' : 'Products',
        fullTitle: isBangla ? 'সক্রিয় পণ্য' : 'Active Products',
        value: products,
        insight: isBangla
            ? 'প্রতি কৃষকে গড়ে ${BanglaTextRenderer.toBanglaNumber(listingsPerFarmer.toStringAsFixed(1))}টি পণ্য'
            : '${listingsPerFarmer.toStringAsFixed(1)} avg listings per farmer',
        color: const Color(0xFFD97706),
        lightColor: const Color(0xFFFBBF24),
        icon: Icons.inventory_2_rounded,
        targetTab: 3,
      ),
      _KpiBarItem(
        label: isBangla ? 'অর্ডার' : 'Orders',
        fullTitle: isBangla ? 'সক্রিয় অর্ডার' : 'Active Orders',
        value: orders,
        insight: products > 0
            ? (isBangla
                  ? 'সক্রিয় পণ্যের ${_formatPercent((orders / products).clamp(0.0, 1.0), true)} সমপরিমাণ'
                  : '${_formatPercent((orders / products).clamp(0.0, 1.0), false)} order-to-listing rate')
            : (isBangla ? 'ডেলিভারি প্রক্রিয়াধীন' : 'In active fulfillment'),
        color: const Color(0xFF0D9488),
        lightColor: const Color(0xFF2DD4BF),
        icon: Icons.local_shipping_rounded,
        targetTab: 2,
      ),
      _KpiBarItem(
        label: isBangla ? 'কেওয়াইসি' : 'KYC Queue',
        fullTitle: isBangla ? 'অপেক্ষমাণ কেওয়াইসি' : 'Pending KYC',
        value: pendingKyc,
        insight: pendingKyc == 0
            ? (isBangla
                  ? 'সব যাচাইকরণ সম্পন্ন হয়েছে'
                  : '100% queue clear — no pending reviews')
            : (isBangla
                  ? 'যাচাইকরণ সম্পন্ন: ${_formatPercent(kycClearance, true)}'
                  : '${_formatPercent(kycClearance, false)} verification clearance'),
        color: pendingKyc > 0
            ? const Color(0xFFE11D48)
            : const Color(0xFF059669),
        lightColor: pendingKyc > 0
            ? const Color(0xFFFB7185)
            : const Color(0xFF34D399),
        icon: Icons.verified_user_rounded,
        targetTab: 1,
      ),
    ];

    final ringMetrics = [
      _KpiRingMetric(
        label: isBangla ? 'কৃষক অংশীদারিত্ব' : 'Farmer Network',
        detail: '${_formatCount(farmers, isBangla)} / ${_formatCount(users, isBangla)}',
        ratio: farmerShare,
        color: const Color(0xFF16A34A),
      ),
      _KpiRingMetric(
        label: isBangla ? 'ক্রেতা অংশীদারিত্ব' : 'Buyer Network',
        detail: '${_formatCount(buyers, isBangla)} / ${_formatCount(users, isBangla)}',
        ratio: buyerShare,
        color: const Color(0xFF0284C7),
      ),
      _KpiRingMetric(
        label: isBangla ? 'কেওয়াইসি সম্পন্ন' : 'KYC Clearance',
        detail: pendingKyc == 0
            ? (isBangla ? 'কোনো বকেয়া নেই' : '0 pending')
            : (isBangla
                  ? '${_formatCount(pendingKyc, true)}টি বাকি'
                  : '$pendingKyc pending'),
        ratio: kycClearance,
        color: pendingKyc > 0
            ? const Color(0xFF7C3AED)
            : const Color(0xFF059669),
      ),
    ];

    final barChartCard = _buildOperationalBarCard(
      items: barItems,
      isBangla: isBangla,
    );

    final radialRatioCard = _buildRadialRatiosCard(
      rings: ringMetrics,
      farmerBuyerRatio: farmerBuyerRatio,
      listingsPerFarmer: listingsPerFarmer,
      escrowRatio: escrowRatio,
      isBangla: isBangla,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 860) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: barChartCard),
              const SizedBox(width: 16),
              Expanded(flex: 5, child: radialRatioCard),
            ],
          );
        }
        return Column(
          children: [
            barChartCard,
            const SizedBox(height: 16),
            radialRatioCard,
          ],
        );
      },
    );
  }

  Widget _buildOperationalBarCard({
    required List<_KpiBarItem> items,
    required bool isBangla,
  }) {
    final activeIndex = _selectedBarIndex.clamp(0, items.length - 1);
    final selected = items[activeIndex];
    final maxRaw = items.fold<int>(0, (m, e) => e.value > m ? e.value : m);
    final axisMax = _niceAxisMax(maxRaw.toDouble());

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderSubtle),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4F46E5).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.bar_chart_rounded,
                      size: 18,
                      color: Color(0xFF4F46E5),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isBangla
                              ? 'কেপিআই তুলনামূলক চার্ট'
                              : 'KPI Operations Overview',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: _inkDark,
                          ),
                        ),
                        Text(
                          isBangla
                              ? 'বিস্তারিত দেখতে যেকোনো বারে ট্যাপ করুন'
                              : 'Tap any bar to inspect & open module',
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
                ],
              ),
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildLightToggleChip(
                      label: isBangla ? 'সরল' : 'Linear',
                      selected: !_useBalancedScale,
                      onTap: () => setState(() => _useBalancedScale = false),
                    ),
                    _buildLightToggleChip(
                      label: isBangla ? 'সুষম' : 'Balanced',
                      selected: _useBalancedScale,
                      onTap: () => setState(() => _useBalancedScale = true),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Active KPI Callout Strip
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            decoration: BoxDecoration(
              color: selected.color.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected.color.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: selected.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(selected.icon, size: 17, color: selected.color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              selected.fullTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _inkDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _formatCount(selected.value, isBangla),
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: selected.color,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Text(
                        selected.insight,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: _inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onNavigateToTab != null) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => widget.onNavigateToTab!(selected.targetTab),
                    style: TextButton.styleFrom(
                      foregroundColor: selected.color,
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(
                          color: selected.color.withValues(alpha: 0.28),
                        ),
                      ),
                    ),
                    child: Text(
                      isBangla ? 'দেখুন →' : 'Open →',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Interactive Custom-Painted Column Chart
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, progress, _) {
              return LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  const double height = 192;
                  const double leftGutter = 38;
                  const double rightPad = 6;

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) {
                      final plotWidth = width - leftGutter - rightPad;
                      if (plotWidth <= 0) return;
                      final relX = details.localPosition.dx - leftGutter;
                      if (relX < 0 || relX > plotWidth) return;
                      final slot = plotWidth / items.length;
                      final idx = (relX / slot)
                          .floor()
                          .clamp(0, items.length - 1);
                      setState(() => _selectedBarIndex = idx);
                    },
                    child: CustomPaint(
                      size: Size(width, height),
                      painter: _KpiBarChartPainter(
                        items: items,
                        axisMax: axisMax,
                        selectedIndex: activeIndex,
                        useBalancedScale: _useBalancedScale,
                        progress: progress,
                        isBangla: isBangla,
                        leftGutter: leftGutter,
                        rightPad: rightPad,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRadialRatiosCard({
    required List<_KpiRingMetric> rings,
    required double farmerBuyerRatio,
    required double listingsPerFarmer,
    required double escrowRatio,
    required bool isBangla,
  }) {
    final activeRing =
        _selectedRingIndex != null ? rings[_selectedRingIndex!] : rings.last;
    final centerTitle = _selectedRingIndex != null
        ? activeRing.label
        : (isBangla ? 'কেওয়াইসি সম্পন্ন' : 'KYC CLEARANCE');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderSubtle),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.donut_large_rounded,
                  size: 18,
                  color: Color(0xFF16A34A),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBangla
                          ? 'প্ল্যাটফর্ম অনুপাত ও দক্ষতা'
                          : 'Platform Ratios & Health',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: _inkDark,
                      ),
                    ),
                    Text(
                      isBangla
                          ? 'নেটওয়ার্ক ভারসাম্য ও যাচাইকরণ হার'
                          : 'Network mix & verification efficiency',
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
            ],
          ),

          const SizedBox(height: 16),

          // Radial Multi-Ring Chart + Interactive Legend
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 350;

              final ringChart = TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (context, progress, _) {
                  return SizedBox(
                    width: 158,
                    height: 158,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(158, 158),
                          painter: _KpiRadialRingsPainter(
                            rings: rings,
                            selectedIndex: _selectedRingIndex,
                            progress: progress,
                          ),
                        ),
                        SizedBox(
                          width: 72,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _formatPercent(
                                    activeRing.ratio,
                                    isBangla,
                                    decimals: 0,
                                  ),
                                  style: GoogleFonts.outfit(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    color: activeRing.color,
                                    letterSpacing: -0.5,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              Text(
                                centerTitle,
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: _inkMuted,
                                  height: 1.15,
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

              final legendColumn = Column(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(rings.length, (i) {
                  final ring = rings[i];
                  final isSelected = _selectedRingIndex == i;
                  return Padding(
                    padding: EdgeInsets.only(bottom: i < rings.length - 1 ? 8 : 0),
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _selectedRingIndex =
                              _selectedRingIndex == i ? null : i;
                        });
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? ring.color.withValues(alpha: 0.09)
                              : _bgSurface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? ring.color.withValues(alpha: 0.45)
                                : _borderSubtle,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: ring.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ring.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _inkDark,
                                    ),
                                  ),
                                  Text(
                                    ring.detail,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      fontSize: 10.5,
                                      color: _inkMuted,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              _formatPercent(ring.ratio, isBangla),
                              style: GoogleFonts.outfit(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: ring.color,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              );

              if (compact) {
                return Column(
                  children: [
                    Center(child: ringChart),
                    const SizedBox(height: 14),
                    legendColumn,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ringChart,
                  const SizedBox(width: 16),
                  Expanded(child: legendColumn),
                ],
              );
            },
          ),

          const SizedBox(height: 16),

          // Derived Operational Ratio Benchmarks
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _bgSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderSubtle),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildRatioCell(
                    label: isBangla ? 'কৃষক : ক্রেতা' : 'Farmer : Buyer',
                    value: isBangla
                        ? '${BanglaTextRenderer.toBanglaNumber(farmerBuyerRatio.toStringAsFixed(1))} : ১'
                        : '${farmerBuyerRatio.toStringAsFixed(1)} : 1',
                  ),
                ),
                Container(width: 1, height: 28, color: _borderSubtle),
                Expanded(
                  child: _buildRatioCell(
                    label: isBangla ? 'পণ্য / কৃষক' : 'Items / Farmer',
                    value: isBangla
                        ? BanglaTextRenderer.toBanglaNumber(
                            listingsPerFarmer.toStringAsFixed(1),
                          )
                        : listingsPerFarmer.toStringAsFixed(1),
                  ),
                ),
                Container(width: 1, height: 28, color: _borderSubtle),
                Expanded(
                  child: _buildRatioCell(
                    label: isBangla ? 'এসক্রো শেয়ার' : 'Escrow Share',
                    value: _formatPercent(escrowRatio, isBangla, decimals: 0),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRatioCell({required String label, required String value}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: _inkDark,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            fontSize: 10.5,
            color: _inkMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildLightToggleChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : const [],
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? const Color(0xFF0F172A) : _inkMuted,
          ),
        ),
      ),
    );
  }
}

class _KpiBarChartPainter extends CustomPainter {
  final List<_KpiBarItem> items;
  final double axisMax;
  final int selectedIndex;
  final bool useBalancedScale;
  final double progress;
  final bool isBangla;
  final double leftGutter;
  final double rightPad;

  const _KpiBarChartPainter({
    required this.items,
    required this.axisMax,
    required this.selectedIndex,
    required this.useBalancedScale,
    required this.progress,
    required this.isBangla,
    required this.leftGutter,
    required this.rightPad,
  });

  double _normalize(double val) {
    if (axisMax <= 0 || val <= 0) return 0;
    final linear = (val / axisMax).clamp(0.0, 1.0);
    return useBalancedScale ? math.sqrt(linear) : linear;
  }

  @override
  void paint(Canvas canvas, Size size) {
    const double topPad = 24;
    const double bottomPad = 32;
    final plotLeft = leftGutter;
    final plotRight = size.width - rightPad;
    final plotTop = topPad;
    final plotBottom = size.height - bottomPad;
    final plotWidth = plotRight - plotLeft;
    final plotHeight = plotBottom - plotTop;
    if (plotWidth <= 0 || plotHeight <= 0) return;

    // Gridlines
    const int steps = 3;
    final gridPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 1;

    for (int s = 0; s <= steps; s++) {
      final frac = s / steps;
      final y = plotBottom - (plotHeight * frac);
      if (s == 0) {
        final basePaint = Paint()
          ..color = const Color(0xFFCBD5E1)
          ..strokeWidth = 1.2;
        canvas.drawLine(Offset(plotLeft, y), Offset(plotRight, y), basePaint);
      } else {
        _drawDashedLine(
          canvas,
          Offset(plotLeft, y),
          Offset(plotRight, y),
          gridPaint,
        );
      }

      final tickVal = useBalancedScale
          ? (frac * frac * axisMax)
          : (frac * axisMax);
      final tickText = _formatCompactCount(tickVal, isBangla);
      final tp = TextPainter(
        text: TextSpan(
          text: tickText,
          style: GoogleFonts.outfit(
            fontSize: 9.5,
            color: const Color(0xFF94A3B8),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: leftGutter - 6);
      tp.paint(canvas, Offset(plotLeft - tp.width - 6, y - tp.height / 2));
    }

    // Columns
    final slotWidth = plotWidth / items.length;
    final barWidth = (slotWidth * 0.48).clamp(16.0, 36.0);

    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      final isSelected = i == selectedIndex;
      final centerX = plotLeft + (slotWidth * i) + (slotWidth / 2);

      // Subtle column backdrop on selected item
      if (isSelected) {
        final colBg = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            centerX - (slotWidth * 0.42),
            plotTop - 4,
            slotWidth * 0.84,
            plotHeight + 4,
          ),
          const Radius.circular(10),
        );
        canvas.drawRRect(
          colBg,
          Paint()..color = item.color.withValues(alpha: 0.06),
        );
      }

      final normalized = _normalize(item.value.toDouble());
      final targetHeight = item.value > 0
          ? math.max(9.0, plotHeight * normalized)
          : 3.0;
      final barHeight = targetHeight * progress;

      final barRect = Rect.fromLTWH(
        centerX - barWidth / 2,
        plotBottom - barHeight,
        barWidth,
        barHeight,
      );
      final rrect = RRect.fromRectAndCorners(
        barRect,
        topLeft: const Radius.circular(7),
        topRight: const Radius.circular(7),
      );

      final barPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: isSelected
              ? [item.color, item.lightColor]
              : [
                  item.color.withValues(alpha: 0.48),
                  item.lightColor.withValues(alpha: 0.62),
                ],
        ).createShader(barRect);
      canvas.drawRRect(rrect, barPaint);

      // Value above bar
      final valLabel = _formatCompactCount(item.value.toDouble(), isBangla);
      final vp = TextPainter(
        text: TextSpan(
          text: valLabel,
          style: GoogleFonts.outfit(
            fontSize: 10,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            color: isSelected ? item.color : const Color(0xFF64748B),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotWidth + 6);
      vp.paint(
        canvas,
        Offset(
          centerX - vp.width / 2,
          math.max(2, barRect.top - vp.height - 4),
        ),
      );

      // X-axis label
      final lp = TextPainter(
        text: TextSpan(
          text: item.label,
          style: GoogleFonts.outfit(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? const Color(0xFF0F172A)
                : const Color(0xFF64748B),
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotWidth - 2);
      lp.paint(canvas, Offset(centerX - lp.width / 2, plotBottom + 8));

      // Active dot under selected label
      if (isSelected) {
        canvas.drawCircle(
          Offset(centerX, plotBottom + 26),
          2.6,
          Paint()..color = item.color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _KpiBarChartPainter oldDelegate) {
    return oldDelegate.axisMax != axisMax ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.useBalancedScale != useBalancedScale ||
        oldDelegate.progress != progress ||
        oldDelegate.items != items;
  }
}

class _KpiRadialRingsPainter extends CustomPainter {
  final List<_KpiRingMetric> rings;
  final int? selectedIndex;
  final double progress;

  const _KpiRadialRingsPainter({
    required this.rings,
    required this.selectedIndex,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = (math.min(size.width, size.height) / 2) - 8;
    const double strokeWidth = 10.5;
    const double ringGap = 5.5;

    for (int i = 0; i < rings.length; i++) {
      final ring = rings[i];
      final radius = maxRadius - i * (strokeWidth + ringGap);
      if (radius <= 12) continue;

      final isSelected = selectedIndex == i;
      final isDimmed = selectedIndex != null && !isSelected;

      // Track circle
      final trackPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? strokeWidth + 1.5 : strokeWidth
        ..color = ring.color.withValues(alpha: isDimmed ? 0.08 : 0.13);
      canvas.drawCircle(center, radius, trackPaint);

      final sweep = (ring.ratio.clamp(0.0, 1.0) * 2 * math.pi) * progress;
      if (sweep <= 0.005) continue;

      final rect = Rect.fromCircle(center: center, radius: radius);
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? strokeWidth + 1.5 : strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = ring.color.withValues(alpha: isDimmed ? 0.35 : 1.0);

      canvas.drawArc(rect, -math.pi / 2, sweep, false, arcPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _KpiRadialRingsPainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.progress != progress ||
        oldDelegate.rings != rings;
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// 3. MICRO VISUALIZATIONS FOR INDIVIDUAL KPI METRIC CARDS
// ═══════════════════════════════════════════════════════════════════════════════

/// Compact circular progress ring displayed inside KPI metric cards.
class MiniRingGauge extends StatelessWidget {
  final double ratio;
  final Color color;
  final Color trackColor;
  final String centerLabel;
  final double size;

  const MiniRingGauge({
    super.key,
    required this.ratio,
    required this.color,
    required this.trackColor,
    required this.centerLabel,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: ratio.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, animatedRatio, _) {
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size(size, size),
                painter: _MiniRingPainter(
                  ratio: animatedRatio,
                  color: color,
                  trackColor: trackColor,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    centerLabel,
                    style: GoogleFonts.outfit(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MiniRingPainter extends CustomPainter {
  final double ratio;
  final Color color;
  final Color trackColor;

  const _MiniRingPainter({
    required this.ratio,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 4.2;
    final radius = (math.min(size.width, size.height) - stroke) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = trackColor,
    );

    if (ratio > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        ratio.clamp(0.0, 1.0) * 2 * math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiniRingPainter oldDelegate) {
    return oldDelegate.ratio != ratio ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor;
  }
}

/// Compact multi-segment or single-fill horizontal bar for KPI cards.
class MiniSegmentedBar extends StatelessWidget {
  final List<MiniBarSegment> segments;
  final Color trackColor;
  final double height;

  const MiniSegmentedBar({
    super.key,
    required this.segments,
    this.trackColor = const Color(0xFFF1F5F9),
    this.height = 5.5,
  });

  @override
  Widget build(BuildContext context) {
    final totalFraction = segments.fold<double>(
      0.0,
      (sum, seg) => sum + seg.fraction.clamp(0.0, 1.0),
    );
    final remainder = (1.0 - totalFraction).clamp(0.0, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: trackColor,
        child: Row(
          children: [
            ...segments.where((s) => s.fraction > 0).map(
              (seg) => Expanded(
                flex: (seg.fraction.clamp(0.0, 1.0) * 1000).round().clamp(1, 1000),
                child: Container(color: seg.color),
              ),
            ),
            if (remainder > 0.005)
              Expanded(
                flex: (remainder * 1000).round().clamp(1, 1000),
                child: const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }
}

class MiniBarSegment {
  final double fraction;
  final Color color;

  const MiniBarSegment({required this.fraction, required this.color});
}

// ─── Canvas Drawing Utility ───────────────────────────────────────────────────

void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
  const double dashWidth = 4.0;
  const double dashSpace = 4.0;
  final totalWidth = (end - start).distance;
  if (totalWidth <= 0) return;

  final dir = (end - start) / totalWidth;
  double drawn = 0;
  while (drawn < totalWidth) {
    final segEnd = math.min(drawn + dashWidth, totalWidth);
    canvas.drawLine(start + dir * drawn, start + dir * segEnd, paint);
    drawn += dashWidth + dashSpace;
  }
}
