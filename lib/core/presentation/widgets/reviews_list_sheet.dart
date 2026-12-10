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
      // Fetch review(s) for the specified order using GET /api/v1/reviews/order/{orderId}
      await reviewProvider.fetchReviewsForOrder(
        orderId: widget.orderId!,
        token: token,
      );
      if (!mounted) return;
    }

    // Fetch reviews for the specified user when userId is provided
    if (_hasUserId) {
      await reviewProvider.fetchReviewsForUser(
        widget.userId!,
        token: token,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rp = context.watch<ReviewProvider>();
    final isLoading = _hasOrderId ? rp.isLoadingOrderReviews : rp.isLoadingReviews;
    final error = _hasOrderId ? rp.orderReviewsError : rp.reviewsError;

    // Order reviews fetched from GET /api/v1/reviews/order/{orderId}
    final orderReviews = _hasOrderId ? rp.orderReviews : const <Review>[];
    final userReviews = _hasUserId
        ? rp.getReviewsForUser(widget.userId!)
        : const <Review>[];

    final reviews = _hasOrderId
        ? (orderReviews.isNotEmpty
            ? orderReviews
            : (rp.getReviewsForOrder(widget.orderId!).isNotEmpty
                ? rp.getReviewsForOrder(widget.orderId!)
                : userReviews))
        : userReviews;

    final averageRating = reviews.isNotEmpty
        ? reviews.map((r) => r.rating).reduce((a, b) => a + b) / reviews.length
        : (_hasUserId ? rp.getAverageRating(widget.userId!) : 0.0);

    return Container(
      padding: EdgeInsets.only(
        top: 14,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _hasOrderId
                          ? 'Order Reviews'
                          : 'Reviews',
                      style: GoogleFonts.outfit(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _hasOrderId
                          ? 'Order: ${widget.orderId}'
                          : 'Verified Trade Reviews',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  if (reviews.isNotEmpty) ...[
                    const Icon(Icons.star_rounded,
                        color: Colors.amber, size: 22),
                    const SizedBox(width: 4),
                    Text(
                      averageRating.toStringAsFixed(1),
                      style: GoogleFonts.outfit(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      ' (${reviews.length})',
                      style: GoogleFonts.outfit(
                        color: Colors.grey.shade600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  IconButton(
                    tooltip: 'Refresh Reviews',
                    icon: isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded,
                            color: AppColors.primary),
                    onPressed: isLoading ? null : _fetchReviews,
                  ),
                ],
              ),
            ],
          ),

          // Endpoint Pill / Query Badge
          if (_hasOrderId || _hasUserId)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              margin: const EdgeInsets.only(top: 8, bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'GET',
                      style: GoogleFonts.firaCode(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _hasOrderId
                          ? '/api/v1/reviews/order/${Uri.encodeComponent(widget.orderId!)}'
                          : '/api/v1/reviews/user/${Uri.encodeComponent(widget.userId!)}',
                      style: GoogleFonts.firaCode(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),

          // Server error / notice banner
          if (error != null && reviews.isEmpty) ...[
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDBA74)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      color: Color(0xFFEA580C), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Server Notice',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFC2410C),
                          ),
                        ),
                        Text(
                          error,
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            color: const Color(0xFF9A3412),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _fetchReviews,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(
                      'Retry',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFC2410C),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const Divider(height: 1),
          const SizedBox(height: 8),

          // Content body
          if (isLoading && reviews.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppColors.primary),
                    SizedBox(height: 12),
                    Text(
                      'Fetching review from server...',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else if (reviews.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.rate_review_outlined,
                        size: 44, color: Colors.grey.shade400),
                    const SizedBox(height: 10),
                    Text(
                      _hasOrderId
                          ? 'No reviews found for this order'
                          : 'No reviews found',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _hasOrderId
                          ? 'Order #${widget.orderId} has not received reviews yet.'
                          : 'No reviews have been submitted yet.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _fetchReviews,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Try Again'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: reviews.length,
                separatorBuilder: (context, index) =>
                    const Divider(height: 18),
                itemBuilder: (context, index) {
                  final review = reviews[index];
                  String reviewerName = review.reviewerId == 'u1'
                      ? 'Masihur Rahman (Buyer)'
                      : review.reviewerId == 'f1'
                          ? 'Farmer Abdul'
                          : review.reviewerId.length >= 6
                              ? 'User ${review.reviewerId.substring(0, 6)}'
                              : 'User ${review.reviewerId}';

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: AppColors.primary
                                      .withValues(alpha: 0.1),
                                  child: const Icon(
                                    Icons.person,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      reviewerName,
                                      style: GoogleFonts.outfit(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    if (review.orderId != null &&
                                        review.orderId!.isNotEmpty)
                                      Text(
                                        'Order #${review.orderId}',
                                        style: GoogleFonts.outfit(
                                          fontSize: 10,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            Text(
                              DateFormat.yMMMd().format(review.createdAt),
                              style: GoogleFonts.outfit(
                                color: Colors.grey.shade500,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: List.generate(
                            5,
                            (starIndex) => Icon(
                              starIndex < review.rating.floor()
                                  ? Icons.star_rounded
                                  : (starIndex < review.rating
                                      ? Icons.star_half_rounded
                                      : Icons.star_outline_rounded),
                              size: 18,
                              color: Colors.amber,
                            ),
                          ),
                        ),
                        if (review.comment != null &&
                            review.comment!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF9FAFB),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Text(
                              review.comment!,
                              style: GoogleFonts.outfit(
                                color: AppColors.textPrimary,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
