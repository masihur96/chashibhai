import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';

/// Formats the live countdown from [DateTime.now()] to [endTime].
String formatListingCountdown(
  DateTime endTime, {
  bool isExpired = false,
  bool compact = false,
}) {
  final remaining = endTime.difference(DateTime.now());
  if (isExpired || remaining.isNegative || remaining.inSeconds <= 0) {
    return 'Expired';
  }

  final days = remaining.inDays;
  final hours = remaining.inHours % 24;
  final minutes = remaining.inMinutes % 60;
  final seconds = remaining.inSeconds % 60;

  String two(int n) => n.toString().padLeft(2, '0');

  if (compact) {
    if (days >= 1) {
      return '${days}d ${two(hours)}h ${two(minutes)}m';
    }
    return '${two(hours)}h ${two(minutes)}m ${two(seconds)}s';
  }

  if (days >= 1) {
    return '${days}d ${two(hours)}h ${two(minutes)}m ${two(seconds)}s';
  }
  return '${two(hours)}h ${two(minutes)}m ${two(seconds)}s';
}

/// Live countdown overlay pill designed to sit on top of product images.
class ListingCountdownBadge extends StatefulWidget {
  final DateTime endTime;
  final bool isExpired;
  final bool compact;

  const ListingCountdownBadge({
    super.key,
    required this.endTime,
    this.isExpired = false,
    this.compact = false,
  });

  @override
  State<ListingCountdownBadge> createState() => _ListingCountdownBadgeState();
}

class _ListingCountdownBadgeState extends State<ListingCountdownBadge> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant ListingCountdownBadge oldWidget) {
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
    final remaining = widget.endTime.difference(DateTime.now());
    final expired = widget.isExpired || remaining.isNegative;
    final endingSoon = !expired && remaining.inHours <= 48;

    final Color iconColor = expired
        ? Colors.redAccent.shade100
        : (endingSoon ? Colors.orangeAccent.shade100 : const Color(0xFF81C784));

    final label = formatListingCountdown(
      widget.endTime,
      isExpired: widget.isExpired,
      compact: widget.compact,
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 7 : 10,
        vertical: widget.compact ? 3.5 : 5,
      ),
      decoration: BoxDecoration(
        color: expired
            ? AppColors.error.withValues(alpha: 0.85)
            : Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(widget.compact ? 8 : 20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.timer_outlined,
            size: widget.compact ? 11 : 13.5,
            color: iconColor,
          ),
          const SizedBox(width: 4),
          Text(
            expired ? 'Expired' : (widget.compact ? label : 'Ends in $label'),
            style: GoogleFonts.outfit(
              fontSize: widget.compact ? 9.5 : 11.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
