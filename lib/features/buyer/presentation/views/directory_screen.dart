import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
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
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            builder: (_) => ReviewsListSheet(userId: user.id),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
                    ? ProductImageView(
                        imageUrl: user.avatarUrl!,
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                        borderRadius: BorderRadius.circular(26),
                        fallbackIcon: Icons.person,
                      )
                    : CircleAvatar(
                        radius: 26,
                        backgroundColor:
                            AppColors.primary.withValues(alpha: 0.12),
                        child: Text(
                          user.name.isNotEmpty
                              ? user.name[0].toUpperCase()
                              : 'U',
                          style: GoogleFonts.outfit(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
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
                        Flexible(
                          child: Text(
                            user.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (user.isVerified) ...[
                          const SizedBox(width: 5),
                          const Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: AppColors.primary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        if (user.district != null && user.district!.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.location_on_outlined,
                                  size: 13, color: Colors.grey.shade600),
                              const SizedBox(width: 3),
                              Text(
                                user.district!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star_rounded,
                                size: 14, color: Colors.amber),
                            const SizedBox(width: 2),
                            Text(
                              user.rating > 0
                                  ? user.rating.toStringAsFixed(1)
                                  : 'New',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade800,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (user.phone.isNotEmpty)
                IconButton(
                  tooltip: 'Copy Phone',
                  icon: const Icon(
                    Icons.phone_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: user.phone));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Copied ${user.name}\'s phone (${user.phone})',
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
