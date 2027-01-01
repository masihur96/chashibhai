import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/app_shimmer.dart';
import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../../core/presentation/widgets/reviews_list_sheet.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/auth_guard.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../services/notification_service.dart';
import '../../../account/presentation/state/review_provider.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../buyer/data/models/create_negotiation_request_model.dart';
import '../../../buyer/presentation/state/demand_provider.dart';
import '../../../buyer/presentation/state/negotiation_provider.dart';
import '../../../buyer/presentation/views/demand_offers_screen.dart';
import '../../../buyer/presentation/views/negotiation_details_screen.dart';
import '../../../buyer/presentation/views/post_demand_screen.dart';
import '../../../order/presentation/views/rating_dialog.dart';
import '../../../wallet/presentation/state/order_provider.dart';
import '../../../wallet/presentation/views/deposit_screen.dart';
import '../../../wallet/presentation/views/wallet_screen.dart';
import './widgets/submit_demand_offer_sheet.dart';

class DemandDetailsScreen extends StatefulWidget {
  final DemandPost demand;

  const DemandDetailsScreen({super.key, required this.demand});

  @override
  State<DemandDetailsScreen> createState() => _DemandDetailsScreenState();
}

class _DemandDetailsScreenState extends State<DemandDetailsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tradeTabController;
  int _selectedTradeTabIndex = 0;
  DemandPost? _fetchedDemand;
  bool _showAllOffers = false;
  bool _showAllNegotiations = false;
  final Set<String> _busyNegotiationIds = <String>{};

  DemandPost get _demand => _fetchedDemand ?? widget.demand;

  @override
  void initState() {
    super.initState();
    _tradeTabController = TabController(length: 2, vsync: this);
    _tradeTabController.addListener(() {
      if (!_tradeTabController.indexIsChanging &&
          _selectedTradeTabIndex != _tradeTabController.index) {
        setState(() {
          _selectedTradeTabIndex = _tradeTabController.index;
        });
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialData();
    });
  }

  @override
  void dispose() {
    _tradeTabController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant DemandDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.demand.id != widget.demand.id) {
      _fetchedDemand = null;
    }
  }

  Future<String?> _resolveToken() async {
    String? token;
    try {
      token = context.read<AuthProvider>().token;
    } catch (_) {}
    if (token == null || token.isEmpty) {
      try {
        token = await StorageService().getAccessToken();
      } catch (_) {}
    }
    return token;
  }

  bool _isOwner(AppUser? user) {
    if (user == null || user.id.isEmpty) return false;
    return user.id == _demand.buyerId;
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    final authProvider = context.read<AuthProvider>();
    final token = await _resolveToken();
    if (!mounted) return;

    final futures = <Future<dynamic>>[
      _fetchDemandDetails(token: token),
    ];

    if (authProvider.isAuthenticated && token != null && token.isNotEmpty) {
      if (_isOwner(authProvider.currentUser)) {
        futures.add(_fetchOffers(token: token));
      }
      if (_demand.tradeType != TradeType.auction) {
        futures.add(_fetchNegotiations(token: token));
      }
      try {
        final orderProvider = context.read<OrderProvider>();
        futures.add(
          orderProvider.fetchWalletBalance(
            token: token,
            authProvider: authProvider,
          ),
        );
      } catch (_) {}
    }

    await Future.wait(futures.map((f) => f.catchError((_) => null)));
  }

  Future<void> _fetchDemandDetails({String? token}) async {
    if (!mounted) return;
    try {
      final updated = await context.read<DemandProvider>().fetchDemandById(
            demandId: _demand.id,
            token: token,
          );
      if (!mounted) return;
      setState(() {
        _fetchedDemand = updated;
      });
    } catch (_) {}
  }

  Future<void> _fetchOffers({String? token}) async {
    if (!mounted) return;
    try {
      await context.read<DemandProvider>().fetchDemandOffers(
            demandId: _demand.id,
            token: token,
          );
    } catch (_) {}
  }

  Future<void> _fetchNegotiations({String? token}) async {
    if (!mounted) return;
    try {
      await context.read<NegotiationProvider>().fetchMyNegotiations(
            token: token,
          );
    } catch (_) {}
  }

  Future<void> _refreshAll() async {
    await _loadInitialData();
  }

  Negotiation? _findActiveUserNegotiation(
    List<Negotiation> negotiations,
    String? currentUserId,
  ) {
    if (negotiations.isEmpty) return null;
    for (final n in negotiations) {
      final isParticipant = currentUserId == null ||
          currentUserId.isEmpty ||
          n.farmerId == currentUserId ||
          n.buyerId == currentUserId;
      if (isParticipant &&
          (n.status == NegotiationStatus.pending ||
              n.status == NegotiationStatus.countered ||
              n.status == NegotiationStatus.accepted)) {
        return n;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 0);
    final unitFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 1);
    final authProvider = context.watch<AuthProvider>();
    final currentUser = authProvider.currentUser;
    final isOwner = _isOwner(currentUser);
    final demandProvider = context.watch<DemandProvider>();

    final offers = demandProvider.getOffersForDemand(_demand.id);
    final myOffer = demandProvider.myOffers
            .where((o) => o.demandId == _demand.id)
            .firstOrNull ??
        (demandProvider.lastSubmittedOffer?.demandId == _demand.id
            ? demandProvider.lastSubmittedOffer
            : null);

    NegotiationProvider? negotiationProvider;
    try {
      negotiationProvider = context.watch<NegotiationProvider>();
    } catch (_) {
      negotiationProvider = null;
    }
    final negotiations =
        negotiationProvider?.getDemandNegotiations(_demand.id) ??
            const <Negotiation>[];

    final isActive = _demand.status == DemandStatus.active;
    final canEdit = isOwner && isActive;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F6),
      body: RefreshIndicator(
        onRefresh: _refreshAll,
        color: AppColors.primary,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            _buildSliverAppBar(context, canEdit: canEdit),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDemandInfo(
                      context,
                      currencyFormat,
                      unitFormat,
                      isOwner: isOwner,
                    ),
                    const SizedBox(height: 24),
                    _buildBuyerInfo(context, isOwner: isOwner),
                    const SizedBox(height: 24),
                    if (_demand.tradeType == TradeType.both)
                      _buildBothTradeModeSection(
                        context,
                        isOwner: isOwner,
                        offers: offers,
                        myOffer: myOffer,
                        negotiations: negotiations,
                        currencyFormat: currencyFormat,
                        unitFormat: unitFormat,
                        demandProvider: demandProvider,
                        negotiationProvider: negotiationProvider,
                      )
                    else ...[
                      if (_demand.tradeType == TradeType.auction)
                        _buildOffersSection(
                          context,
                          isOwner: isOwner,
                          offers: offers,
                          myOffer: myOffer,
                          currencyFormat: currencyFormat,
                          unitFormat: unitFormat,
                          demandProvider: demandProvider,
                        ),
                      if (_demand.tradeType == TradeType.negotiation)
                        _buildNegotiationsSection(
                          context,
                          isOwner: isOwner,
                          negotiations: negotiations,
                          currencyFormat: currencyFormat,
                          negotiationProvider: negotiationProvider,
                        ),
                    ],
                    const SizedBox(height: 110),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomSheet: _buildBottomActionBar(
        context,
        isOwner: isOwner,
        myOffer: myOffer,
        offers: offers,
        negotiations: negotiations,
      ),
    );
  }

  // ─── Sliver AppBar ──────────────────────────────────────────────────────────

  Widget _buildSliverAppBar(BuildContext context, {required bool canEdit}) {
    return SliverAppBar(
      expandedHeight: 280,
      pinned: true,
      backgroundColor: AppColors.primaryDark,
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: CircleAvatar(
          backgroundColor: Colors.black38,
          child: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: CircleAvatar(
            backgroundColor: Colors.black38,
            child: IconButton(
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              tooltip: 'Refresh',
              onPressed: _refreshAll,
            ),
          ),
        ),
        if (canEdit) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: CircleAvatar(
              backgroundColor: Colors.black38,
              child: IconButton(
                icon: const Icon(Icons.edit_outlined, color: Colors.white),
                tooltip: 'Edit Demand',
                onPressed: _handleEditDemand,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
            child: CircleAvatar(
              backgroundColor: Colors.black38,
              child: IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.white),
                tooltip: 'Delete Demand',
                onPressed: _confirmDeleteDemand,
              ),
            ),
          ),
        ],
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: GestureDetector(
          onTap: () => _showImagePreview(context),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: _demand.id,
                child: ProductImageView(
                  imageUrl: _demand.imageUrl,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 90,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.45),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 14,
                right: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.zoom_out_map_rounded,
                          size: 14, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        'Preview',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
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

  void _showImagePreview(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dlgCtx) => Dialog(
        backgroundColor: Colors.black,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _demand.productName,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(dlgCtx),
                  ),
                ],
              ),
            ),
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: ProductImageView(
                imageUrl: _demand.imageUrl,
                width: double.infinity,
                height: 320,
                fit: BoxFit.contain,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Demand Info Card (Matching ProductDetailsScreen) ───────────────────────

  Widget _buildDemandInfo(
    BuildContext context,
    NumberFormat currencyFormat,
    NumberFormat unitFormat, {
    required bool isOwner,
  }) {
    final totalBudget = _demand.callingPrice * _demand.quantity;
    final statusColor = _demand.status == DemandStatus.active
        ? AppColors.primary
        : (_demand.status == DemandStatus.fulfilled
            ? Colors.blue.shade700
            : Colors.grey.shade700);
    final statusBg = _demand.status == DemandStatus.active
        ? const Color(0xFFE8F5E9)
        : (_demand.status == DemandStatus.fulfilled
            ? Colors.blue.shade50
            : Colors.grey.shade200);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                _demand.productName,
                style: GoogleFonts.outfit(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _demand.status.name.toUpperCase(),
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '${NumberFormat('#,##0.##').format(_demand.quantity)} KG needed • ${_demand.deliveryLocation}',
          style: TextStyle(color: Colors.grey[600], fontSize: 15),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF6F9F6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.green.shade100),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Target Calling Price',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${unitFormat.format(_demand.callingPrice)} / KG',
                        style: GoogleFonts.outfit(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Est. Total Budget',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currencyFormat.format(totalBudget),
                        style: GoogleFonts.outfit(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1),
              ),
              Wrap(
                spacing: 14,
                runSpacing: 8,
                children: [
                  _infoChip(
                    Icons.location_on_outlined,
                    _demand.deliveryLocation.isNotEmpty
                        ? _demand.deliveryLocation
                        : 'Bangladesh',
                  ),
                  _infoChip(
                    Icons.handshake_outlined,
                    _demand.tradeType.name.toUpperCase(),
                  ),
                  _infoChip(
                    Icons.schedule_outlined,
                    'Ends ${DateFormat('dd MMM').format(_demand.expiryTime)}',
                  ),
                  if (_demand.offersCount != null)
                    _infoChip(
                      Icons.local_offer_outlined,
                      '${_demand.offersCount} offers',
                    ),
                ],
              ),
              // Wallet balance shortfall banner for demand owner (matching ProductDetailsScreen)
              if (isOwner && _demand.status == DemandStatus.active)
                Builder(
                  builder: (ctx) {
                    final auth = ctx.watch<AuthProvider>();
                    double availableBalance = auth.walletBalance;
                    try {
                      final orderProv = ctx.watch<OrderProvider>();
                      availableBalance =
                          orderProv.walletBalance?.availableBalance ??
                              auth.walletBalance;
                    } catch (_) {}
                    if (!auth.isAuthenticated ||
                        availableBalance >= totalBudget) {
                      return const SizedBox.shrink();
                    }
                    final shortfall = (totalBudget - availableBalance).clamp(
                      0.0,
                      double.infinity,
                    );
                    return Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => Navigator.push(
                          ctx,
                          MaterialPageRoute(
                            builder: (_) =>
                                DepositScreen(initialAmount: shortfall),
                          ),
                        ).then((_) => _refreshAll()),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.account_balance_wallet_outlined,
                                size: 16,
                                color: Colors.orange.shade800,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Wallet balance (${currencyFormat.format(availableBalance)}) is below Est. Budget. Tap to recharge before accepting an offer.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.orange.shade900,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 12,
                                color: Colors.orange.shade800,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if ((_demand.grade != null && _demand.grade!.trim().isNotEmpty) ||
            (_demand.gradeDescription != null &&
                _demand.gradeDescription!.trim().isNotEmpty)) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF6F9F6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.green.shade100),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Quality & Grade',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (_demand.grade != null &&
                        _demand.grade!.trim().isNotEmpty) ...[
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Grade ${_demand.grade!.trim()}',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (_demand.gradeDescription != null &&
                    _demand.gradeDescription!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _demand.gradeDescription!.trim(),
                    style: TextStyle(
                      color: Colors.grey[700],
                      height: 1.45,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        const Divider(),
        const SizedBox(height: 12),
        Text(
          'Requirement Overview',
          style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          'Buyer is requesting ${NumberFormat('#,##0.##').format(_demand.quantity)} KG of ${_demand.productName} delivered to ${_demand.deliveryLocation} at a target price of ${unitFormat.format(_demand.callingPrice)}/KG. Payments are escrow-protected upon offer acceptance.',
          style: TextStyle(color: Colors.grey[700], height: 1.5, fontSize: 13.5),
        ),
      ],
    );
  }

  Widget _infoChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.primary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ),
      ],
    );
  }

  // ─── Buyer Info Card (Matching Farmer Info on ProductDetailsScreen) ─────────

  Widget _buildBuyerInfo(BuildContext context, {required bool isOwner}) {
    final reviewProvider = context.watch<ReviewProvider>();
    final buyerId = _demand.buyerId;
    final reviewsCount = reviewProvider.getReviewsForUser(buyerId).length;
    final double? ratingValue = reviewsCount > 0
        ? reviewProvider.getAverageRating(buyerId)
        : _demand.buyerRating;

    final displayName =
        (_demand.buyerName != null && _demand.buyerName!.isNotEmpty)
            ? _demand.buyerName!
            : (buyerId.isNotEmpty
                ? 'Verified Buyer (${buyerId.length > 8 ? buyerId.substring(0, 8) : buyerId})'
                : 'Verified Buyer');
    final avatarUrl = _demand.buyerAvatarUrl;
    final district = _demand.buyerDistrict;
    final phone = _demand.buyerPhone;

    final String ratingSubtitle;
    if (reviewsCount > 0 && ratingValue != null) {
      ratingSubtitle =
          '${ratingValue.toStringAsFixed(1)} ($reviewsCount reviews)';
    } else if (ratingValue != null && ratingValue > 0) {
      ratingSubtitle = '${ratingValue.toStringAsFixed(1)} • Buyer rating';
    } else {
      ratingSubtitle = 'No reviews yet';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isOwner ? 'Posted By (You)' : 'Buyer Information',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (!isOwner)
              TextButton.icon(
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
                    builder: (_) => RatingDialog(
                      reviewerId: user.id,
                      revieweeId: buyerId,
                      orderId: null,
                    ),
                  );
                },
                icon: const Icon(Icons.star_rate_rounded, size: 16),
                label: const Text('Rate Buyer'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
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
                builder: (_) => ReviewsListSheet(userId: buyerId),
              );
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.25),
                        width: 1.5,
                      ),
                    ),
                    child: (avatarUrl != null && avatarUrl.isNotEmpty)
                        ? ProductImageView(
                            imageUrl: avatarUrl,
                            width: 52,
                            height: 52,
                            fit: BoxFit.cover,
                            borderRadius: BorderRadius.circular(26),
                            fallbackIcon: Icons.person,
                          )
                        : CircleAvatar(
                            radius: 25,
                            backgroundColor:
                                AppColors.primary.withValues(alpha: 0.12),
                            child: Text(
                              displayName.isNotEmpty
                                  ? displayName[0].toUpperCase()
                                  : 'B',
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            if (ratingValue != null && ratingValue > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.star_rounded,
                                      color: Colors.amber,
                                      size: 15,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      ratingValue.toStringAsFixed(1),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.amber.shade900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        if ((district != null && district.isNotEmpty) ||
                            (phone != null && phone.isNotEmpty)) ...[
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              if (district != null && district.isNotEmpty)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.location_on_outlined,
                                      size: 14,
                                      color: Colors.grey[600],
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      district,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ],
                                ),
                              if (phone != null && phone.isNotEmpty)
                                GestureDetector(
                                  onTap: () {
                                    Clipboard.setData(
                                      ClipboardData(text: phone),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Copied phone ($phone) to clipboard',
                                        ),
                                      ),
                                    );
                                  },
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.phone_outlined,
                                        size: 14,
                                        color: AppColors.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        phone,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Icon(
                              Icons.star,
                              color: Theme.of(context).colorScheme.secondary,
                              size: 15,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              ratingSubtitle,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[700],
                              ),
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

  // ─── Segmented Trading Options (Matching ProductDetailsScreen) ──────────────

  Widget _buildBothTradeModeSection(
    BuildContext context, {
    required bool isOwner,
    required List<DemandOffer> offers,
    required DemandOffer? myOffer,
    required List<Negotiation> negotiations,
    required NumberFormat currencyFormat,
    required NumberFormat unitFormat,
    required DemandProvider demandProvider,
    required NegotiationProvider? negotiationProvider,
  }) {
    final offerCount = isOwner ? offers.length : (_demand.offersCount ?? 0);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.swap_horiz_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trading Options',
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      Text(
                        isOwner
                            ? 'Review competing supply offers or negotiate directly with farmers'
                            : 'Submit a competitive supply offer or negotiate directly with the buyer',
                        style: TextStyle(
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              height: 44,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: TabBar(
                controller: _tradeTabController,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelColor: AppColors.primary,
                unselectedLabelColor: Colors.grey.shade600,
                labelStyle: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
                unselectedLabelStyle: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
                tabs: [
                  Tab(text: 'Offers ($offerCount)'),
                  Tab(text: 'Negotiations (${negotiations.length})'),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _selectedTradeTabIndex == 0
                  ? KeyedSubtree(
                      key: const ValueKey('demand_tab_offers'),
                      child: _buildOffersSection(
                        context,
                        isOwner: isOwner,
                        offers: offers,
                        myOffer: myOffer,
                        currencyFormat: currencyFormat,
                        unitFormat: unitFormat,
                        demandProvider: demandProvider,
                        embedded: true,
                      ),
                    )
                  : KeyedSubtree(
                      key: const ValueKey('demand_tab_negotiations'),
                      child: _buildNegotiationsSection(
                        context,
                        isOwner: isOwner,
                        negotiations: negotiations,
                        currencyFormat: currencyFormat,
                        negotiationProvider: negotiationProvider,
                        embedded: true,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Offers Section (Owner + Farmer views) ──────────────────────────────────

  Widget _buildOffersSection(
    BuildContext context, {
    required bool isOwner,
    required List<DemandOffer> offers,
    required DemandOffer? myOffer,
    required NumberFormat currencyFormat,
    required NumberFormat unitFormat,
    required DemandProvider demandProvider,
    bool embedded = false,
  }) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!embedded) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Supply Offers',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (isOwner && offers.isNotEmpty)
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DemandOffersScreen(demand: _demand),
                      ),
                    ).then((_) => _refreshAll());
                  },
                  child: const Text('Manage All'),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (isOwner)
          _buildOwnerOffersContent(
            context,
            offers: offers,
            currencyFormat: currencyFormat,
            unitFormat: unitFormat,
            demandProvider: demandProvider,
          )
        else
          _buildFarmerOfferContent(
            context,
            myOffer: myOffer,
            currencyFormat: currencyFormat,
            unitFormat: unitFormat,
          ),
      ],
    );

    if (embedded) return content;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: content,
    );
  }

  Widget _buildOwnerOffersContent(
    BuildContext context, {
    required List<DemandOffer> offers,
    required NumberFormat currencyFormat,
    required NumberFormat unitFormat,
    required DemandProvider demandProvider,
  }) {
    if (demandProvider.isOffersLoading && offers.isEmpty) {
      return const BidListShimmer(itemCount: 2);
    }

    if (offers.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Icon(Icons.local_offer_outlined,
                size: 36, color: Colors.grey.shade400),
            const SizedBox(height: 8),
            Text(
              'No farmer offers received yet',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Verified farmers can see your demand and submit supply offers here.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    final lowest = offers.first.offerPrice;
    final avg = offers.fold<double>(0, (s, o) => s + o.offerPrice) / offers.length;
    final maxSavings = (_demand.callingPrice - lowest) * _demand.quantity;
    final displayed = _showAllOffers ? offers : offers.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Best / Average / Savings summary strip
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFE8F5E9),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFA5D6A7)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Best Offer',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade700)),
                    Text(
                      '${unitFormat.format(lowest)}/kg',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Average',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade700)),
                    Text(
                      '${unitFormat.format(avg)}/kg',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Max Savings',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade700)),
                    Text(
                      maxSavings > 0
                          ? currencyFormat.format(maxSavings)
                          : 'On Target',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ...displayed.asMap().entries.map((entry) {
          final idx = entry.key;
          final offer = entry.value;
          final farmerName = offer.farmer?.name.isNotEmpty == true
              ? offer.farmer!.name
              : 'Verified Farmer';
          final totalOffer = offer.offerPrice * _demand.quantity;
          final isFulfilled = _demand.status == DemandStatus.fulfilled;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: idx == 0
                    ? AppColors.primary.withValues(alpha: 0.5)
                    : Colors.grey.shade200,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                      child: Text(
                        farmerName[0].toUpperCase(),
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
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
                                  farmerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                              if (idx == 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'BEST',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (offer.farmer?.district != null &&
                              offer.farmer!.district!.isNotEmpty)
                            Text(
                              offer.farmer!.district!,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.grey.shade600,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${unitFormat.format(offer.offerPrice)}/kg',
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                        Text(
                          currencyFormat.format(totalOffer),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (offer.note != null && offer.note!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    offer.note!.trim(),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (offer.farmer?.phone != null &&
                        offer.farmer!.phone!.isNotEmpty) ...[
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: offer.farmer!.phone!),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Copied $farmerName\'s phone (${offer.farmer!.phone}) to clipboard',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.phone_outlined, size: 15),
                        label: const Text('Call'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          minimumSize: Size.zero,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: isFulfilled
                            ? null
                            : () => _showAcceptOfferModal(
                                  offer: offer,
                                  farmerName: farmerName,
                                  totalPrice: totalOffer,
                                  currencyFormat: currencyFormat,
                                  unitFormat: unitFormat,
                                ),
                        icon: const Icon(Icons.check_circle_outline, size: 16),
                        label: Text(
                          isFulfilled ? 'Fulfilled' : 'Accept Offer',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
        if (offers.length > 3)
          Center(
            child: TextButton(
              onPressed: () =>
                  setState(() => _showAllOffers = !_showAllOffers),
              child: Text(
                _showAllOffers
                    ? 'Show fewer offers'
                    : 'Show all ${offers.length} offers',
              ),
            ),
          ),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DemandOffersScreen(demand: _demand),
                ),
              ).then((_) => _refreshAll());
            },
            icon: const Icon(Icons.compare_arrows_rounded, size: 16),
            label: const Text('Compare & Sort All Offers'),
          ),
        ),
      ],
    );
  }

  Widget _buildFarmerOfferContent(
    BuildContext context, {
    required DemandOffer? myOffer,
    required NumberFormat currencyFormat,
    required NumberFormat unitFormat,
  }) {
    final isActive = _demand.status == DemandStatus.active;
    final offersCount = _demand.offersCount ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (myOffer != null) ...[
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5E9),
              borderRadius: BorderRadius.circular(14),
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
                            color: AppColors.primary, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          'Your Active Supply Offer',
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${unitFormat.format(myOffer.offerPrice)}/KG',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Total value: ${currencyFormat.format(myOffer.offerPrice * _demand.quantity)} for ${_demand.quantity.toStringAsFixed(0)} KG',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade800,
                  ),
                ),
                if (myOffer.note != null && myOffer.note!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    myOffer.note!.trim(),
                    style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                  ),
                ],
              ],
            ),
          ),
        ] else ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                const Icon(Icons.local_shipping_outlined,
                    size: 32, color: AppColors.primary),
                const SizedBox(height: 8),
                Text(
                  offersCount > 0
                      ? '$offersCount competing ${offersCount == 1 ? 'offer' : 'offers'} submitted'
                      : 'Be the first farmer to submit an offer',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Submit your best price per KG to fulfill this buyer\'s request. No wallet balance is locked for farmers.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ],
        if (isActive)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _openSubmitOfferSheet(context),
              icon: Icon(
                myOffer != null
                    ? Icons.edit_note_rounded
                    : Icons.local_offer_outlined,
                size: 18,
              ),
              label: Text(
                myOffer != null
                    ? 'Update Supply Offer'
                    : 'Submit Offer to Supply',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
      ],
    );
  }

  // ─── Negotiations Section (Demand Negotiations) ─────────────────────────────

  Widget _buildNegotiationsSection(
    BuildContext context, {
    required bool isOwner,
    required List<Negotiation> negotiations,
    required NumberFormat currencyFormat,
    required NegotiationProvider? negotiationProvider,
    bool embedded = false,
  }) {
    final displayed =
        _showAllNegotiations ? negotiations : negotiations.take(3).toList();
    final isActive = _demand.status == DemandStatus.active;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!embedded) ...[
          Text(
            'Price Negotiations',
            style: GoogleFonts.outfit(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (negotiationProvider?.isLoading == true && negotiations.isEmpty)
          const NegotiationListShimmer(itemCount: 2)
        else if (negotiations.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                Icon(Icons.forum_outlined,
                    size: 34, color: Colors.grey.shade400),
                const SizedBox(height: 8),
                Text(
                  'No active negotiations yet',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isOwner
                      ? 'When farmers initiate a direct price negotiation on this demand, you can counter, accept, or reject right here.'
                      : 'Discuss custom pricing, partial quantities, or delivery terms directly with the buyer.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                if (!isOwner && isActive) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => _showStartNegotiationSheet(context),
                    icon: const Icon(Icons.handshake_outlined, size: 16),
                    label: const Text('Start Negotiation'),
                  ),
                ],
              ],
            ),
          )
        else ...[
          ...displayed.map((neg) => _buildNegotiationCard(
                context,
                neg,
                isOwner: isOwner,
                currencyFormat: currencyFormat,
              )),
          if (negotiations.length > 3)
            Center(
              child: TextButton(
                onPressed: () => setState(
                  () => _showAllNegotiations = !_showAllNegotiations,
                ),
                child: Text(
                  _showAllNegotiations
                      ? 'Show fewer negotiations'
                      : 'Show all ${negotiations.length} negotiations',
                ),
              ),
            ),
        ],
      ],
    );

    if (embedded) return content;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: content,
    );
  }

  Widget _buildNegotiationCard(
    BuildContext context,
    Negotiation neg, {
    required bool isOwner,
    required NumberFormat currencyFormat,
  }) {
    final counterpartyName = isOwner
        ? (neg.farmerName?.isNotEmpty == true ? neg.farmerName! : 'Farmer')
        : (neg.buyerName?.isNotEmpty == true ? neg.buyerName! : 'Buyer');
    final price =
        neg.latestOffer?.amount ?? neg.counterPrice ?? neg.offerPrice ?? 0.0;
    final qty = neg.quantity ?? neg.latestOffer?.quantity ?? _demand.quantity;
    final isOpen = neg.status == NegotiationStatus.pending ||
        neg.status == NegotiationStatus.countered;
    final isBusy = _busyNegotiationIds.contains(neg.id);

    Color statusColor;
    switch (neg.status) {
      case NegotiationStatus.accepted:
        statusColor = AppColors.primary;
        break;
      case NegotiationStatus.rejected:
        statusColor = AppColors.error;
        break;
      case NegotiationStatus.countered:
        statusColor = Colors.blue.shade700;
        break;
      case NegotiationStatus.pending:
        statusColor = Colors.orange.shade800;
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => NegotiationDetailsScreen(
                negotiationId: neg.id,
                initialNegotiation: neg,
              ),
            ),
          ).then((_) => _refreshAll());
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: statusColor.withValues(alpha: 0.12),
                    child: Text(
                      counterpartyName[0].toUpperCase(),
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          counterpartyName,
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                          ),
                        ),
                        Text(
                          '${currencyFormat.format(price)}/KG • ${qty.toStringAsFixed(0)} KG',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      neg.status.name.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              if (neg.message != null && neg.message!.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    neg.message!.trim(),
                    style: TextStyle(fontSize: 12.5, color: Colors.grey.shade800),
                  ),
                ),
              ],
              if (isOpen) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: isBusy
                            ? null
                            : () => _showCounterOfferSheet(context, neg),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: const Text('Counter', style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: isBusy
                            ? null
                            : () => _handleAcceptNegotiation(neg),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: isBusy
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Accept', style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Decline',
                      onPressed: isBusy
                          ? null
                          : () => _handleRejectNegotiation(neg),
                      icon: const Icon(Icons.close_rounded,
                          color: AppColors.error, size: 20),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ─── Sticky Bottom Action Bar (Matching ProductDetailsScreen) ───────────────

  Widget _buildBottomActionBar(
    BuildContext context, {
    required bool isOwner,
    required DemandOffer? myOffer,
    required List<DemandOffer> offers,
    required List<Negotiation> negotiations,
  }) {
    final isActive = _demand.status == DemandStatus.active;
    final currentUserId = context.read<AuthProvider>().currentUser?.id;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: isOwner
            ? Row(
                children: [
                  if (isActive) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _handleEditDemand,
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 50),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DemandOffersScreen(demand: _demand),
                          ),
                        ).then((_) => _refreshAll());
                      },
                      icon: const Icon(Icons.local_offer_outlined, size: 18),
                      label: Text(
                        offers.isNotEmpty
                            ? 'Manage Offers (${offers.length})'
                            : 'View Offers',
                      ),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              )
            : !isActive
                ? SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: null,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                      ),
                      child: Text(
                        _demand.status == DemandStatus.fulfilled
                            ? 'Demand Fulfilled'
                            : 'Demand Expired',
                      ),
                    ),
                  )
                : Builder(
                    builder: (_) {
                      final activeNeg = _findActiveUserNegotiation(
                        negotiations,
                        currentUserId,
                      );
                      final canCounter = activeNeg != null &&
                          (activeNeg.status == NegotiationStatus.pending ||
                              activeNeg.status == NegotiationStatus.countered);
                      final isAccepted = activeNeg != null &&
                          activeNeg.status == NegotiationStatus.accepted;

                      return Row(
                        children: [
                          if (_demand.tradeType != TradeType.auction)
                            Expanded(
                              child: canCounter
                                  ? ElevatedButton.icon(
                                      onPressed: () => _showCounterOfferSheet(
                                        context,
                                        activeNeg,
                                      ),
                                      icon: const Icon(
                                        Icons.swap_horiz_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Counter'),
                                      style: ElevatedButton.styleFrom(
                                        minimumSize: const Size(0, 50),
                                        backgroundColor: const Color(0xFF1565C0),
                                        foregroundColor: Colors.white,
                                      ),
                                    )
                                  : isAccepted
                                      ? OutlinedButton.icon(
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    NegotiationDetailsScreen(
                                                  negotiationId: activeNeg.id,
                                                  initialNegotiation: activeNeg,
                                                ),
                                              ),
                                            ).then((_) => _refreshAll());
                                          },
                                          icon: const Icon(
                                            Icons.check_circle_outline,
                                            size: 18,
                                          ),
                                          label: const Text('View Deal'),
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(0, 50),
                                          ),
                                        )
                                      : OutlinedButton.icon(
                                          onPressed: () =>
                                              _showStartNegotiationSheet(
                                            context,
                                          ),
                                          icon: const Icon(
                                            Icons.handshake_outlined,
                                            size: 18,
                                          ),
                                          label: const Text('Negotiate'),
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(0, 50),
                                          ),
                                        ),
                            ),
                          if (_demand.tradeType == TradeType.both)
                            const SizedBox(width: 12),
                          if (_demand.tradeType != TradeType.negotiation)
                            Expanded(
                              flex: 2,
                              child: ElevatedButton.icon(
                                onPressed: () => _openSubmitOfferSheet(context),
                                icon: Icon(
                                  myOffer != null
                                      ? Icons.edit_note_rounded
                                      : Icons.local_shipping_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  myOffer != null
                                      ? 'Update Offer'
                                      : 'Offer to Supply',
                                ),
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(0, 50),
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
      ),
    );
  }

  // ─── Action Handlers ────────────────────────────────────────────────────────

  Future<void> _openSubmitOfferSheet(BuildContext context) async {
    final ok = await AuthGuard.ensureAuthenticated(
      context,
      requiredRole: UserRole.farmer,
      actionName: 'submit an offer to supply',
    );
    if (!ok || !context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SubmitDemandOfferSheet(
        demand: _demand,
        onOfferSubmitted: _refreshAll,
      ),
    );
  }

  Future<void> _showStartNegotiationSheet(BuildContext context) async {
    final ok = await AuthGuard.ensureAuthenticated(
      context,
      requiredRole: UserRole.farmer,
      actionName: 'negotiate on this demand',
    );
    if (!ok || !context.mounted) return;

    final priceController = TextEditingController(
      text: _demand.callingPrice.toStringAsFixed(0),
    );
    final qtyController = TextEditingController(
      text: _demand.quantity.toStringAsFixed(0),
    );
    final noteController = TextEditingController();
    bool submitting = false;
    String? localError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            top: 24,
            left: 20,
            right: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Negotiate Demand',
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed:
                        submitting ? null : () => Navigator.pop(sheetCtx),
                  ),
                ],
              ),
              Text(
                '${_demand.productName} • Target: ৳${_demand.callingPrice.toStringAsFixed(0)}/KG',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
              if (localError != null) ...[
                const SizedBox(height: 8),
                Text(
                  localError!,
                  style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: priceController,
                enabled: !submitting,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  prefixText: '৳ ',
                  labelText: 'Proposed Price (per KG)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyController,
                enabled: !submitting,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  suffixText: 'KG',
                  labelText: 'Supply Quantity',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                enabled: !submitting,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Message / Terms (Optional)',
                  hintText: 'Share harvest quality, delivery schedule, etc.',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          final amount =
                              double.tryParse(priceController.text.trim());
                          final qty = double.tryParse(qtyController.text.trim());
                          if (amount == null || amount <= 0) {
                            setSheetState(
                              () => localError = 'Enter a valid price per KG.',
                            );
                            return;
                          }
                          setSheetState(() {
                            submitting = true;
                            localError = null;
                          });
                          try {
                            final token = await _resolveToken();
                            if (!mounted) return;
                            final user =
                                this.context.read<AuthProvider>().currentUser;
                            await this
                                .context
                                .read<NegotiationProvider>()
                                .createNegotiation(
                                  request: CreateNegotiationRequestModel(
                                    demandId: _demand.id,
                                    buyerId: _demand.buyerId,
                                    farmerId: user?.id,
                                    amount: amount,
                                    quantity: qty,
                                    note: noteController.text.trim(),
                                  ),
                                  productName: _demand.productName,
                                  buyerName: user?.name,
                                  token: token,
                                );
                            if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Negotiation started!'),
                                backgroundColor: AppColors.primary,
                              ),
                            );
                            await _fetchNegotiations(token: token);
                          } catch (e) {
                            setSheetState(() {
                              submitting = false;
                              localError =
                                  e.toString().replaceFirst('Exception: ', '');
                            });
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Send Proposal'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCounterOfferSheet(
    BuildContext context,
    Negotiation neg,
  ) async {
    final initialPrice =
        neg.latestOffer?.amount ?? neg.counterPrice ?? neg.offerPrice;
    final priceController = TextEditingController(
      text: initialPrice != null ? initialPrice.toStringAsFixed(0) : '',
    );
    final qtyController = TextEditingController(
      text: (neg.quantity ?? _demand.quantity).toStringAsFixed(0),
    );
    final noteController = TextEditingController();
    bool submitting = false;
    String? localError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            top: 24,
            left: 20,
            right: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Submit Counter Offer',
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed:
                        submitting ? null : () => Navigator.pop(sheetCtx),
                  ),
                ],
              ),
              if (localError != null) ...[
                const SizedBox(height: 8),
                Text(
                  localError!,
                  style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: priceController,
                enabled: !submitting,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  prefixText: '৳ ',
                  labelText: 'Counter Price (per KG)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyController,
                enabled: !submitting,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  suffixText: 'KG',
                  labelText: 'Quantity',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                enabled: !submitting,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Note (Optional)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          final amount =
                              double.tryParse(priceController.text.trim());
                          final qty = double.tryParse(qtyController.text.trim());
                          if (amount == null || amount <= 0) {
                            setSheetState(
                              () => localError = 'Enter a valid offer price.',
                            );
                            return;
                          }
                          setSheetState(() {
                            submitting = true;
                            localError = null;
                          });
                          try {
                            final token = await _resolveToken();
                            if (!mounted) return;
                            final user =
                                this.context.read<AuthProvider>().currentUser;
                            await this
                                .context
                                .read<NegotiationProvider>()
                                .submitOffer(
                                  negotiationId: neg.id,
                                  amount: amount,
                                  quantity: qty,
                                  note: noteController.text.trim(),
                                  senderId: user?.id,
                                  token: token,
                                );
                            if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Counter offer sent!'),
                                backgroundColor: AppColors.primary,
                              ),
                            );
                            await _fetchNegotiations(token: token);
                          } catch (e) {
                            setSheetState(() {
                              submitting = false;
                              localError =
                                  e.toString().replaceFirst('Exception: ', '');
                            });
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Send Counter Offer'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleAcceptNegotiation(Negotiation neg) async {
    setState(() => _busyNegotiationIds.add(neg.id));
    try {
      final token = await _resolveToken();
      if (!mounted) return;
      final authProvider = context.read<AuthProvider>();
      final user = authProvider.currentUser;
      final isFarmer = user?.id == neg.farmerId;
      await context.read<NegotiationProvider>().acceptNegotiationDeal(
            negotiationId: neg.id,
            senderId: user?.id,
            actedByFarmer: isFarmer,
            buyerId: neg.buyerId,
            farmerId: neg.farmerId,
            productName: _demand.productName,
            requiredAmount: neg.totalAmount,
            token: token,
          );
      if (!mounted) return;
      try {
        final orderProv = context.read<OrderProvider>();
        orderProv
            .fetchWalletBalance(token: token, authProvider: authProvider)
            .ignore();
        orderProv.fetchMyOrders(token: token).ignore();
      } catch (_) {}
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Negotiation accepted & order confirmed!'),
          backgroundColor: AppColors.primary,
        ),
      );
      await _refreshAll();
    } catch (e) {
      if (!mounted) return;
      final err = e.toString().replaceFirst('Exception: ', '');
      if (NotificationService.isInsufficientBalanceError(err) &&
          _isOwner(context.read<AuthProvider>().currentUser)) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => WalletScreen(requiredAmount: neg.totalAmount),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyNegotiationIds.remove(neg.id));
      }
    }
  }

  Future<void> _handleRejectNegotiation(Negotiation neg) async {
    setState(() => _busyNegotiationIds.add(neg.id));
    try {
      final token = await _resolveToken();
      if (!mounted) return;
      final user = context.read<AuthProvider>().currentUser;
      await context.read<NegotiationProvider>().rejectNegotiationDeal(
            negotiationId: neg.id,
            senderId: user?.id,
            actedByFarmer: user?.id == neg.farmerId,
            token: token,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Negotiation declined.')),
      );
      await _fetchNegotiations(token: token);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _busyNegotiationIds.remove(neg.id));
      }
    }
  }

  Future<void> _showAcceptOfferModal({
    required DemandOffer offer,
    required String farmerName,
    required double totalPrice,
    required NumberFormat currencyFormat,
    required NumberFormat unitFormat,
  }) async {
    final authProvider = context.read<AuthProvider>();
    OrderProvider? orderProvider;
    try {
      orderProvider = context.read<OrderProvider>();
      orderProvider
          .fetchWalletBalance(
            token: authProvider.token,
            authProvider: authProvider,
          )
          .ignore();
    } catch (_) {}

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final liveAuth = sheetCtx.watch<AuthProvider>();
        double available = liveAuth.walletBalance;
        try {
          available =
              sheetCtx.watch<OrderProvider>().walletBalance?.availableBalance ??
                  liveAuth.walletBalance;
        } catch (_) {}
        final insufficient = available < totalPrice;

        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Confirm Supplier & Lock Escrow',
                style: GoogleFonts.outfit(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    _modalRow('Farmer', farmerName),
                    const Divider(height: 14),
                    _modalRow('Rate', '${unitFormat.format(offer.offerPrice)}/KG'),
                    const Divider(height: 14),
                    _modalRow(
                      'Quantity',
                      '${NumberFormat('#,##0').format(_demand.quantity)} KG',
                    ),
                    const Divider(height: 14),
                    _modalRow(
                      'Total Escrow Amount',
                      currencyFormat.format(totalPrice),
                      highlight: true,
                    ),
                    const Divider(height: 14),
                    _modalRow(
                      'Available Balance',
                      currencyFormat.format(available),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(sheetCtx),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: insufficient
                            ? Colors.orange.shade700
                            : AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        Navigator.pop(sheetCtx);
                        if (insufficient) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  DepositScreen(initialAmount: totalPrice - available),
                            ),
                          ).then((_) => _refreshAll());
                          return;
                        }
                        try {
                          final token = await _resolveToken();
                          if (!mounted) return;
                          await context.read<DemandProvider>().acceptDemandOffer(
                                demandId: _demand.id,
                                offerId: offer.id,
                                token: token,
                              );
                          if (!mounted) return;
                          setState(() {
                            _fetchedDemand = _demand.copyWith(
                              status: DemandStatus.fulfilled,
                            );
                          });
                          orderProvider
                              ?.fetchWalletBalance(
                                token: token,
                                authProvider: authProvider,
                              )
                              .ignore();
                          orderProvider?.fetchMyOrders(token: token).ignore();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Offer accepted! Order created with $farmerName.',
                              ),
                              backgroundColor: AppColors.primary,
                            ),
                          );
                          await _refreshAll();
                        } catch (e) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                e.toString().replaceFirst('Exception: ', ''),
                              ),
                              backgroundColor: AppColors.error,
                            ),
                          );
                        }
                      },
                      child: Text(
                        insufficient
                            ? 'Add Funds to Wallet'
                            : 'Confirm & Place Order',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _modalRow(String label, String value, {bool highlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: highlight ? AppColors.textPrimary : AppColors.textSecondary,
            fontWeight: highlight ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: highlight ? 15 : 13,
            fontWeight: highlight ? FontWeight.bold : FontWeight.w600,
            color: highlight ? AppColors.primary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Future<void> _handleEditDemand() async {
    final updated = await Navigator.push<DemandPost?>(
      context,
      MaterialPageRoute(
        builder: (_) => PostDemandScreen(existingDemand: _demand),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _fetchedDemand = updated);
      await _refreshAll();
    }
  }

  Future<void> _confirmDeleteDemand() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Demand'),
        content: Text(
          'Are you sure you want to delete "${_demand.productName}"? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final token = await _resolveToken();
      if (!mounted) return;
      await context.read<DemandProvider>().deleteDemand(
            demandId: _demand.id,
            token: token,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Demand deleted successfully.'),
          backgroundColor: AppColors.primary,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }
}
