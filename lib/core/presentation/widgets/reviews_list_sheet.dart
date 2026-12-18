import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../features/account/presentation/state/review_provider.dart';
import '../../../features/auth/presentation/state/auth_provider.dart';

class ReviewsListSheet extends StatefulWidget {
  final String? userId;
  final String? orderId;

  const ReviewsListSheet({
    super.key,
    this.userId,
    this.orderId,
  });

  @override
  State<ReviewsListSheet> createState() => _ReviewsListSheetState();
}

class _ReviewsListSheetState extends State<ReviewsListSheet> {
  bool get _hasOrderId => widget.orderId != null && widget.orderId!.isNotEmpty;
  bool get _hasUserId =>
      widget.userId != null && widget.userId!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchReviews();
    });
  }

  Future<void> _fetchReviews() async {
    final token = context.read<AuthProvider>().token;
    final reviewProvider = context.read<ReviewProvider>();

    if (_hasOrderId) {
      await reviewProvider.fetchReviewsForOrder(
        orderId: widget.orderId!,
        token: token,
      );
      if (!mounted) return;
    }

    if (_hasUserId) {
      await reviewProvider.fetchReviewsForUser(
        widget.userId!,
        token: token,
      );
    }
  }

  String _shortId(String id) {
    final trimmed = id.trim();
    if (trimmed.length <= 8) return trimmed.toUpperCase();
    return trimmed.substring(0, 8).toUpperCase();
  }

  String _formatRole(String role) {
    final lower = role.trim().toLowerCase();
    if (lower.isEmpty) return '';
    return lower[0].toUpperCase() + lower.substring(1);
  }

  Color _roleColor(String? role) {
    final lower = (role ?? '').trim().toLowerCase();
    if (lower == 'farmer' || lower == 'seller') {
      return AppColors.primary;
    }
    if (lower == 'buyer') {
      return AppColors.info;
    }
    return AppColors.textSecondary;
  }

  String _resolveReviewerName(Review review) {
    if (review.reviewerName != null && review.reviewerName!.trim().isNotEmpty) {
      return review.reviewerName!.trim();
    }
    if (review.reviewerId == 'u1') return 'Masihur Rahman';
    if (review.reviewerId == 'f1') return 'Farmer Abdul';
    if (review.reviewerId.length >= 6) {
      return 'User ${review.reviewerId.substring(0, 6).toUpperCase()}';
    }
    if (review.reviewerId.isNotEmpty) {
      return 'User ${review.reviewerId}';
    }
    return 'Verified User';
  }

  @override
  Widget build(BuildContext context) {
    final rp = context.watch<ReviewProvider>();
    final isLoading = _hasOrderId ? rp.isLoadingOrderReviews : rp.isLoadingReviews;
    final error = _hasOrderId ? rp.orderReviewsError : rp.reviewsError;

    final orderReviews = _hasOrderId ? rp.orderReviews : const <Review>[];
    final userReviews =
        _hasUserId ? rp.getReviewsForUser(widget.userId!) : const <Review>[];

    final rawReviews = _hasOrderId
        ? (orderReviews.isNotEmpty
            ? orderReviews
            : (rp.getReviewsForOrder(widget.orderId!).isNotEmpty
                ? rp.getReviewsForOrder(widget.orderId!)
                : userReviews))
        : userReviews;

    final userReviewsById = {
      for (final r in userReviews) r.id: r,
    };
    final reviews = rawReviews.map((r) {
      final enriched = userReviewsById[r.id];
      if (enriched == null) return r;
      return r.copyWith(
        reviewerName: r.reviewerName ?? enriched.reviewerName,
        reviewerAvatarUrl: r.reviewerAvatarUrl ?? enriched.reviewerAvatarUrl,
        reviewerRole: r.reviewerRole ?? enriched.reviewerRole,
      );
    }).toList();

    final displayRating = reviews.isNotEmpty
        ? reviews.map((r) => r.rating).reduce((a, b) => a + b) / reviews.length
        : (_hasUserId ? rp.getAverageRating(widget.userId!) : 0.0);

    final totalCount = reviews.length;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        top: 12,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.86,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _hasOrderId ? 'Order Reviews' : 'Ratings & Reviews',
                      style: GoogleFonts.outfit(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _hasOrderId
                          ? 'Order #${_shortId(widget.orderId!)}'
                          : 'Verified marketplace feedback',
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: isLoading ? null : _fetchReviews,
                icon: isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      )
                    : const Icon(
                        Icons.refresh_rounded,
                        color: AppColors.primary,
                      ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: Icon(
                  Icons.close_rounded,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Error Notice
          if (error != null && reviews.isEmpty) ...[
            _buildErrorBanner(error),
            const SizedBox(height: 12),
          ],

          // Loading
          if (isLoading && reviews.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppColors.primary),
                    SizedBox(height: 14),
                    Text(
                      'Loading reviews...',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (reviews.isEmpty)
            _buildEmptyState()
          else
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 8),
                children: [
                  _buildSummaryCard(
                    displayRating: displayRating,
                    totalCount: totalCount,
                    reviews: reviews,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Customer Feedback',
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        '$totalCount ${totalCount == 1 ? 'review' : 'reviews'}',
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...reviews.map(
                    (review) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildReviewCard(review),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard({
    required double displayRating,
    required int totalCount,
    required List<Review> reviews,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E9E6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        displayRating.toStringAsFixed(1),
                        style: GoogleFonts.outfit(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          height: 1,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '/ 5',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _StarRow(rating: displayRating, size: 17),
                  const SizedBox(height: 4),
                  Text(
                    'Based on $totalCount ${totalCount == 1 ? 'review' : 'reviews'}',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  children: List.generate(5, (index) {
                    final star = 5 - index;
                    final count = reviews
                        .where((r) => r.rating.round() == star)
                        .length;
                    final fraction =
                        reviews.isNotEmpty ? count / reviews.length : 0.0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 14,
                            child: Text(
                              '$star',
                              style: GoogleFonts.outfit(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.star_rounded,
                            size: 12,
                            color: Colors.amber,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: fraction,
                                minHeight: 6,
                                backgroundColor: const Color(0xFFF1F5F9),
                                color: Colors.amber,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 18,
                            child: Text(
                              '$count',
                              textAlign: TextAlign.end,
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCard(Review review) {
    final reviewerName = _resolveReviewerName(review);
    final roleLabel = _formatRole(review.reviewerRole ?? '');
    final roleColor = _roleColor(review.reviewerRole);
    final formattedDate =
        DateFormat('dd MMM yyyy').format(review.createdAt.toLocal());

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E9E6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _UserAvatar(
                name: reviewerName,
                avatarUrl: review.reviewerAvatarUrl,
                accentColor: roleColor,
                radius: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            reviewerName,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (roleLabel.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          _RoleBadge(label: roleLabel, color: roleColor),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formattedDate,
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 15,
                      color: Colors.amber,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      review.rating.toStringAsFixed(1),
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _StarRow(rating: review.rating, size: 16),
          if (review.comment != null && review.comment!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              review.comment!.trim(),
              style: GoogleFonts.outfit(
                color: const Color(0xFF374151),
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
          ],
          if (review.orderId != null && review.orderId!.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.verified_outlined,
                  size: 14,
                  color: AppColors.primary.withValues(alpha: 0.85),
                ),
                const SizedBox(width: 5),
                Text(
                  'Verified Order',
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryDark,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Order #${_shortId(review.orderId!)}',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String error) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDBA74)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: Color(0xFFEA580C),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              error,
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                color: const Color(0xFF9A3412),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: _fetchReviews,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              visualDensity: VisualDensity.compact,
            ),
            child: Text(
              'Retry',
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFC2410C),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.rate_review_outlined,
                size: 36,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _hasOrderId ? 'No reviews for this order yet' : 'No reviews yet',
              style: GoogleFonts.outfit(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _hasOrderId
                  ? 'Reviews submitted for Order #${_shortId(widget.orderId!)} will appear here.'
                  : 'Verified feedback from completed trades will appear here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _fetchReviews,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Refresh'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserAvatar extends StatelessWidget {
  final String name;
  final String? avatarUrl;
  final Color accentColor;
  final double radius;

  const _UserAvatar({
    required this.name,
    required this.avatarUrl,
    required this.accentColor,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = avatarUrl != null && avatarUrl!.trim().isNotEmpty;
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'U';

    if (hasImage) {
      return ClipOval(
        child: Image.network(
          avatarUrl!.trim(),
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _buildFallback(initial),
        ),
      );
    }

    return _buildFallback(initial);
  }

  Widget _buildFallback(String initial) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: accentColor.withValues(alpha: 0.12),
      child: Text(
        initial,
        style: GoogleFonts.outfit(
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.75,
          color: accentColor,
        ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _RoleBadge({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: GoogleFonts.outfit(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _StarRow extends StatelessWidget {
  final double rating;
  final double size;

  const _StarRow({
    required this.rating,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        IconData icon;
        if (index < rating.floor()) {
          icon = Icons.star_rounded;
        } else if (index < rating) {
          icon = Icons.star_half_rounded;
        } else {
          icon = Icons.star_outline_rounded;
        }
        return Icon(icon, size: size, color: Colors.amber);
      }),
    );
  }
}
