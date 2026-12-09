import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/reviews_list_sheet.dart';
import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/auth_guard.dart';
import '../../../account/presentation/state/review_provider.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../buyer/presentation/state/demand_provider.dart';
import '../../../buyer/presentation/views/demand_offers_screen.dart';
import '../../../order/presentation/views/rating_dialog.dart';
import './widgets/submit_demand_offer_sheet.dart';

class DemandDetailsScreen extends StatelessWidget {
  final DemandPost demand;

  const DemandDetailsScreen({super.key, required this.demand});

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 0);
    final currentUser = context.watch<AuthProvider>().currentUser;
    final reviewProvider = context.watch<ReviewProvider>();
    final demandProv = context.watch<DemandProvider>();

    final myOffer = demandProv.myOffers
            .where((o) => o.demandId == demand.id)
            .firstOrNull ??
        (demandProv.lastSubmittedOffer?.demandId == demand.id
            ? demandProv.lastSubmittedOffer
            : null);

    final buyerId = demand.buyerId;
    final averageRating = reviewProvider.getAverageRating(buyerId);
    final reviewsCount = reviewProvider.getReviewsForUser(buyerId).length;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(context),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDemandHeader(context, currencyFormat),
                  const SizedBox(height: 24),
                  _buildBuyerInfo(
                    context,
                    demand.buyerId,
                    averageRating,
                    reviewsCount,
                  ),
                  const SizedBox(height: 24),
                  _buildDemandDetails(context),
                  const SizedBox(height: 40),
                  if (currentUser == null || currentUser.role == UserRole.farmer) ...[
                    if (myOffer != null) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFA5D6A7)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.check_circle_rounded,
                                        color: AppColors.primary, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Your Offer is Active',
                                      style: GoogleFonts.outfit(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '৳${myOffer.offerPrice.toStringAsFixed(1)} / KG',
                                    style: GoogleFonts.outfit(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (myOffer.note != null &&
                                myOffer.note!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                myOffer.note!,
                                style: GoogleFonts.outfit(
                                  fontSize: 13,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final ok = await AuthGuard.ensureAuthenticated(
                            context,
                            requiredRole: UserRole.farmer,
                            actionName: 'submit an offer to supply',
                          );
                          if (!ok || !context.mounted) return;
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(24),
                              ),
                            ),
                            builder: (context) =>
                                SubmitDemandOfferSheet(demand: demand),
                          );
                        },
                        icon: Icon(myOffer != null
                            ? Icons.edit_note_rounded
                            : Icons.local_shipping_outlined),
                        label: Text(myOffer != null
                            ? 'Update Offer to Supply'
                            : 'Offer to Supply'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final ok = await AuthGuard.ensureAuthenticated(
                            context,
                            requiredRole: UserRole.farmer,
                            actionName: 'rate this buyer',
                          );
                          if (!ok || !context.mounted) return;
                          final user = context.read<AuthProvider>().currentUser;
                          if (user == null) return;
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(24),
                              ),
                            ),
                            builder: (context) => RatingDialog(
                              reviewerId: user.id,
                              revieweeId: buyerId,
                              orderId: null,
                            ),
                          );
                        },
                        icon: const Icon(Icons.star_rate_rounded),
                        label: const Text('Rate Buyer'),
                      ),
                    ),
                  ],
                  if (currentUser == null || currentUser.role == UserRole.buyer) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DemandOffersScreen(demand: demand),
                            ),
                          );
                        },
                        icon: const Icon(Icons.list_alt_rounded),
                        label: const Text('View Submitted Offers'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 250,
      pinned: true,
      backgroundColor: Colors.white,
      leading: CircleAvatar(
        backgroundColor: Colors.black26,
        child: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Hero(
          tag: demand.id,
          child: ProductImageView(
            imageUrl: demand.imageUrl,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }

  Widget _buildDemandHeader(BuildContext context, NumberFormat currencyFormat) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                demand.productName,
                style: GoogleFonts.outfit(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: demand.status == DemandStatus.active
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    demand.status.name.toUpperCase(),
                    style: TextStyle(
                      color: demand.status == DemandStatus.active
                          ? Theme.of(context).colorScheme.onPrimaryContainer
                          : Colors.grey.shade700,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: demand.tradeType == TradeType.auction
                        ? Colors.orange.withValues(alpha: 0.1)
                        : Colors.blue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    demand.tradeType.toString().split('.').last.toUpperCase(),
                    style: TextStyle(
                      color: demand.tradeType == TradeType.auction
                          ? Colors.orange.shade800
                          : Colors.blue.shade800,
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Target Price: ${currencyFormat.format(demand.callingPrice)} per unit',
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),
        const Divider(),
      ],
    );
  }

  Widget _buildBuyerInfo(
    BuildContext context,
    String buyerId,
    double averageRating,
    int reviewsCount,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Posted By',
          style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Card.outlined(
          margin: EdgeInsets.zero,
          child: InkWell(
            onTap: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                builder: (context) => ReviewsListSheet(userId: buyerId),
              );
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 25,
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.1),
                    child: Icon(
                      Icons.person,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          demand.buyerName?.isNotEmpty == true
                              ? demand.buyerName!
                              : (buyerId.length >= 2
                                  ? 'Buyer ${buyerId.substring(0, 2).toUpperCase()}'
                                  : 'Buyer $buyerId'),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Row(
                          children: [
                            Icon(
                              Icons.star,
                              color: Theme.of(context).colorScheme.secondary,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${averageRating.toStringAsFixed(1)} ($reviewsCount reviews)',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.grey),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDemandDetails(BuildContext context) {
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 0);
    final totalBudget = demand.quantity * demand.callingPrice;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Requirements',
          style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: [
              _buildDetailRow(
                Icons.inventory_2_outlined,
                'Quantity Required',
                '${demand.quantity.toStringAsFixed(0)} KG',
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(),
              ),
              _buildDetailRow(
                Icons.account_balance_wallet_outlined,
                'Estimated Total Budget',
                currencyFormat.format(totalBudget),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(),
              ),
              _buildDetailRow(
                Icons.location_on_outlined,
                'Delivery Location',
                demand.deliveryLocation,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(),
              ),
              _buildDetailRow(
                Icons.access_time,
                'Expires On',
                DateFormat.yMMMd().format(demand.expiryTime),
              ),
              if (demand.offersCount != null) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(),
                ),
                _buildDetailRow(
                  Icons.local_offer_outlined,
                  'Submitted Offers',
                  '${demand.offersCount} offers',
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: Colors.grey.shade600, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(label, style: TextStyle(color: Colors.grey.shade600)),
        ),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}
