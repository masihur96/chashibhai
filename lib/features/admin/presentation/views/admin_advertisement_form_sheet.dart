import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../../core/services/upload_service.dart';
import '../../../account/presentation/state/app_state_provider.dart';
import '../../../advertisement/data/models/advertisement_model.dart';
import '../../../advertisement/presentation/providers/advertisement_provider.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../buyer/presentation/state/demand_provider.dart';
import '../../../buyer/presentation/state/product_provider.dart';

/// Modal form sheet for creating (`POST /api/v1/advertisements`) or editing
/// (`PATCH /api/v1/advertisements/{id}`) an advertisement banner. Admin only.
class AdminAdvertisementFormSheet extends StatefulWidget {
  final AdvertisementModel? existing;
  final AdvertisementType? initialType;
  final Product? initialProduct;
  final DemandPost? initialDemand;

  const AdminAdvertisementFormSheet({
    super.key,
    this.existing,
    this.initialType,
    this.initialProduct,
    this.initialDemand,
  });

  static Future<AdvertisementModel?> show(
    BuildContext context, {
    AdvertisementModel? existing,
    AdvertisementType? initialType,
    Product? initialProduct,
    DemandPost? initialDemand,
  }) {
    return showModalBottomSheet<AdvertisementModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AdminAdvertisementFormSheet(
        existing: existing,
        initialType: initialType,
        initialProduct: initialProduct,
        initialDemand: initialDemand,
      ),
    );
  }

  @override
  State<AdminAdvertisementFormSheet> createState() =>
      _AdminAdvertisementFormSheetState();
}

class _AdminAdvertisementFormSheetState
    extends State<AdminAdvertisementFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();

  late AdvertisementType _type;
  late TextEditingController _titleController;
  late TextEditingController _targetIdController;
  late TextEditingController _bannerUrlController;
  late TextEditingController _displayOrderController;

  bool _isActive = true;
  bool _useBannerUrlInput = false;
  UploadFileItem? _pickedBannerFile;
  DateTime? _startDate;
  DateTime? _endDate;
  String? _selectedTargetLabel;
  bool _isLoadingTargets = false;
  String? _formError;

  static const Color _brandGreen = Color(0xFF16A34A);
  static const Color _inkDark = Color(0xFF0F172A);
  static const Color _inkMuted = Color(0xFF64748B);
  static const Color _borderSubtle = Color(0xFFE2E8F0);

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;

    if (existing != null) {
      _type = existing.type;
      _titleController = TextEditingController(text: existing.title ?? '');
      _targetIdController = TextEditingController(text: existing.targetId ?? '');
      _bannerUrlController = TextEditingController(text: existing.bannerUrl);
      _displayOrderController = TextEditingController(
        text: existing.displayOrder.toString(),
      );
      _isActive = existing.isActive;
      _startDate = existing.startDate;
      _endDate = existing.endDate;
      if (existing.type == AdvertisementType.product &&
          existing.product != null) {
        _selectedTargetLabel = existing.product!.productName;
      } else if (existing.type == AdvertisementType.demand &&
          existing.demand != null) {
        _selectedTargetLabel = existing.demand!.productName;
      }
    } else {
      _type = widget.initialDemand != null
          ? AdvertisementType.demand
          : (widget.initialType ?? AdvertisementType.product);
      _titleController = TextEditingController(
        text: widget.initialProduct != null
            ? '${widget.initialProduct!.productName} Offer'
            : (widget.initialDemand != null
                  ? '${widget.initialDemand!.productName} Demand'
                  : ''),
      );
      _targetIdController = TextEditingController(
        text: widget.initialProduct?.id ?? widget.initialDemand?.id ?? '',
      );
      _bannerUrlController = TextEditingController(
        text: widget.initialProduct?.imageUrl ?? '',
      );
      _displayOrderController = TextEditingController(text: '0');
      _selectedTargetLabel =
          widget.initialProduct?.productName ?? widget.initialDemand?.productName;
      if (widget.initialProduct != null &&
          widget.initialProduct!.imageUrl.startsWith('http')) {
        _useBannerUrlInput = true;
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTargetsIfNeeded();
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _targetIdController.dispose();
    _bannerUrlController.dispose();
    _displayOrderController.dispose();
    super.dispose();
  }

  Future<void> _loadTargetsIfNeeded() async {
    if (!mounted) return;
    final token = context.read<AuthProvider>().token;
    final productProvider = context.read<ProductProvider>();
    final demandProvider = context.read<DemandProvider>();

    if (productProvider.products.isNotEmpty &&
        demandProvider.demands.isNotEmpty) {
      _syncTargetLabelFromCaches();
      return;
    }

    setState(() => _isLoadingTargets = true);
    try {
      await Future.wait([
        if (productProvider.products.isEmpty)
          productProvider.fetchAvailableProducts(
            page: 1,
            limit: 50,
            token: token,
          ),
        if (demandProvider.demands.isEmpty)
          demandProvider.fetchDemands(status: 'active', token: token),
      ]);
      _syncTargetLabelFromCaches();
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoadingTargets = false);
    }
  }

  void _syncTargetLabelFromCaches() {
    final targetId = _targetIdController.text.trim();
    if (targetId.isEmpty) return;

    if (_type == AdvertisementType.product) {
      for (final p in context.read<ProductProvider>().products) {
        if (p.id == targetId) {
          setState(() => _selectedTargetLabel = p.productName);
          return;
        }
      }
    } else {
      for (final d in context.read<DemandProvider>().demands) {
        if (d.id == targetId) {
          setState(() => _selectedTargetLabel = d.productName);
          return;
        }
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1000,
        imageQuality: 85,
      );
      if (picked == null) return;
      final item = await UploadFileItem.fromXFile(picked);
      if (!mounted) return;
      setState(() {
        _pickedBannerFile = item;
        _useBannerUrlInput = false;
        _formError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _formError = 'Could not pick image: $e';
      });
    }
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final initial = isStart
        ? (_startDate ?? DateTime.now())
        : (_endDate ?? (_startDate ?? DateTime.now()).add(const Duration(days: 7)));

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted) return;

    final resolved = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime?.hour ?? (isStart ? 0 : 23),
      pickedTime?.minute ?? (isStart ? 0 : 59),
    );

    setState(() {
      if (isStart) {
        _startDate = resolved;
      } else {
        _endDate = resolved;
      }
      _formError = null;
    });
  }

  Future<void> _openTargetPicker(bool isBangla) async {
    final productProvider = context.read<ProductProvider>();
    final demandProvider = context.read<DemandProvider>();

    if (_type == AdvertisementType.product && productProvider.products.isEmpty) {
      await _loadTargetsIfNeeded();
    } else if (_type == AdvertisementType.demand &&
        demandProvider.demands.isEmpty) {
      await _loadTargetsIfNeeded();
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => _TargetPickerSheet(
        type: _type,
        isBangla: isBangla,
        products: productProvider.products,
        demands: demandProvider.demands,
        selectedId: _targetIdController.text.trim(),
        onSelectProduct: (p) {
          setState(() {
            _targetIdController.text = p.id;
            _selectedTargetLabel = p.productName;
            if (_titleController.text.trim().isEmpty) {
              _titleController.text = p.productName;
            }
            _formError = null;
          });
          Navigator.pop(sheetCtx);
        },
        onSelectDemand: (d) {
          setState(() {
            _targetIdController.text = d.id;
            _selectedTargetLabel = d.productName;
            if (_titleController.text.trim().isEmpty) {
              _titleController.text = d.productName;
            }
            _formError = null;
          });
          Navigator.pop(sheetCtx);
        },
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final targetId = _targetIdController.text.trim();
    if (targetId.isEmpty) {
      setState(() {
        _formError = _type == AdvertisementType.product
            ? 'Please select or enter a Product ID.'
            : 'Please select or enter a Demand ID.';
      });
      return;
    }

    final bannerUrl = _bannerUrlController.text.trim();
    if (!_isEdit && _pickedBannerFile == null && bannerUrl.isEmpty) {
      setState(() {
        _formError = 'Please upload a banner image or provide a Banner URL.';
      });
      return;
    }

    if (_startDate != null &&
        _endDate != null &&
        !_endDate!.isAfter(_startDate!)) {
      setState(() {
        _formError = 'End date must be after start date.';
      });
      return;
    }

    final displayOrder = int.tryParse(_displayOrderController.text.trim()) ?? 0;
    final titleText = _titleController.text.trim();
    final token = context.read<AuthProvider>().token;
    final adProvider = context.read<AdvertisementProvider>();

    setState(() => _formError = null);

    try {
      AdvertisementModel result;
      if (_isEdit) {
        final existing = widget.existing!;
        final clearTitle =
            (existing.title != null && existing.title!.isNotEmpty) &&
            titleText.isEmpty;
        final clearStart = existing.startDate != null && _startDate == null;
        final clearEnd = existing.endDate != null && _endDate == null;

        result = await adProvider.updateAdvertisement(
          id: existing.id,
          title: clearTitle ? null : (titleText.isEmpty ? null : titleText),
          clearTitle: clearTitle,
          type: _type,
          productId: _type == AdvertisementType.product ? targetId : null,
          demandId: _type == AdvertisementType.demand ? targetId : null,
          bannerUrl: _pickedBannerFile == null && _useBannerUrlInput
              ? bannerUrl
              : null,
          bannerFile: _pickedBannerFile,
          isActive: _isActive,
          displayOrder: displayOrder,
          startDate: _startDate,
          clearStartDate: clearStart,
          endDate: _endDate,
          clearEndDate: clearEnd,
          token: token,
        );
      } else {
        result = await adProvider.createAdvertisement(
          type: _type,
          title: titleText.isEmpty ? null : titleText,
          productId: _type == AdvertisementType.product ? targetId : null,
          demandId: _type == AdvertisementType.demand ? targetId : null,
          bannerUrl: _pickedBannerFile == null ? bannerUrl : null,
          bannerFile: _pickedBannerFile,
          isActive: _isActive,
          displayOrder: displayOrder,
          startDate: _startDate,
          endDate: _endDate,
          token: token,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _formError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = context.watch<AppStateProvider>().appLocale == 'bn';
    final isSubmitting = context.watch<AdvertisementProvider>().isSubmitting;
    final dateFormat = DateFormat('dd MMM yyyy, hh:mm a');
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle & Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isEdit
                                ? (isBangla
                                      ? 'বিজ্ঞাপন সম্পাদনা করুন'
                                      : 'Edit Advertisement')
                                : (isBangla
                                      ? 'নতুন বিজ্ঞাপন তৈরি করুন'
                                      : 'Create Advertisement Banner'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: _inkDark,
                            ),
                          ),
                          Text(
                            isBangla
                                ? 'পণ্য বা চাহিদার সাথে ব্যানার সংযুক্ত করুন'
                                : 'Link a promotional banner to a product or demand',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 12.5,
                              color: _inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Form Body
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
              child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_formError != null) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.red.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.error_outline_rounded,
                                  color: Colors.red.shade700,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _formError!,
                                    style: GoogleFonts.outfit(
                                      color: Colors.red.shade800,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // ── Banner Image Section ─────────────────────────────
                        _buildFieldLabel(
                          isBangla ? 'ব্যানার ছবি *' : 'Banner Image *',
                        ),
                        const SizedBox(height: 8),
                        _buildBannerPreview(),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: isSubmitting
                                  ? null
                                  : () => _pickImage(ImageSource.gallery),
                              icon: const Icon(
                                Icons.photo_library_outlined,
                                size: 17,
                              ),
                              label: Text(
                                isBangla ? 'গ্যালারি' : 'Upload File',
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: isSubmitting
                                  ? null
                                  : () => _pickImage(ImageSource.camera),
                              icon: const Icon(
                                Icons.camera_alt_outlined,
                                size: 17,
                              ),
                              label: Text(
                                isBangla ? 'ক্যামেরা' : 'Camera',
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            FilterChip(
                              selected: _useBannerUrlInput,
                              label: Text(
                                isBangla ? 'URL ব্যবহার করুন' : 'Use Image URL',
                                style: GoogleFonts.outfit(fontSize: 12.5),
                              ),
                              onSelected: isSubmitting
                                  ? null
                                  : (val) {
                                      setState(() {
                                        _useBannerUrlInput = val;
                                        if (val) _pickedBannerFile = null;
                                      });
                                    },
                            ),
                            if (_pickedBannerFile != null)
                              TextButton.icon(
                                onPressed: isSubmitting
                                    ? null
                                    : () => setState(
                                        () => _pickedBannerFile = null,
                                      ),
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: Colors.red,
                                ),
                                label: Text(
                                  isBangla ? 'মুছুন' : 'Clear File',
                                  style: const TextStyle(color: Colors.red),
                                ),
                              ),
                          ],
                        ),
                        if (_useBannerUrlInput) ...[
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _bannerUrlController,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: isBangla
                                  ? 'ব্যানার ছবির URL'
                                  : 'Pre-uploaded Banner URL',
                              hintText: 'https://example.com/banner.jpg',
                              prefixIcon: const Icon(Icons.link_rounded),
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),

                        // ── Target Type Selector ─────────────────────────────
                        _buildFieldLabel(
                          isBangla ? 'লক্ষ্য ধরন *' : 'Target Type *',
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _TypeChoiceCard(
                                label: isBangla
                                    ? 'পণ্য (ক্রেতাদের জন্য)'
                                    : 'Product (For Buyers)',
                                icon: Icons.storefront_rounded,
                                color: _brandGreen,
                                selected: _type == AdvertisementType.product,
                                onTap: () {
                                  if (_type == AdvertisementType.product) return;
                                  setState(() {
                                    _type = AdvertisementType.product;
                                    _targetIdController.clear();
                                    _selectedTargetLabel = null;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _TypeChoiceCard(
                                label: isBangla
                                    ? 'চাহিদা (কৃষকদের জন্য)'
                                    : 'Demand (For Farmers)',
                                icon: Icons.campaign_rounded,
                                color: const Color(0xFFEA580C),
                                selected: _type == AdvertisementType.demand,
                                onTap: () {
                                  if (_type == AdvertisementType.demand) return;
                                  setState(() {
                                    _type = AdvertisementType.demand;
                                    _targetIdController.clear();
                                    _selectedTargetLabel = null;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 18),

                        // ── Linked Entity Picker + UUID Field ────────────────
                        _buildFieldLabel(
                          _type == AdvertisementType.product
                              ? (isBangla
                                    ? 'সংযুক্ত পণ্য *'
                                    : 'Linked Product *')
                              : (isBangla
                                    ? 'সংযুক্ত চাহিদা *'
                                    : 'Linked Demand *'),
                        ),
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: isSubmitting
                              ? null
                              : () => _openTargetPicker(isBangla),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _borderSubtle),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _type == AdvertisementType.product
                                      ? Icons.inventory_2_outlined
                                      : Icons.campaign_outlined,
                                  color: _type == AdvertisementType.product
                                      ? _brandGreen
                                      : const Color(0xFFEA580C),
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _isLoadingTargets
                                      ? Text(
                                          isBangla
                                              ? 'তালিকা লোড হচ্ছে...'
                                              : 'Loading items...',
                                          style: GoogleFonts.outfit(
                                            color: _inkMuted,
                                            fontSize: 13.5,
                                          ),
                                        )
                                      : Text(
                                          _selectedTargetLabel ??
                                              (_type == AdvertisementType.product
                                                  ? (isBangla
                                                        ? 'তালিকা থেকে পণ্য নির্বাচন করুন'
                                                        : 'Tap to browse & select product')
                                                  : (isBangla
                                                        ? 'তালিকা থেকে চাহিদা নির্বাচন করুন'
                                                        : 'Tap to browse & select demand')),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.outfit(
                                            color: _selectedTargetLabel != null
                                                ? _inkDark
                                                : _inkMuted,
                                            fontWeight:
                                                _selectedTargetLabel != null
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                            fontSize: 14,
                                          ),
                                        ),
                                ),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: _inkMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _targetIdController,
                          decoration: InputDecoration(
                            labelText: _type == AdvertisementType.product
                                ? 'Product UUID'
                                : 'Demand UUID',
                            hintText: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx',
                            prefixIcon: const Icon(Icons.fingerprint_rounded),
                            isDense: true,
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return _type == AdvertisementType.product
                                  ? 'Product ID is required'
                                  : 'Demand ID is required';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 18),

                        // ── Title & Display Order ────────────────────────────
                        TextFormField(
                          controller: _titleController,
                          decoration: InputDecoration(
                            labelText: isBangla
                                ? 'শিরোনাম (ঐচ্ছিক)'
                                : 'Advertisement Title (Optional)',
                            hintText: isBangla
                                ? 'যেমন: তাজা বোরো চালের বিশেষ অফার'
                                : 'e.g. Fresh Boro Rice Offer',
                            prefixIcon: const Icon(Icons.title_rounded),
                            suffixIcon: _titleController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.clear_rounded,
                                      size: 18,
                                    ),
                                    onPressed: () {
                                      _titleController.clear();
                                      setState(() {});
                                    },
                                  )
                                : null,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 14),

                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _displayOrderController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'^-?\d*'),
                                  ),
                                ],
                                decoration: InputDecoration(
                                  labelText: isBangla
                                      ? 'প্রদর্শন ক্রম'
                                      : 'Display Order',
                                  helperText: isBangla
                                      ? 'কম সংখ্যা আগে দেখাবে'
                                      : 'Lower appears first',
                                  prefixIcon: const Icon(
                                    Icons.sort_rounded,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _isActive
                                      ? const Color(0xFFF0FDF4)
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _isActive
                                        ? const Color(0xFF86EFAC)
                                        : _borderSubtle,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isBangla ? 'সক্রিয়' : 'Active',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.outfit(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13.5,
                                              color: _inkDark,
                                            ),
                                          ),
                                          Text(
                                            _isActive
                                                ? (isBangla ? 'চালু' : 'Visible')
                                                : (isBangla ? 'বন্ধ' : 'Hidden'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.outfit(
                                              fontSize: 11,
                                              color: _inkMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch(
                                      value: _isActive,
                                      activeThumbColor: _brandGreen,
                                      onChanged: isSubmitting
                                          ? null
                                          : (val) =>
                                                setState(() => _isActive = val),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 18),

                        // ── Schedule Section ─────────────────────────────────
                        _buildFieldLabel(
                          isBangla
                              ? 'সময়সূচী (ঐচ্ছিক)'
                              : 'Schedule Window (Optional)',
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _DatePickerTile(
                                label: isBangla ? 'শুরুর সময়' : 'Start Date',
                                valueText: _startDate != null
                                    ? dateFormat.format(_startDate!.toLocal())
                                    : (isBangla ? 'তাৎক্ষণিক' : 'Immediately'),
                                hasValue: _startDate != null,
                                onTap: () => _pickDateTime(isStart: true),
                                onClear: () =>
                                    setState(() => _startDate = null),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _DatePickerTile(
                                label: isBangla ? 'শেষ সময়' : 'End Date',
                                valueText: _endDate != null
                                    ? dateFormat.format(_endDate!.toLocal())
                                    : (isBangla ? 'মেয়াদহীন' : 'No Expiry'),
                                hasValue: _endDate != null,
                                onTap: () => _pickDateTime(isStart: false),
                                onClear: () => setState(() => _endDate = null),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 26),

                        // ── Submit Button ────────────────────────────────────
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: isSubmitting ? null : _submit,
                            icon: isSubmitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(
                                    _isEdit
                                        ? Icons.save_rounded
                                        : Icons.add_photo_alternate_rounded,
                                  ),
                            label: Text(
                              isSubmitting
                                  ? (isBangla ? 'সংরক্ষণ হচ্ছে...' : 'Saving...')
                                  : (_isEdit
                                        ? (isBangla
                                              ? 'পরিবর্তন সংরক্ষণ করুন'
                                              : 'Save Changes')
                                        : (isBangla
                                              ? 'বিজ্ঞাপন প্রকাশ করুন'
                                              : 'Create Advertisement')),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _brandGreen,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
  }

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.outfit(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: _inkDark,
      ),
    );
  }

  Widget _buildBannerPreview() {
    final previewUrl = _useBannerUrlInput
        ? _bannerUrlController.text.trim()
        : (widget.existing?.resolvedBannerUrl ?? '');

    return Container(
      height: 164,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: _pickedBannerFile != null
          ? Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(_pickedBannerFile!.bytes, fit: BoxFit.cover),
                Positioned(
                  bottom: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _pickedBannerFile!.name,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : previewUrl.isNotEmpty
          ? ProductImageView(
              imageUrl: previewUrl,
              width: double.infinity,
              height: double.infinity,
              fit: BoxFit.cover,
              fallbackIcon: Icons.broken_image_outlined,
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 38,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 8),
                Text(
                  'Recommended 16:7 landscape banner',
                  style: GoogleFonts.outfit(
                    color: _inkMuted,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
    );
  }
}

class _TypeChoiceCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _TypeChoiceCard({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : const Color(0xFFE2E8F0),
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? color : const Color(0xFF64748B),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? color : const Color(0xFF334155),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DatePickerTile extends StatelessWidget {
  final String label;
  final String valueText;
  final bool hasValue;
  final VoidCallback onTap;
  final VoidCallback onClear;

  const _DatePickerTile({
    required this.label,
    required this.valueText,
    required this.hasValue,
    required this.onTap,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    valueText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 12.5,
                      fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
                      color: hasValue
                          ? const Color(0xFF0F172A)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),
            if (hasValue)
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: Color(0xFF64748B),
                ),
                onPressed: onClear,
              )
            else
              const Icon(
                Icons.calendar_today_outlined,
                size: 16,
                color: Color(0xFF64748B),
              ),
          ],
        ),
      ),
    );
  }
}

class _TargetPickerSheet extends StatefulWidget {
  final AdvertisementType type;
  final bool isBangla;
  final List<Product> products;
  final List<DemandPost> demands;
  final String selectedId;
  final ValueChanged<Product> onSelectProduct;
  final ValueChanged<DemandPost> onSelectDemand;

  const _TargetPickerSheet({
    required this.type,
    required this.isBangla,
    required this.products,
    required this.demands,
    required this.selectedId,
    required this.onSelectProduct,
    required this.onSelectDemand,
  });

  @override
  State<_TargetPickerSheet> createState() => _TargetPickerSheetState();
}

class _TargetPickerSheetState extends State<_TargetPickerSheet> {
  final TextEditingController _searchController = TextEditingController();

  static const Color _brandGreen = Color(0xFF16A34A);
  static const Color _inkDark = Color(0xFF0F172A);
  static const Color _inkMuted = Color(0xFF64748B);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(symbol: '৳', decimalDigits: 0);
    final q = _searchController.text.trim().toLowerCase();
    final products = widget.products.where((p) {
      if (q.isEmpty) return true;
      return p.productName.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          p.id.toLowerCase().contains(q);
    }).toList();
    final demands = widget.demands.where((d) {
      if (q.isEmpty) return true;
      return d.productName.toLowerCase().contains(q) ||
          d.deliveryLocation.toLowerCase().contains(q) ||
          d.id.toLowerCase().contains(q);
    }).toList();

    final count = widget.type == AdvertisementType.product
        ? products.length
        : demands.length;

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final maxAllowed = (screenHeight - bottomInset - 56).clamp(220.0, screenHeight * 0.8);
    final sheetHeight = (screenHeight * 0.72).clamp(220.0, maxAllowed);

    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: sheetHeight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.type == AdvertisementType.product
                          ? (widget.isBangla
                                ? 'পণ্য নির্বাচন করুন'
                                : 'Select Linked Product')
                          : (widget.isBangla
                                ? 'চাহিদা নির্বাচন করুন'
                                : 'Select Linked Demand'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: _inkDark,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: widget.isBangla
                      ? 'নাম বা আইডি দিয়ে খুঁজুন...'
                      : 'Search by name or UUID...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: count == 0
                    ? Center(
                        child: Text(
                          widget.isBangla
                              ? 'কোনো আইটেম পাওয়া যায়নি'
                              : 'No matching items found',
                          style: GoogleFonts.outfit(color: _inkMuted),
                        ),
                      )
                    : ListView.separated(
                        itemCount: count,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          if (widget.type == AdvertisementType.product) {
                            final p = products[idx];
                            final selected = widget.selectedId == p.id;
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              leading: ProductImageView(
                                imageUrl: p.imageUrl,
                                width: 46,
                                height: 46,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              title: Text(
                                p.productName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                '${fmt.format(p.minimumPrice)}/${p.unit} • ${p.quantity.toStringAsFixed(0)} ${p.unit} • ${p.category}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(fontSize: 12),
                              ),
                              trailing: selected
                                  ? const Icon(
                                      Icons.check_circle_rounded,
                                      color: _brandGreen,
                                    )
                                  : null,
                              onTap: () => widget.onSelectProduct(p),
                            );
                          }

                          final d = demands[idx];
                          final selected = widget.selectedId == d.id;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            leading: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFEDD5),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.campaign_rounded,
                                color: Color(0xFFEA580C),
                              ),
                            ),
                            title: Text(
                              d.productName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${fmt.format(d.callingPrice)}/kg • ${d.quantity.toStringAsFixed(0)} KG • ${d.deliveryLocation}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(fontSize: 12),
                            ),
                            trailing: selected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: _brandGreen,
                                  )
                                : null,
                            onTap: () => widget.onSelectDemand(d),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
