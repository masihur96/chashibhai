import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../../core/services/upload_service.dart';
import '../../../account/presentation/state/app_state_provider.dart';
import '../../../advertisement/data/models/advertisement_model.dart';
import '../../../advertisement/presentation/providers/advertisement_provider.dart';
import '../../../advertisement/presentation/utils/advertisement_navigation_helper.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import 'admin_advertisement_form_sheet.dart';

/// Admin-only Advertisements Management console supporting:
/// - `GET /api/v1/advertisements/admin` (filtered by type, isActive, search, pagination)
/// - `POST /api/v1/advertisements` (create via multipart file or bannerUrl)
/// - `GET /api/v1/advertisements/{id}` (inspect detail & linked entity)
/// - `PATCH /api/v1/advertisements/{id}` (edit metadata / toggle active status)
/// - `POST /api/v1/advertisements/{id}/banner` (replace banner image)
/// - `DELETE /api/v1/advertisements/{id}` (delete banner)
class AdminAdvertisementsScreen extends StatefulWidget {
  const AdminAdvertisementsScreen({super.key});

  @override
  State<AdminAdvertisementsScreen> createState() =>
      _AdminAdvertisementsScreenState();
}

class _AdminAdvertisementsScreenState extends State<AdminAdvertisementsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  Timer? _searchDebounce;

  static const Color _brandGreen = Color(0xFF16A34A);
  static const Color _inkDark = Color(0xFF0F172A);
  static const Color _inkMuted = Color(0xFF64748B);
  static const Color _borderSubtle = Color(0xFFE2E8F0);
  static const Color _bgSurface = Color(0xFFF8FAFC);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAdvertisements();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAdvertisements({bool resetPage = false}) async {
    if (!mounted) return;
    final token = context.read<AuthProvider>().token;
    await context.read<AdvertisementProvider>().fetchAdminAdvertisements(
      token: token,
      resetPage: resetPage,
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 420), () {
      if (!mounted) return;
      final token = context.read<AuthProvider>().token;
      context.read<AdvertisementProvider>().setSearchQuery(value, token: token);
    });
  }

  Future<void> _openCreateForm() async {
    final created = await AdminAdvertisementFormSheet.show(context);
    if (created != null && mounted) {
      _showToast('Advertisement banner created successfully', isSuccess: true);
    }
  }

  Future<void> _openEditForm(AdvertisementModel ad) async {
    final updated = await AdminAdvertisementFormSheet.show(
      context,
      existing: ad,
    );
    if (updated != null && mounted) {
      _showToast('Advertisement banner updated successfully', isSuccess: true);
    }
  }

  Future<void> _replaceBannerImage(AdvertisementModel ad) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: _brandGreen,
                ),
                title: Text(
                  'Choose from Gallery',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                ),
                onTap: () => Navigator.pop(sheetCtx, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: _brandGreen,
                ),
                title: Text(
                  'Take a Photo',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                ),
                onTap: () => Navigator.pop(sheetCtx, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;

    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1000,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;

      final file = await UploadFileItem.fromXFile(picked);
      if (!mounted) return;

      final token = context.read<AuthProvider>().token;
      await context.read<AdvertisementProvider>().uploadBanner(
        id: ad.id,
        bannerFile: file,
        token: token,
      );
      if (!mounted) return;
      _showToast('Banner image updated successfully', isSuccess: true);
    } catch (e) {
      if (!mounted) return;
      _showToast(
        e.toString().replaceFirst('Exception: ', ''),
        isSuccess: false,
      );
    }
  }

  Future<void> _toggleActive(AdvertisementModel ad, bool nextValue) async {
    try {
      final token = context.read<AuthProvider>().token;
      await context.read<AdvertisementProvider>().toggleActive(
        ad: ad,
        isActive: nextValue,
        token: token,
      );
      if (!mounted) return;
      _showToast(
        nextValue ? 'Banner activated' : 'Banner deactivated',
        isSuccess: true,
      );
    } catch (e) {
      if (!mounted) return;
      _showToast(
        e.toString().replaceFirst('Exception: ', ''),
        isSuccess: false,
      );
    }
  }

  Future<void> _confirmDelete(AdvertisementModel ad) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(
          'Delete Advertisement?',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to permanently delete "${ad.displayTitle}"? This action cannot be undone.',
          style: GoogleFonts.outfit(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final token = context.read<AuthProvider>().token;
      await context.read<AdvertisementProvider>().deleteAdvertisement(
        id: ad.id,
        token: token,
      );
      if (!mounted) return;
      _showToast('Advertisement deleted successfully', isSuccess: true);
    } catch (e) {
      if (!mounted) return;
      _showToast(
        e.toString().replaceFirst('Exception: ', ''),
        isSuccess: false,
      );
    }
  }

  Future<void> _openDetailSheet(AdvertisementModel ad) async {
    final token = context.read<AuthProvider>().token;
    final adProvider = context.read<AdvertisementProvider>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return FutureBuilder<AdvertisementModel?>(
          future: adProvider.fetchAdvertisementById(id: ad.id, token: token),
          builder: (_, snapshot) {
            final detail = snapshot.data ?? ad;
            final dateFmt = DateFormat('dd MMM yyyy, hh:mm a');
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            detail.displayTitle,
                            style: GoogleFonts.outfit(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: _inkDark,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(sheetCtx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: 16 / 7,
                        child: ProductImageView(
                          imageUrl: detail.resolvedBannerUrl,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _StatusPill(status: detail.scheduleStatus),
                        _TypePill(type: detail.type),
                        _MetaChip(
                          icon: Icons.sort_rounded,
                          label: 'Order #${detail.displayOrder}',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _DetailRow(
                      label: 'Banner ID',
                      value: detail.id,
                      copyable: true,
                      onCopy: () => _copyValue(detail.id, 'Banner ID'),
                    ),
                    _DetailRow(
                      label: detail.type == AdvertisementType.product
                          ? 'Product ID'
                          : 'Demand ID',
                      value: detail.targetId ?? '—',
                      copyable: detail.targetId != null,
                      onCopy: detail.targetId != null
                          ? () => _copyValue(detail.targetId!, 'Target ID')
                          : null,
                    ),
                    if (detail.product != null)
                      _DetailRow(
                        label: 'Linked Product',
                        value:
                            '${detail.product!.productName} (৳${detail.product!.minimumPrice.toStringAsFixed(0)}/${detail.product!.unit})',
                      ),
                    if (detail.demand != null)
                      _DetailRow(
                        label: 'Linked Demand',
                        value:
                            '${detail.demand!.productName} (${detail.demand!.quantity.toStringAsFixed(0)} KG)',
                      ),
                    _DetailRow(
                      label: 'Start Schedule',
                      value: detail.startDate != null
                          ? dateFmt.format(detail.startDate!.toLocal())
                          : 'Immediate',
                    ),
                    _DetailRow(
                      label: 'End Schedule',
                      value: detail.endDate != null
                          ? dateFmt.format(detail.endDate!.toLocal())
                          : 'No expiry',
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            AdvertisementNavigationHelper.openAdvertisement(
                              context,
                              detail,
                            );
                          },
                          icon: const Icon(Icons.open_in_new_rounded, size: 17),
                          label: Text(
                            detail.type == AdvertisementType.product
                                ? 'Open Product'
                                : 'Open Demand',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _replaceBannerImage(detail);
                          },
                          icon: const Icon(Icons.image_outlined, size: 17),
                          label: const Text('Replace Banner'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _openEditForm(detail);
                          },
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: const Text('Edit'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _copyValue(String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    _showToast('$label copied', isSuccess: true);
  }

  void _showToast(String message, {required bool isSuccess}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isSuccess ? _brandGreen : Colors.red.shade700,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = context.watch<AppStateProvider>().appLocale == 'bn';
    final adProvider = context.watch<AdvertisementProvider>();
    final token = context.read<AuthProvider>().token;
    final ads = adProvider.adminAds;

    return Scaffold(
      backgroundColor: _bgSurface,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateForm,
        backgroundColor: _brandGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_photo_alternate_rounded),
        label: Text(
          isBangla ? 'নতুন বিজ্ঞাপন' : 'New Banner',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        color: _brandGreen,
        onRefresh: () => _loadAdvertisements(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(isBangla, adProvider),
                  const SizedBox(height: 16),
                  _buildKpiRow(isBangla, adProvider),
                  const SizedBox(height: 16),
                  _buildFilterBar(isBangla, adProvider, token),
                  const SizedBox(height: 18),

                  if (adProvider.adminAdsError != null && ads.isEmpty)
                    _buildErrorCard(adProvider.adminAdsError!)
                  else if (adProvider.isLoadingAdminAds && ads.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 64),
                      child: Center(
                        child: CircularProgressIndicator(color: _brandGreen),
                      ),
                    )
                  else if (ads.isEmpty)
                    EmptyStateWidget(
                      icon: Icons.campaign_outlined,
                      title: isBangla
                          ? 'কোনো বিজ্ঞাপন পাওয়া যায়নি'
                          : 'No Advertisement Banners Found',
                      subtitle: adProvider.hasActiveFilters
                          ? (isBangla
                                ? 'ফিল্টার পরিবর্তন করে আবার চেষ্টা করুন।'
                                : 'Try clearing or adjusting your active filters.')
                          : (isBangla
                                ? 'ক্রেতা ও কৃষকদের জন্য প্রথম ব্যানার তৈরি করুন।'
                                : 'Create your first promotional banner for buyers or farmers.'),
                      action: ElevatedButton(
                        onPressed: adProvider.hasActiveFilters
                            ? () {
                                _searchController.clear();
                                adProvider.clearFilters(token: token);
                              }
                            : _openCreateForm,
                        child: Text(
                          adProvider.hasActiveFilters
                              ? 'Clear Filters'
                              : 'Create Banner',
                        ),
                      ),
                    )
                  else ...[
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 780;
                        if (isWide) {
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 16,
                                  mainAxisSpacing: 16,
                                  mainAxisExtent: 348,
                                ),
                            itemCount: ads.length,
                            itemBuilder: (_, idx) =>
                                _buildAdCard(ads[idx], adProvider, isBangla),
                          );
                        }
                        return ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: ads.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 14),
                          itemBuilder: (_, idx) =>
                              _buildAdCard(ads[idx], adProvider, isBangla),
                        );
                      },
                    ),
                    if (adProvider.adminTotalPages > 1) ...[
                      const SizedBox(height: 20),
                      _buildPaginationBar(adProvider, token),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isBangla, AdvertisementProvider provider) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isBangla ? 'বিজ্ঞাপন ব্যবস্থাপনা' : 'Advertisements',
                  style: GoogleFonts.outfit(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: _inkDark,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${provider.adminTotal}',
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: const Color(0xFF15803D),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              isBangla
                  ? 'ক্রেতা (পণ্য) ও কৃষকদের (চাহিদা) জন্য ব্যানার পরিচালনা করুন'
                  : 'Manage product banners for Buyers and demand banners for Farmers',
              style: GoogleFonts.outfit(fontSize: 13, color: _inkMuted),
            ),
          ],
        ),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: provider.isLoadingAdminAds
                  ? null
                  : () => _loadAdvertisements(),
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: Text(isBangla ? 'রিফ্রেশ' : 'Refresh'),
            ),
            ElevatedButton.icon(
              onPressed: _openCreateForm,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(isBangla ? 'ব্যানার যোগ করুন' : 'Create Banner'),
              style: ElevatedButton.styleFrom(backgroundColor: _brandGreen),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKpiRow(bool isBangla, AdvertisementProvider provider) {
    final items = [
      (
        label: isBangla ? 'মোট ব্যানার' : 'Total Banners',
        value: '${provider.adminTotal}',
        icon: Icons.collections_outlined,
        color: const Color(0xFF2563EB),
      ),
      (
        label: isBangla ? 'বর্তমানে সক্রিয়' : 'Live Now',
        value: '${provider.liveAdminAdsCount}',
        icon: Icons.bolt_rounded,
        color: _brandGreen,
      ),
      (
        label: isBangla ? 'পণ্য ব্যানার' : 'Product Ads',
        value: '${provider.productAdminAdsCount}',
        icon: Icons.storefront_rounded,
        color: const Color(0xFF0D9488),
      ),
      (
        label: isBangla ? 'চাহিদা ব্যানার' : 'Demand Ads',
        value: '${provider.demandAdminAdsCount}',
        icon: Icons.campaign_rounded,
        color: const Color(0xFFEA580C),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 700 ? 4 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: 82,
          ),
          itemCount: items.length,
          itemBuilder: (_, idx) {
            final item = items[idx];
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _borderSubtle),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: item.color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item.icon, color: item.color, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.value,
                          style: GoogleFonts.outfit(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: _inkDark,
                          ),
                        ),
                        Text(
                          item.label,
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
            );
          },
        );
      },
    );
  }

  Widget _buildFilterBar(
    bool isBangla,
    AdvertisementProvider provider,
    String? token,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: isBangla
                  ? 'বিজ্ঞাপনের শিরোনাম দিয়ে খুঁজুন...'
                  : 'Search advertisements by title...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        provider.setSearchQuery('', token: token);
                      },
                    )
                  : null,
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Type filter
              ChoiceChip(
                label: Text(isBangla ? 'সব ধরন' : 'All Types'),
                selected: provider.typeFilter == null,
                onSelected: (_) => provider.setTypeFilter(null, token: token),
              ),
              ChoiceChip(
                label: Text(isBangla ? 'পণ্য' : 'Product'),
                selected: provider.typeFilter == AdvertisementType.product,
                onSelected: (_) => provider.setTypeFilter(
                  AdvertisementType.product,
                  token: token,
                ),
              ),
              ChoiceChip(
                label: Text(isBangla ? 'চাহিদা' : 'Demand'),
                selected: provider.typeFilter == AdvertisementType.demand,
                onSelected: (_) => provider.setTypeFilter(
                  AdvertisementType.demand,
                  token: token,
                ),
              ),
              const SizedBox(width: 6),
              // Active filter
              ChoiceChip(
                label: Text(isBangla ? 'সব অবস্থা' : 'Any Status'),
                selected: provider.activeFilter == null,
                onSelected: (_) => provider.setActiveFilter(null, token: token),
              ),
              ChoiceChip(
                label: Text(isBangla ? 'সক্রিয়' : 'Active'),
                selected: provider.activeFilter == true,
                onSelected: (_) => provider.setActiveFilter(true, token: token),
              ),
              ChoiceChip(
                label: Text(isBangla ? 'নিষ্ক্রিয়' : 'Inactive'),
                selected: provider.activeFilter == false,
                onSelected: (_) =>
                    provider.setActiveFilter(false, token: token),
              ),
              if (provider.hasActiveFilters)
                TextButton.icon(
                  onPressed: () {
                    _searchController.clear();
                    provider.clearFilters(token: token);
                  },
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
                  label: Text(isBangla ? 'রিসেট' : 'Reset'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAdCard(
    AdvertisementModel ad,
    AdvertisementProvider provider,
    bool isBangla,
  ) {
    final isToggling = provider.isToggling(ad.id);
    final isDeleting = provider.isDeleting(ad.id);
    final isUploading = provider.isUploadingBanner(ad.id);
    final dateFmt = DateFormat('dd MMM yy');

    final scheduleText = (ad.startDate == null && ad.endDate == null)
        ? (isBangla ? 'সব সময় চালু' : 'Always scheduled')
        : '${ad.startDate != null ? dateFmt.format(ad.startDate!.toLocal()) : 'Now'} → ${ad.endDate != null ? dateFmt.format(ad.endDate!.toLocal()) : '∞'}';

    final linkedSubtitle = ad.type == AdvertisementType.product
        ? (ad.product?.productName ??
              (ad.targetId != null
                  ? 'Product: ${_shortUuid(ad.targetId!)}'
                  : 'Product'))
        : (ad.demand?.productName ??
              (ad.targetId != null
                  ? 'Demand: ${_shortUuid(ad.targetId!)}'
                  : 'Demand'));

    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: _borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner Preview
          InkWell(
            onTap: () => _openDetailSheet(ad),
            child: SizedBox(
              height: 146,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ProductImageView(
                    imageUrl: ad.resolvedBannerUrl,
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit.cover,
                    fallbackIcon: Icons.image_outlined,
                  ),
                  if (isUploading)
                    Container(
                      color: Colors.black.withValues(alpha: 0.45),
                      child: const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Row(
                      children: [
                        _StatusPill(status: ad.scheduleStatus),
                        const SizedBox(width: 6),
                        _TypePill(type: ad.type),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '#${ad.displayOrder}',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Metadata & Controls
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ad.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: _inkDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            linkedSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 12.5,
                              color: _inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isToggling)
                      const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Switch(
                        value: ad.isActive,
                        activeThumbColor: _brandGreen,
                        onChanged: (val) => _toggleActive(ad, val),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 14,
                      color: _inkMuted,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        scheduleText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: _inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 18),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    TextButton.icon(
                      onPressed: () => _openDetailSheet(ad),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: Text(isBangla ? 'বিস্তারিত' : 'Details'),
                    ),
                    TextButton.icon(
                      onPressed: isUploading
                          ? null
                          : () => _replaceBannerImage(ad),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      icon: const Icon(Icons.image_outlined, size: 16),
                      label: Text(isBangla ? 'ছবি' : 'Banner'),
                    ),
                    TextButton.icon(
                      onPressed: () => _openEditForm(ad),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: Text(isBangla ? 'এডিট' : 'Edit'),
                    ),
                    IconButton(
                      tooltip: 'Delete',
                      visualDensity: VisualDensity.compact,
                      onPressed: isDeleting ? null : () => _confirmDelete(ad),
                      icon: isDeleting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.red.shade600,
                              size: 20,
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationBar(AdvertisementProvider provider, String? token) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: provider.adminPage > 1 && !provider.isLoadingAdminAds
              ? () => provider.setAdminPage(
                  provider.adminPage - 1,
                  token: token,
                )
              : null,
          icon: const Icon(Icons.chevron_left_rounded),
          label: const Text('Previous'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Page ${provider.adminPage} of ${provider.adminTotalPages}',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w600,
              color: _inkDark,
            ),
          ),
        ),
        OutlinedButton.icon(
          onPressed:
              provider.adminPage < provider.adminTotalPages &&
                  !provider.isLoadingAdminAds
              ? () => provider.setAdminPage(
                  provider.adminPage + 1,
                  token: token,
                )
              : null,
          icon: const Icon(Icons.chevron_right_rounded),
          label: const Text('Next'),
        ),
      ],
    );
  }

  Widget _buildErrorCard(String error) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: Colors.red.shade700),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              error,
              style: GoogleFonts.outfit(color: Colors.red.shade900),
            ),
          ),
          TextButton(
            onPressed: () => _loadAdvertisements(),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  String _shortUuid(String id) {
    if (id.length <= 12) return id;
    return '${id.substring(0, 8)}...${id.substring(id.length - 4)}';
  }
}

class _StatusPill extends StatelessWidget {
  final AdvertisementScheduleStatus status;

  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    switch (status) {
      case AdvertisementScheduleStatus.live:
        bg = const Color(0xFF16A34A);
        fg = Colors.white;
        break;
      case AdvertisementScheduleStatus.scheduled:
        bg = const Color(0xFF2563EB);
        fg = Colors.white;
        break;
      case AdvertisementScheduleStatus.expired:
        bg = const Color(0xFFD97706);
        fg = Colors.white;
        break;
      case AdvertisementScheduleStatus.inactive:
        bg = const Color(0xFF475569);
        fg = Colors.white;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status.label().toUpperCase(),
        style: GoogleFonts.outfit(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _TypePill extends StatelessWidget {
  final AdvertisementType type;

  const _TypePill({required this.type});

  @override
  Widget build(BuildContext context) {
    final isProduct = type == AdvertisementType.product;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isProduct
            ? const Color(0xFF0F766E).withValues(alpha: 0.92)
            : const Color(0xFFEA580C).withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        isProduct ? 'PRODUCT' : 'DEMAND',
        style: GoogleFonts.outfit(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFF475569)),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool copyable;
  final VoidCallback? onCopy;

  const _DetailRow({
    required this.label,
    required this.value,
    this.copyable = false,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 13,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF0F172A),
              ),
            ),
          ),
          if (copyable && onCopy != null)
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              icon: const Icon(
                Icons.copy_rounded,
                size: 16,
                color: Color(0xFF64748B),
              ),
              onPressed: onCopy,
            ),
        ],
      ),
    );
  }
}
