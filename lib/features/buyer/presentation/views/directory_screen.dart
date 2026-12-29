import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/app_shimmer.dart';
import '../../../../core/presentation/widgets/custom_search_bar.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../../core/presentation/widgets/reviews_list_sheet.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../state/demand_provider.dart';

enum _VerificationFilter { all, verified, nonVerified }

class DirectoryScreen extends StatefulWidget {
  final bool showBuyers;

  const DirectoryScreen({super.key, this.showBuyers = false});

  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  List<DirectoryUser> _users = [];
  bool _isLoading = true;
  String? _error;
  String _searchQuery = '';
  _VerificationFilter _verificationFilter = _VerificationFilter.all;
  bool _isFilterExpanded = false;

  int get _activeFilterCount =>
      _verificationFilter != _VerificationFilter.all ? 1 : 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDirectory());
  }

  Future<void> _loadDirectory() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      String? token;
      try {
        token = context.read<AuthProvider>().token;
      } catch (_) {}
      if (token == null || token.isEmpty) {
        try {
          token = await StorageService().getAccessToken();
        } catch (_) {}
      }
      if (!mounted) return;

      final repo = context.read<DemandProvider>().buyerRepository;
      final bool? isVerifiedParam = switch (_verificationFilter) {
        _VerificationFilter.all => null,
        _VerificationFilter.verified => true,
        _VerificationFilter.nonVerified => false,
      };
      final fetched = await repo.getDirectoryUsers(
        fetchBuyers: widget.showBuyers,
        search: _searchQuery.trim().isNotEmpty ? _searchQuery.trim() : null,
        isVerified: isVerifiedParam,
        page: 1,
        limit: 40,
        token: token,
      );
      if (!mounted) return;
      setState(() {
        _users = fetched;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.showBuyers ? 'Verified Buyers' : 'Verified Farmers';
    final filtered = _users.where((u) {
      final q = _searchQuery.trim().toLowerCase();
      final matchesSearch = q.isEmpty ||
          u.name.toLowerCase().contains(q) ||
          (u.district?.toLowerCase().contains(q) ?? false) ||
          u.phone.toLowerCase().contains(q);
      final matchesVerified = switch (_verificationFilter) {
        _VerificationFilter.all => true,
        _VerificationFilter.verified => u.isVerified,
        _VerificationFilter.nonVerified => !u.isVerified,
      };
      return matchesSearch && matchesVerified;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(
        title: Text(
          title,
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: CustomSearchBar(
                        hintText: widget.showBuyers
                            ? 'Search buyers by name, district, or phone...'
                            : 'Search farmers by name, district, or phone...',
                        onChanged: (v) => setState(() => _searchQuery = v),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _buildFilterToggleButton(),
                  ],
                ),
                AnimatedCrossFade(
                  firstChild: const SizedBox(width: double.infinity, height: 0),
                  secondChild: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Verification Status',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              '${filtered.length} ${widget.showBuyers ? 'buyers' : 'farmers'}',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _buildVerificationChip(
                              label: 'All',
                              value: _VerificationFilter.all,
                            ),
                            _buildVerificationChip(
                              label: 'Verified',
                              value: _VerificationFilter.verified,
                            ),
                            _buildVerificationChip(
                              label: 'Non Verified',
                              value: _VerificationFilter.nonVerified,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  crossFadeState: _isFilterExpanded
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 220),
                  sizeCurve: Curves.easeOutCubic,
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _loadDirectory,
              child: _isLoading && _users.isEmpty
                  ? const DirectoryListShimmer(itemCount: 6)
                  : _error != null && _users.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 80),
                            EmptyStateWidget(
                              icon: Icons.people_outline_rounded,
                              title: 'Could not load directory',
                              subtitle: _error!,
                              action: ElevatedButton(
                                onPressed: _loadDirectory,
                                child: const Text('Retry'),
                              ),
                            ),
                          ],
                        )
                      : filtered.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                const SizedBox(height: 80),
                                EmptyStateWidget(
                                  icon: Icons.person_search_outlined,
                                  title: widget.showBuyers
                                      ? 'No Buyers Found'
                                      : 'No Farmers Found',
                                  subtitle:
                                      'Try adjusting your search or filter criteria.',
                                ),
                              ],
                            )
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(16),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) =>
                                  _buildUserCard(context, filtered[index]),
                            ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerificationChip({
    required String label,
    required _VerificationFilter value,
  }) {
    final selected = _verificationFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        if (_verificationFilter == value) return;
        setState(() => _verificationFilter = value);
        _loadDirectory();
      },
      selectedColor: AppColors.primary,
      backgroundColor: Colors.grey.shade100,
      side: BorderSide(
        color: selected ? AppColors.primary : Colors.grey.shade300,
      ),
      labelStyle: GoogleFonts.outfit(
        fontSize: 12,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        color: selected ? Colors.white : AppColors.textPrimary,
      ),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildFilterToggleButton() {
    final activeCount = _activeFilterCount;
    final highlighted = _isFilterExpanded || activeCount > 0;

    return Tooltip(
      message: _isFilterExpanded ? 'Hide Filters' : 'Show Filters',
      child: Material(
        color: highlighted ? AppColors.primary : const Color(0xFFF4F6F8),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () => setState(() => _isFilterExpanded = !_isFilterExpanded),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: highlighted ? AppColors.primary : Colors.grey.shade300,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  _isFilterExpanded
                      ? Icons.filter_list_off_rounded
                      : Icons.tune_rounded,
                  size: 21,
                  color: highlighted ? Colors.white : AppColors.textPrimary,
                ),
                if (!_isFilterExpanded && activeCount > 0)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Text(
                        '$activeCount',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUserCard(BuildContext context, DirectoryUser user) {
    final isBuyer = user.role == UserRole.buyer;
    final roleLabel = isBuyer ? 'BUYER' : 'FARMER';
    final roleColor = isBuyer ? const Color(0xFF0284C7) : AppColors.primary;
    final roleBg =
        isBuyer ? const Color(0xFFE0F2FE) : const Color(0xFFE8F5E9);

    final locationText = (user.district != null && user.district!.isNotEmpty)
        ? user.district!
        : (user.address != null && user.address!.isNotEmpty)
        ? user.address!
        : 'Location not set';
    final hasLocation =
        (user.district != null && user.district!.isNotEmpty) ||
        (user.address != null && user.address!.isNotEmpty);

    final ratingText = user.rating > 0
        ? (user.ratingCount > 0
              ? '${user.rating.toStringAsFixed(1)} (${user.ratingCount})'
              : user.rating.toStringAsFixed(1))
        : 'New';

    final memberSinceText = user.createdAt != null
        ? DateFormat('MMM yyyy').format(user.createdAt!.toLocal())
        : null;

    final kycLabel = user.isVerified
        ? 'Verified'
        : (user.nidVerified ? 'NID OK' : 'Pending');
    final kycColor = user.isVerified
        ? const Color(0xFF16A34A)
        : (user.nidVerified
              ? const Color(0xFF0284C7)
              : const Color(0xFFD97706));

    void openReviews() {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => ReviewsListSheet(userId: user.id),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E9EE)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: openReviews,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── 1. Header: Avatar + Identity + Role/Status Badges ──────
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: roleBg,
                            border: Border.all(
                              color: roleColor.withValues(alpha: 0.28),
                              width: 1.6,
                            ),
                          ),
                          child: ClipOval(
                            child: (user.avatarUrl != null &&
                                    user.avatarUrl!.isNotEmpty)
                                ? ProductImageView(
                                    imageUrl: user.avatarUrl!,
                                    width: 56,
                                    height: 56,
                                    fit: BoxFit.cover,
                                    borderRadius: BorderRadius.circular(28),
                                    fallbackIcon: Icons.person,
                                  )
                                : Center(
                                    child: Text(
                                      user.name.isNotEmpty
                                          ? user.name[0].toUpperCase()
                                          : 'U',
                                      style: GoogleFonts.outfit(
                                        fontSize: 22,
                                        fontWeight: FontWeight.bold,
                                        color: roleColor,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        if (user.isVerified)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.verified_rounded,
                                size: 16,
                                color: Color(0xFF16A34A),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  user.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF0F172A),
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: roleBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  roleLabel,
                                  style: GoogleFonts.outfit(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: roleColor,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: hasLocation
                                    ? AppColors.primary
                                    : Colors.grey.shade400,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  locationText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontSize: 12.5,
                                    color: hasLocation
                                        ? const Color(0xFF475569)
                                        : Colors.grey.shade500,
                                    fontWeight: hasLocation
                                        ? FontWeight.w500
                                        : FontWeight.w400,
                                    fontStyle: hasLocation
                                        ? FontStyle.normal
                                        : FontStyle.italic,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (user.email != null && user.email!.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(
                                  Icons.email_outlined,
                                  size: 13,
                                  color: Colors.grey.shade500,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    user.email!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      fontSize: 11.5,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ── 2. Structured Metrics Strip ────────────────────────────
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEEF2F6)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildCardStat(
                          icon: Icons.star_rounded,
                          iconColor: const Color(0xFFF59E0B),
                          label: 'Rating',
                          value: ratingText,
                        ),
                      ),
                      _statDivider(),
                      Expanded(
                        child: _buildCardStat(
                          icon: user.isVerified
                              ? Icons.verified_user_rounded
                              : Icons.pending_actions_rounded,
                          iconColor: kycColor,
                          label: 'Status',
                          value: kycLabel,
                          valueColor: kycColor,
                        ),
                      ),
                      _statDivider(),
                      Expanded(
                        child: user.totalListings != null
                            ? _buildCardStat(
                                icon: isBuyer
                                    ? Icons.campaign_outlined
                                    : Icons.inventory_2_outlined,
                                iconColor: const Color(0xFF2563EB),
                                label: isBuyer ? 'Demands' : 'Listings',
                                value: '${user.totalListings}',
                              )
                            : (user.totalOrders != null
                                  ? _buildCardStat(
                                      icon: Icons.receipt_long_outlined,
                                      iconColor: const Color(0xFF7C3AED),
                                      label: 'Orders',
                                      value: '${user.totalOrders}',
                                    )
                                  : _buildCardStat(
                                      icon: Icons.calendar_today_outlined,
                                      iconColor: const Color(0xFF64748B),
                                      label: 'Joined',
                                      value: memberSinceText ?? 'Member',
                                    )),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // ── 3. Footer: Phone Copy & View Reviews Action ────────────
                Row(
                  children: [
                    if (user.phone.isNotEmpty)
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: user.phone));
                            HapticFeedback.lightImpact();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                behavior: SnackBarBehavior.floating,
                                backgroundColor: AppColors.primary,
                                duration: const Duration(seconds: 2),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                content: Row(
                                  children: [
                                    const Icon(
                                      Icons.check_circle_outline_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Copied ${user.name}\'s phone (${user.phone})',
                                        style: GoogleFonts.outfit(
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.07),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.phone_outlined,
                                  size: 15,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    user.phone,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.copy_rounded,
                                  size: 13,
                                  color:
                                      AppColors.primary.withValues(alpha: 0.75),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      const Spacer(),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Reviews',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 11,
                            color: Color(0xFF475569),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statDivider() {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: const Color(0xFFE2E8F0),
    );
  }

  Widget _buildCardStat({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: iconColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? const Color(0xFF0F172A),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 1),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            fontSize: 10,
            color: const Color(0xFF64748B),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
