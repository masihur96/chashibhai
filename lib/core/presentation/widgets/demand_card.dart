import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/models/models.dart';
import '../../theme/app_colors.dart';
import './product_image_view.dart';

class DemandCard extends StatefulWidget {
  final DemandPost demand;
  final NumberFormat currencyFormat;
  final VoidCallback onTap;
  final VoidCallback? onOfferTap;
  final EdgeInsetsGeometry? margin;
  final bool compact;

  const DemandCard({
    super.key,
    required this.demand,
    required this.currencyFormat,
    required this.onTap,
    this.onOfferTap,
    this.margin,
    this.compact = false,
  });

  @override
  State<DemandCard> createState() => _DemandCardState();
}

class _DemandCardState extends State<DemandCard> {
  bool _isHovered = false;
  bool _isPressed = false;

  void _showImagePreview(BuildContext context) {
    final demand = widget.demand;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogCtx) => Dialog(
        backgroundColor: Colors.black,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.78,
            maxWidth: 560,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        demand.productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close preview',
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4.0,
                  child: ProductImageView(
                    imageUrl: demand.imageUrl,
                    width: double.infinity,
                    height: 320,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final demand = widget.demand;
    final currencyFormat = widget.currencyFormat;
    final qtyFormatted = NumberFormat('#,##0.##').format(demand.quantity);
    final totalBudget = demand.callingPrice * demand.quantity;

    final statusMeta = _resolveStatusMeta(demand.status);
    final tradeMeta = _resolveTradeMeta(demand.tradeType);
    final expiryMeta = _resolveExpiryMeta(demand);
    final highlighted = _isHovered || _isPressed;

    return Semantics(
      label:
          'Demand: ${demand.productName}, $qtyFormatted KG at ${currencyFormat.format(demand.callingPrice)} per KG',
      button: true,
      onTapHint: 'View demand details',
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: AnimatedScale(
          scale: _isPressed ? 0.99 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: widget.margin ?? const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: highlighted
                    ? AppColors.primary.withValues(alpha: 0.55)
                    : Colors.grey.shade200,
                width: highlighted ? 1.5 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: highlighted
                      ? AppColors.primary.withValues(alpha: 0.12)
                      : Colors.black.withValues(alpha: 0.05),
                  blurRadius: highlighted ? 18 : 10,
                  offset: Offset(0, highlighted ? 6 : 3),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: widget.onTap,
                onHighlightChanged: (v) {
                  if (_isPressed != v) setState(() => _isPressed = v);
                },
                splashColor: AppColors.primary.withValues(alpha: 0.08),
                highlightColor: AppColors.primary.withValues(alpha: 0.04),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Hero Product Image Banner ────────────────────────────
                    _buildHeroImage(
                      context,
                      demand: demand,
                      qtyFormatted: qtyFormatted,
                      statusMeta: statusMeta,
                      tradeMeta: tradeMeta,
                      imageHeight: widget.compact ? 152 : 168,
                    ),

                    // ── Structured Information Body ──────────────────────────
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        widget.compact ? 12 : 14,
                        16,
                        widget.compact ? 12 : 14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Product Title + Urgency Countdown
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  demand.productName,
                                  style: GoogleFonts.outfit(
                                    fontSize: widget.compact ? 16.5 : 18,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                    height: 1.2,
                                  ),
                                  maxLines: widget.compact ? 1 : 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 10),
                              _ExpiryPill(meta: expiryMeta),
                            ],
                          ),
                          SizedBox(height: widget.compact ? 8 : 10),
                          if ((demand.grade != null &&
                                  demand.grade!.trim().isNotEmpty) ||
                              (demand.gradeDescription != null &&
                                  demand.gradeDescription!
                                      .trim()
                                      .isNotEmpty)) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (demand.grade != null &&
                                    demand.grade!.trim().isNotEmpty) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE8F5E9),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: AppColors.primary.withValues(
                                          alpha: 0.25,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      'Grade ${demand.grade!.trim()}',
                                      style: GoogleFonts.outfit(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryDark,
                                      ),
                                    ),
                                  ),
                                  if (demand.gradeDescription != null &&
                                      demand.gradeDescription!
                                          .trim()
                                          .isNotEmpty)
                                    const SizedBox(width: 8),
                                ],
                                if (demand.gradeDescription != null &&
                                    demand.gradeDescription!.trim().isNotEmpty)
                                  Expanded(
                                    child: Text(
                                      demand.gradeDescription!.trim(),
                                      maxLines: widget.compact ? 1 : 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            SizedBox(height: widget.compact ? 8 : 10),
                          ],

                          // Buyer & Delivery Location Row
                          if (widget.compact)
                            Row(
                              children: [
                                if (demand.buyerName != null &&
                                    demand.buyerName!.trim().isNotEmpty) ...[
                                  CircleAvatar(
                                    radius: 10,
                                    backgroundColor: AppColors.primary
                                        .withValues(alpha: 0.12),
                                    child: Text(
                                      demand.buyerName!
                                          .trim()[0]
                                          .toUpperCase(),
                                      style: GoogleFonts.outfit(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primaryDark,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      demand.buyerName!.trim(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey.shade800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    demand.deliveryLocation,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else
                            Wrap(
                              spacing: 14,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (demand.buyerName != null &&
                                    demand.buyerName!.trim().isNotEmpty)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(
                                        radius: 10,
                                        backgroundColor: AppColors.primary
                                            .withValues(alpha: 0.12),
                                        child: Text(
                                          demand.buyerName!
                                              .trim()[0]
                                              .toUpperCase(),
                                          style: GoogleFonts.outfit(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primaryDark,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 160,
                                        ),
                                        child: Text(
                                          demand.buyerName!.trim(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.outfit(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.grey.shade800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.location_on_outlined,
                                      size: 15,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 4),
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 200,
                                      ),
                                      child: Text(
                                        demand.deliveryLocation,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.outfit(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          SizedBox(height: widget.compact ? 10 : 12),

                          // Highlighted Price / Total / Expiry Strip
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF6FAF6),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.primary.withValues(
                                  alpha: 0.14,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _MetricColumn(
                                    label: 'Calling Price',
                                    value:
                                        '${currencyFormat.format(demand.callingPrice)}/KG',
                                    valueColor: AppColors.primaryDark,
                                  ),
                                ),
                                _verticalDivider(),
                                Expanded(
                                  child: _MetricColumn(
                                    label: 'Est. Total',
                                    value: currencyFormat.format(totalBudget),
                                    valueColor: AppColors.textPrimary,
                                  ),
                                ),
                                _verticalDivider(),
                                Expanded(
                                  child: _MetricColumn(
                                    label: 'Expires',
                                    value: DateFormat(
                                      'MMM dd',
                                    ).format(demand.expiryTime.toLocal()),
                                    valueColor: expiryMeta.color,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Interactive Footer: Offers Info & CTA
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildOffersBadge(demand),
                                    if (demand.createdAt != null) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatRelativeTime(demand.createdAt!),
                                        style: GoogleFonts.outfit(
                                          fontSize: 11,
                                          color: Colors.grey.shade500,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (widget.onOfferTap != null &&
                                        demand.status == DemandStatus.active)
                                      OutlinedButton.icon(
                                        onPressed: widget.onOfferTap,
                                        icon: const Icon(
                                          Icons.local_offer_outlined,
                                          size: 14,
                                        ),
                                        label: const Text('Send Offer'),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              AppColors.primaryDark,
                                          side: BorderSide(
                                            color: AppColors.primary.withValues(
                                              alpha: 0.4,
                                            ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          textStyle: GoogleFonts.outfit(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    _ActionPill(
                                      label: 'View Details',
                                      highlighted: highlighted,
                                    ),
                                  ],
                                ),
                              ],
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
        ),
      ),
    );
  }

  Widget _buildHeroImage(
    BuildContext context, {
    required DemandPost demand,
    required String qtyFormatted,
    required _StatusMeta statusMeta,
    required _TradeMeta tradeMeta,
    required double imageHeight,
  }) {
    return SizedBox(
      height: imageHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            image: true,
            label: 'Image of ${demand.productName}',
            child: Hero(
              tag: demand.id,
              child: ProductImageView(
                imageUrl: demand.imageUrl,
                width: double.infinity,
                height: imageHeight,
                fit: BoxFit.cover,
              ),
            ),
          ),
          // Top & bottom subtle gradient scrim for crisp overlaid badges
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.28),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.45),
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),
          // Top-left Status Badge
          Positioned(
            top: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: statusMeta.bgColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: statusMeta.fgColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    statusMeta.label,
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: statusMeta.fgColor,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Top-right Trade Type Pill
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(tradeMeta.icon, size: 13, color: tradeMeta.color),
                  const SizedBox(width: 5),
                  Text(
                    tradeMeta.label,
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: tradeMeta.color,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Bottom-left Prominent Quantity Chip
          Positioned(
            bottom: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.68),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.22),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.scale_rounded,
                    size: 13,
                    color: Color(0xFF81C784),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '$qtyFormatted KG NEEDED',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Bottom-right Interactive Image Preview Button
          Positioned(
            bottom: 10,
            right: 10,
            child: Tooltip(
              message: 'Preview image',
              child: Material(
                color: Colors.black.withValues(alpha: 0.62),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _showImagePreview(context),
                  child: const Padding(
                    padding: EdgeInsets.all(7),
                    child: Icon(
                      Icons.zoom_out_map_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOffersBadge(DemandPost demand) {
    final count = demand.offersCount ?? 0;
    final hasOffers = count > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: hasOffers
            ? const Color(0xFFE8F5E9)
            : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: hasOffers
              ? AppColors.primary.withValues(alpha: 0.25)
              : Colors.grey.shade300,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hasOffers
                ? Icons.local_offer_rounded
                : Icons.hourglass_empty_rounded,
            size: 12,
            color: hasOffers ? AppColors.primaryDark : Colors.grey.shade600,
          ),
          const SizedBox(width: 5),
          Text(
            hasOffers
                ? '$count ${count == 1 ? 'offer' : 'offers'}'
                : 'No offers yet',
            style: GoogleFonts.outfit(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: hasOffers ? AppColors.primaryDark : Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _verticalDivider() {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: AppColors.primary.withValues(alpha: 0.14),
    );
  }

  _StatusMeta _resolveStatusMeta(DemandStatus status) {
    switch (status) {
      case DemandStatus.active:
        return const _StatusMeta(
          label: 'ACTIVE',
          bgColor: Color(0xFFE8F5E9),
          fgColor: Color(0xFF1B5E20),
        );
      case DemandStatus.fulfilled:
        return const _StatusMeta(
          label: 'FULFILLED',
          bgColor: Color(0xFFE3F2FD),
          fgColor: Color(0xFF1565C0),
        );
      case DemandStatus.expired:
        return _StatusMeta(
          label: 'EXPIRED',
          bgColor: Colors.grey.shade200,
          fgColor: Colors.grey.shade800,
        );
    }
  }

  _TradeMeta _resolveTradeMeta(TradeType type) {
    switch (type) {
      case TradeType.auction:
        return _TradeMeta(
          label: 'AUCTION',
          color: Colors.orange.shade800,
          icon: Icons.gavel_rounded,
        );
      case TradeType.both:
        return const _TradeMeta(
          label: 'AUCTION & NEGOTIATION',
          color: Color(0xFF00695C),
          icon: Icons.swap_horiz_rounded,
        );
      case TradeType.negotiation:
        return _TradeMeta(
          label: 'NEGOTIATION',
          color: Colors.blue.shade800,
          icon: Icons.handshake_outlined,
        );
    }
  }

  _ExpiryMeta _resolveExpiryMeta(DemandPost demand) {
    final diff = demand.expiryTime.difference(DateTime.now());
    if (demand.status == DemandStatus.expired || diff.isNegative) {
      return _ExpiryMeta(
        label: 'Expired',
        color: Colors.grey.shade600,
        bgColor: Colors.grey.shade100,
        icon: Icons.timer_off_outlined,
      );
    }
    if (diff.inHours < 24) {
      final hrs = diff.inHours;
      return _ExpiryMeta(
        label: hrs > 0 ? '${hrs}h left' : 'Ends today',
        color: AppColors.error,
        bgColor: const Color(0xFFFFEBEE),
        icon: Icons.schedule_rounded,
      );
    }
    if (diff.inHours < 48) {
      return const _ExpiryMeta(
        label: '1d left',
        color: Color(0xFFE65100),
        bgColor: Color(0xFFFFF3E0),
        icon: Icons.schedule_rounded,
      );
    }
    return _ExpiryMeta(
      label: '${diff.inDays}d left',
      color: Colors.grey.shade700,
      bgColor: Colors.grey.shade100,
      icon: Icons.event_available_outlined,
    );
  }

  String _formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM dd').format(dt.toLocal());
  }
}

class _MetricColumn extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _MetricColumn({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _ExpiryPill extends StatelessWidget {
  final _ExpiryMeta meta;
  const _ExpiryPill({required this.meta});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: meta.bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(meta.icon, size: 12, color: meta.color),
          const SizedBox(width: 4),
          Text(
            meta.label,
            style: GoogleFonts.outfit(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: meta.color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  final String label;
  final bool highlighted;

  const _ActionPill({required this.label, required this.highlighted});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: highlighted
            ? AppColors.primary
            : AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: highlighted ? Colors.white : AppColors.primaryDark,
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.arrow_forward_rounded,
            size: 14,
            color: highlighted ? Colors.white : AppColors.primaryDark,
          ),
        ],
      ),
    );
  }
}

class _StatusMeta {
  final String label;
  final Color bgColor;
  final Color fgColor;

  const _StatusMeta({
    required this.label,
    required this.bgColor,
    required this.fgColor,
  });
}

class _TradeMeta {
  final String label;
  final Color color;
  final IconData icon;

  const _TradeMeta({
    required this.label,
    required this.color,
    required this.icon,
  });
}

class _ExpiryMeta {
  final String label;
  final Color color;
  final Color bgColor;
  final IconData icon;

  const _ExpiryMeta({
    required this.label,
    required this.color,
    required this.bgColor,
    required this.icon,
  });
}
