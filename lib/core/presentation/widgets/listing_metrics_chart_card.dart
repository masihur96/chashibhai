import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../theme/app_colors.dart';
import 'listing_countdown_badge.dart';

/// Professional chart card visualizing a listing's live countdown timeline
/// (start -> current -> end) and current available/requested quantity.
class ListingMetricsChartCard extends StatefulWidget {
  final DateTime startTime;
  final DateTime endTime;
  final double currentQuantity;
  final String unit;
  final String timelineTitle;
  final String quantityLabel;
  final String statusLabel;
  final bool isExpired;

  const ListingMetricsChartCard({
    super.key,
    required this.startTime,
    required this.endTime,
    required this.currentQuantity,
    required this.unit,
    this.timelineTitle = 'Listing Timeline',
    this.quantityLabel = 'Current Quantity',
    this.statusLabel = 'Available',
    this.isExpired = false,
  });

  @override
  State<ListingMetricsChartCard> createState() =>
      _ListingMetricsChartCardState();
}

class _ListingMetricsChartCardState extends State<ListingMetricsChartCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant ListingMetricsChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.endTime != widget.endTime ||
        oldWidget.isExpired != widget.isExpired) {
      _timer?.cancel();
      _startTimer();
    }
  }

  void _startTimer() {
    if (widget.isExpired ||
        widget.endTime.difference(DateTime.now()).isNegative) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (widget.endTime.difference(DateTime.now()).isNegative) {
        _timer?.cancel();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final totalDuration = widget.endTime.difference(widget.startTime);
    final elapsedDuration = now.difference(widget.startTime);

    double progress;
    if (totalDuration.inSeconds <= 0) {
      progress = now.isAfter(widget.endTime) ? 1.0 : 0.0;
    } else {
      progress = (elapsedDuration.inSeconds / totalDuration.inSeconds)
          .clamp(0.0, 1.0);
    }

    final remaining = widget.endTime.difference(now);
    final expired = widget.isExpired || remaining.isNegative;
    final endingSoon = !expired && remaining.inHours <= 48;

    final Color accentColor = expired
        ? AppColors.error
        : (endingSoon ? const Color(0xFFE65100) : AppColors.primary);

    final String countdownLabel = formatListingCountdown(
      widget.endTime,
      isExpired: widget.isExpired,
    );
    final String remainingText =
        expired ? 'Expired' : '$countdownLabel left';

    final dateFmt = DateFormat('dd MMM, hh:mm a');
    final qtyFormatted = NumberFormat('#,##0.##').format(widget.currentQuantity);
    final double stockRatio = widget.currentQuantity > 0 ? 1.0 : 0.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Section 1: Listing Timeline Chart ─────────────────────────────
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.timeline_rounded,
                  color: accentColor,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.timelineTitle,
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  remainingText,
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Custom-painted Timeline Progress Chart
          SizedBox(
            height: 44,
            width: double.infinity,
            child: CustomPaint(
              painter: _TimelineChartPainter(
                progress: progress,
                accentColor: accentColor,
                isExpired: expired,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _TimelineEndpoint(
                label: 'Start',
                value: dateFmt.format(widget.startTime),
                alignEnd: false,
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${(progress * 100).round()}% elapsed',
                  style: GoogleFonts.outfit(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              _TimelineEndpoint(
                label: 'End',
                value: dateFmt.format(widget.endTime),
                alignEnd: true,
              ),
            ],
          ),

          const SizedBox(height: 18),
          Divider(height: 1, color: Colors.grey.shade200),
          const SizedBox(height: 18),

          // ── Section 2: Current Quantity Chart ─────────────────────────────
          Row(
            children: [
              SizedBox(
                width: 82,
                height: 82,
                child: CustomPaint(
                  painter: _QuantityRingPainter(
                    ratio: stockRatio,
                    color: widget.currentQuantity > 0
                        ? AppColors.primary
                        : Colors.grey.shade400,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          qtyFormatted,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          widget.unit,
                          style: GoogleFonts.outfit(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.quantityLabel,
                            style: GoogleFonts.outfit(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            widget.statusLabel,
                            style: GoogleFonts.outfit(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$qtyFormatted ${widget.unit}',
                      style: GoogleFonts.outfit(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: stockRatio,
                        minHeight: 8,
                        backgroundColor: Colors.grey.shade200,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          widget.currentQuantity > 0
                              ? AppColors.primary
                              : Colors.grey.shade400,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '0 ${widget.unit}',
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          '$qtyFormatted ${widget.unit}',
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelineEndpoint extends StatelessWidget {
  final String label;
  final String value;
  final bool alignEnd;

  const _TimelineEndpoint({
    required this.label,
    required this.value,
    required this.alignEnd,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _TimelineChartPainter extends CustomPainter {
  final double progress;
  final Color accentColor;
  final bool isExpired;

  const _TimelineChartPainter({
    required this.progress,
    required this.accentColor,
    required this.isExpired,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double horizontalPadding = 10.0;
    final double trackLeft = horizontalPadding;
    final double trackRight = size.width - horizontalPadding;
    final double trackWidth = math.max(1.0, trackRight - trackLeft);
    final double centerY = size.height * 0.56;

    // Subtle tick marks along the track
    final tickPaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1.2;
    const int tickCount = 8;
    for (int i = 0; i <= tickCount; i++) {
      final double x = trackLeft + (trackWidth * (i / tickCount));
      final double tickHeight = (i == 0 || i == tickCount) ? 10 : 5;
      canvas.drawLine(
        Offset(x, centerY - tickHeight),
        Offset(x, centerY + tickHeight),
        tickPaint,
      );
    }

    // Background track
    final bgPaint = Paint()
      ..color = Colors.grey.shade200
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(trackLeft, centerY),
      Offset(trackRight, centerY),
      bgPaint,
    );

    // Active progress track
    final double currentX = trackLeft + trackWidth * progress.clamp(0.0, 1.0);
    if (progress > 0) {
      final activePaint = Paint()
        ..shader = LinearGradient(
          colors: [
            accentColor.withValues(alpha: 0.65),
            accentColor,
          ],
        ).createShader(Rect.fromLTRB(trackLeft, 0, currentX, size.height))
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(trackLeft, centerY),
        Offset(currentX, centerY),
        activePaint,
      );
    }

    // Start & End milestone dots
    final endpointBgPaint = Paint()..color = Colors.white;
    final startBorderPaint = Paint()
      ..color = progress > 0 ? accentColor : Colors.grey.shade400
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawCircle(Offset(trackLeft, centerY), 5.5, endpointBgPaint);
    canvas.drawCircle(Offset(trackLeft, centerY), 5.5, startBorderPaint);

    final endBorderPaint = Paint()
      ..color = isExpired ? accentColor : Colors.grey.shade400
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawCircle(Offset(trackRight, centerY), 5.5, endpointBgPaint);
    canvas.drawCircle(Offset(trackRight, centerY), 5.5, endBorderPaint);

    // Current position halo + dot
    final haloPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.2)
      ..style = PaintingStyle.fill;
    final dotPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.fill;
    final dotInnerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(currentX, centerY), 11, haloPaint);
    canvas.drawCircle(Offset(currentX, centerY), 6.5, dotPaint);
    canvas.drawCircle(Offset(currentX, centerY), 2.5, dotInnerPaint);
  }

  @override
  bool shouldRepaint(covariant _TimelineChartPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.isExpired != isExpired;
  }
}

class _QuantityRingPainter extends CustomPainter {
  final double ratio;
  final Color color;

  const _QuantityRingPainter({
    required this.ratio,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 8.0;
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    final bgPaint = Paint()
      ..color = Colors.grey.shade200
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);

    if (ratio > 0) {
      final fgPaint = Paint()
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: 3 * math.pi / 2,
          colors: [
            color.withValues(alpha: 0.65),
            color,
          ],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * ratio.clamp(0.0, 1.0),
        false,
        fgPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _QuantityRingPainter oldDelegate) {
    return oldDelegate.ratio != ratio || oldDelegate.color != color;
  }
}
